import 'dart:io';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import 'package:flutter_tflite/flutter_tflite.dart';
import 'package:path_provider/path_provider.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';

import 'database_helper.dart';
import 'history_screen.dart';
import 'comparison_screen.dart';
import 'product_list_screen.dart';
import 'diagnosis_screen.dart';

List<CameraDescription> cameras = [];

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  cameras = await availableCameras();
  debugPrint("Initializing Local SQLite Database...");
  await DatabaseHelper.initDb();
  await DatabaseHelper.importFromCSV();
  runApp(const SkinAnalyzerApp());
}

class SkinAnalyzerApp extends StatelessWidget {
  const SkinAnalyzerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Skin Analyzer AI',
      theme: ThemeData.dark(),
      home: const CameraScreen(),
    );
  }
}

class CameraScreen extends StatefulWidget {
  const CameraScreen({super.key});

  @override
  State<CameraScreen> createState() => _CameraScreenState();
}

bool _isScanningActive = false;

class _CameraScreenState extends State<CameraScreen> {
  late CameraController _controller;
  bool _isInitialized = false;
  bool _isBackgrounded = false;

  // AI & Capture Variables
  bool _isDetecting = false;
  bool _isNavigating = false; // Prevents double-firing the auto-save

  // --- THE DEBOUNCER STATE ---
  int _consecutiveFrames = 0;
  String _lastDetectedClass = "";
  final int _requiredFrames = 5; // 5 frames straight
  final double _confidenceThreshold = 0.60; // 60% confident or higher

  // --- IMAGE PICKER ---
  final ImagePicker _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    _loadAIModel();
    _initializeCamera();
  }

  Future<void> _loadAIModel() async {
    await Tflite.loadModel(
      model: "assets/skin_model_6_class.tflite",
      labels: "assets/labels.txt",
      numThreads: 1,
      isAsset: true,
      useGpuDelegate: false,
    );
  }

  void _initializeCamera() {
    final frontCamera = cameras.firstWhere(
      (camera) => camera.lensDirection == CameraLensDirection.front,
      orElse: () => cameras[0],
    );

    _controller = CameraController(
      frontCamera,
      ResolutionPreset.veryHigh,
      enableAudio: false,
    );

    _controller
        .initialize()
        .then((_) {
          if (!mounted) return;
          setState(() {
            _isInitialized = true;
          });
        })
        .catchError((e) {
          debugPrint("Camera Error: $e");
        });
  }

  void _startLiveAIFeed() {
    _controller.startImageStream((CameraImage image) async {
      // Pause feed if currently processing a frame or capturing
      if (_isDetecting || _isNavigating) return;
      _isDetecting = true;

      try {
        // --- NEW: START STOPWATCH ---
        int startTime = DateTime.now().millisecondsSinceEpoch;

        var recognitions = await Tflite.runModelOnFrame(
          bytesList: image.planes.map((plane) => plane.bytes).toList(),
          imageHeight: image.height,
          imageWidth: image.width,
          imageMean: 0.0,
          imageStd: 1.0,
          rotation: 90,
          numResults: 1,
          threshold: 0.4,
          asynch: true,
        );

        // --- NEW: STOP STOPWATCH & CALCULATE FPS ---
        int endTime = DateTime.now().millisecondsSinceEpoch;
        int inferenceTime = endTime - startTime;

        // Prevent division by zero just in case it runs instantly
        if (inferenceTime > 0) {
          double fps = 1000 / inferenceTime;
          // This will print the exact speed to your VS Code terminal!
          debugPrint(
            "⏱️ Inference Time: ${inferenceTime}ms  |  ⚡ FPS: ${fps.toStringAsFixed(1)}",
          );
        }
        // -------------------------------------------

        if (recognitions != null && recognitions.isNotEmpty) {
          String rawLabel = recognitions[0]["label"];
          String detectedLabel = rawLabel
              .replaceAll(RegExp(r'[0-9]'), '')
              .trim();
          double confidence = recognitions[0]["confidence"];

          // --- THE DEBOUNCER LOGIC ---
          if (confidence >= _confidenceThreshold) {
            if (detectedLabel == _lastDetectedClass) {
              _consecutiveFrames++;
            } else {
              _lastDetectedClass = detectedLabel;
              _consecutiveFrames = 1;
            }

            // TRIGGER SILENT AUTO-SAVE
            if (_consecutiveFrames >= _requiredFrames && !_isNavigating) {
              _isNavigating = true;
              await _autoCaptureAndSave(detectedLabel, confidence);
            }
          } else {
            _consecutiveFrames = 0; // Confidence dropped, reset
          }
        } else {
          _consecutiveFrames = 0; // Nothing detected, reset
        }
      } catch (e) {
        debugPrint("AI Error: $e");
      }

      _isDetecting = false;
    });
  }

  // --- AUTOMATED CAPTURE FLOW ---
  Future<void> _autoCaptureAndSave(
    String finalCondition,
    double finalConfidence,
  ) async {
    try {
      // 1. Stop AI feed immediately
      await _controller.stopImageStream();

      // 2. Take high-res picture
      final XFile photo = await _controller.takePicture();

      // 3. Save to phone
      final directory = await getApplicationDocumentsDirectory();
      final String fileName =
          'scan_${DateTime.now().millisecondsSinceEpoch}.jpg';
      final String filePath = '${directory.path}/$fileName';
      await photo.saveTo(filePath);

      debugPrint("✅ Auto-Snapshot Saved: $finalCondition");

      /// 4. Run Pixel Severity Algorithm
      double calculatedSeverity = await _calculateSeverity(
        filePath,
        finalCondition,
      );

      // --- Run Custom CV Concern Alignment ---
      Map<String, dynamic> smartBox = await _findConcernCoordinates(
        filePath,
        finalCondition,
      );

      // 5. Save to SQLite
      final scanData = {
        'condition': finalCondition,
        'confidence': finalConfidence,
        'severity': calculatedSeverity,
        'imagePath': filePath,
        'timestamp': DateTime.now().toIso8601String(),
        'boundingBox': jsonEncode(smartBox),
      };
      await DatabaseHelper.insertScan(scanData);

      if (!mounted) return;

      // 6. Navigate to Diagnosis Screen
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => DiagnosisScreen(
            imagePath: filePath,
            condition: finalCondition,
            confidence: finalConfidence,
            severity: calculatedSeverity,
            boundingBox: smartBox, // <-- Pass the custom coordinates!
          ),
        ),
      );

      // 7. WHEN USER RETURNS TO CAMERA: Reset UI and sleep AI
      if (!mounted) return;
      setState(() {
        _isScanningActive = false; // <-- Bring the button back!
      });
      _isNavigating = false;
      _consecutiveFrames = 0;

      // Notice: _startLiveAIFeed() is REMOVED from here too.
    } catch (e) {
      debugPrint("Auto-Capture Error: $e");
      _isNavigating = false;
    }
  }

  // --- GALLERY UPLOAD FLOW ---
  Future<void> _pickImageFromGallery() async {
    try {
      // 1. Open the gallery with STRICT MEMORY LIMITS to prevent crashes
      final XFile? pickedFile = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 800,
        maxHeight: 800,
      );
      if (pickedFile == null) return;

      setState(() {
        _isBackgrounded = true;
      });
      try {
        await _controller.stopImageStream();
      } catch (e) {
        /* ignore */
      }

      // 2. Run AI
      var recognitions = await Tflite.runModelOnImage(
        path: pickedFile.path,
        imageMean: 0.0,
        imageStd: 1.0,
        numResults: 1,
        threshold: 0.1,
        asynch: true,
      );

      if (recognitions != null && recognitions.isNotEmpty) {
        String rawLabel = recognitions[0]["label"];
        String finalCondition = rawLabel
            .replaceAll(RegExp(r'[0-9]'), '')
            .trim();
        double finalConfidence = recognitions[0]["confidence"];

        // 3. Run Pixel Severity
        double calculatedSeverity = await _calculateSeverity(
          pickedFile.path,
          finalCondition,
        );

        // --- Run Custom CV Concern Alignment ---
        Map<String, dynamic> smartBox = await _findConcernCoordinates(
          pickedFile.path,
          finalCondition,
        );

        // 4. Save to Database
        final scanData = {
          'condition': finalCondition,
          'confidence': finalConfidence,
          'severity': calculatedSeverity,
          'imagePath': pickedFile.path,
          'timestamp': DateTime.now().toIso8601String(),
          'boundingBox': jsonEncode(smartBox),
        };
        await DatabaseHelper.insertScan(scanData);

        if (!mounted) return;

        // 5. Navigate
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => DiagnosisScreen(
              imagePath: pickedFile.path,
              condition: finalCondition,
              confidence: finalConfidence,
              severity: calculatedSeverity,
              boundingBox: smartBox,
            ),
          ),
        );
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text("Could not analyze image."),
              backgroundColor: Colors.red,
            ),
          );
        }
      }

      if (!mounted) return;
      setState(() {
        _isBackgrounded = false;
        _isScanningActive = false;
      });
    } catch (e) {
      debugPrint("Gallery Error: $e");
      if (mounted) {
        setState(() {
          _isBackgrounded = false;
        });
      }
    }
  }

  // --- CUSTOM COMPUTER VISION: CONCERN ALIGNMENT ---
  Future<Map<String, dynamic>> _findConcernCoordinates(
    String filePath,
    String condition,
  ) async {
    if (condition.toLowerCase().contains('normal')) {
      return {'cx': 0.5, 'cy': 0.5};
    }

    try {
      final bytes = File(filePath).readAsBytesSync();
      img.Image? decodedImage = img.decodeImage(bytes);
      if (decodedImage == null) return {'cx': 0.5, 'cy': 0.5};

      // Downscale for speed and memory safety
      img.Image smallImg = img.copyResize(decodedImage, width: 256);

      int sumX = 0;
      int sumY = 0;
      int matchCount = 0;

      // Loop through every pixel to find the "Center of Mass" of the defect
      for (int y = 0; y < smallImg.height; y++) {
        for (int x = 0; x < smallImg.width; x++) {
          int pixel = smallImg.getPixel(x, y);
          int r = img.getRed(pixel);
          int g = img.getGreen(pixel);
          int b = img.getBlue(pixel);

          bool isConcern = false;

          if (condition.toLowerCase().contains('acne')) {
            if (r > g + 40 && r > b + 40) isConcern = true;
          } else if (condition.toLowerCase().contains('hyperpigmentation') ||
              condition.toLowerCase().contains('pores')) {
            double luminance = 0.299 * r + 0.587 * g + 0.114 * b;
            if (luminance < 70) isConcern = true;
          } else {
            double luminance = 0.299 * r + 0.587 * g + 0.114 * b;
            if (luminance < 100 && r > 50) isConcern = true;
          }

          if (isConcern) {
            sumX += x;
            sumY += y;
            matchCount++;
          }
        }
      }

      // If found defective pixels, calculate the exact center point
      if (matchCount > 0) {
        double cx = (sumX / matchCount) / smallImg.width;
        double cy = (sumY / matchCount) / smallImg.height;
        return {'cx': cx.clamp(0.0, 1.0), 'cy': cy.clamp(0.0, 1.0)};
      }
    } catch (e) {
      debugPrint("Alignment Error: $e");
    }

    return {
      'cx': 0.5,
      'cy': 0.5,
    }; // Fallback to center if no severe pixels are found
  }

  // --- Pixel Severity Algorithm ---
  Future<double> _calculateSeverity(String filePath, String condition) async {
    if (condition.toLowerCase().contains('normal')) return 0.0;

    final bytes = File(filePath).readAsBytesSync();
    img.Image? decodedImage = img.decodeImage(bytes);
    if (decodedImage == null) return 0.0;

    img.Image smallImg = img.copyResize(decodedImage, width: 256);
    int totalPixels = smallImg.width * smallImg.height;
    int intensityCount = 0;

    for (int y = 0; y < smallImg.height; y++) {
      for (int x = 0; x < smallImg.width; x++) {
        int pixel = smallImg.getPixel(x, y);
        int r = img.getRed(pixel);
        int g = img.getGreen(pixel);
        int b = img.getBlue(pixel);

        if (condition.toLowerCase().contains('acne')) {
          if (r > g + 40 && r > b + 40) intensityCount++;
        } else if (condition.toLowerCase().contains('hyperpigmentation') ||
            condition.toLowerCase().contains('pores')) {
          double luminance = 0.299 * r + 0.587 * g + 0.114 * b;
          if (luminance < 70) intensityCount++;
        } else {
          double luminance = 0.299 * r + 0.587 * g + 0.114 * b;
          if (luminance < 100 && r > 50) intensityCount++;
        }
      }
    }

    double ratio = intensityCount / totalPixels;
    double severity = (ratio * 500).clamp(1.0, 10.0);
    return double.parse(severity.toStringAsFixed(1));
  }

  // --- Route Observer Detachment ---
  Future<void> _pauseAndNavigate(Widget screen) async {
    _isNavigating = true;
    try {
      await _controller.stopImageStream();
    } catch (e) {
      /* ignore */
    }

    setState(() {
      _isBackgrounded = true;
    });
    await Future.delayed(const Duration(milliseconds: 100));

    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => screen),
    );

    // WHEN THE USER RETURNS:
    if (!mounted) return;
    setState(() {
      _isBackgrounded = false;
      _isScanningActive = false; // <-- Reset the button state!
    });

    await Future.delayed(const Duration(milliseconds: 150));
    _isNavigating = false;
    _consecutiveFrames = 0;

    // The AI will sleep until the user clicks the "Begin Scan" button.
  }

  @override
  void dispose() {
    _controller.dispose();
    Tflite.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_isInitialized || _isBackgrounded) {
      return const Scaffold(
        backgroundColor: Colors.black,
        body: Center(child: CircularProgressIndicator(color: Colors.white)),
      );
    }

    final size = MediaQuery.of(context).size;

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: const Text("Skin Analyzer"),
        backgroundColor: Colors.black87,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.shopping_bag, color: Colors.tealAccent),
            onPressed: () => _pauseAndNavigate(const ProductListScreen()),
          ),
          IconButton(
            icon: const Icon(Icons.history, color: Colors.white),
            onPressed: () => _pauseAndNavigate(const HistoryScreen()),
          ),
          IconButton(
            icon: const Icon(Icons.compare, color: Colors.blueAccent),
            onPressed: () => _pauseAndNavigate(const ComparisonScreen()),
          ),
        ],
      ),
      body: Stack(
        children: [
          // 1. CAMERA LAYER
          Container(
            width: size.width,
            height: size.height,
            color: Colors.black,
            child: Center(
              child: AspectRatio(
                aspectRatio: 1 / _controller.value.aspectRatio,
                child: CameraPreview(_controller),
              ),
            ),
          ),

          // 2. THE CLINICAL SCANNING UI OVERLAY
          Positioned.fill(
            child: SafeArea(
              child: Column(
                children: [
                  const SizedBox(height: 40),

                  // --- TOP STATUS BAR ---
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black54,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (_isScanningActive) ...[
                          const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.blueAccent,
                            ),
                          ),
                          const SizedBox(width: 12),
                          const Text(
                            "Analyzing Skin Elements...",
                            style: TextStyle(
                              color: Colors.white,
                              letterSpacing: 1.2,
                            ),
                          ),
                        ] else ...[
                          const Icon(
                            Icons.camera_front,
                            color: Colors.white54,
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          const Text(
                            "Camera Ready",
                            style: TextStyle(
                              color: Colors.white54,
                              letterSpacing: 1.2,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),

                  const Spacer(),

                  // --- TARGET RETICLE ---
                  Container(
                    width: 280,
                    height: 380,
                    decoration: BoxDecoration(
                      border: Border.all(
                        color: _isScanningActive
                            ? Colors.white38
                            : Colors.white12,
                        width: 2,
                      ),
                      borderRadius: BorderRadius.circular(40),
                    ),
                    child: Stack(
                      children: [
                        Positioned(
                          top: 0,
                          left: 0,
                          child: _buildCorner(top: true, left: true),
                        ),
                        Positioned(
                          top: 0,
                          right: 0,
                          child: _buildCorner(top: true, left: false),
                        ),
                        Positioned(
                          bottom: 0,
                          left: 0,
                          child: _buildCorner(top: false, left: true),
                        ),
                        Positioned(
                          bottom: 0,
                          right: 0,
                          child: _buildCorner(top: false, left: false),
                        ),
                      ],
                    ),
                  ),

                  const Spacer(),

                  // --- BOTTOM CONTROLS ---
                  Padding(
                    padding: const EdgeInsets.only(
                      bottom: 40.0,
                      left: 20,
                      right: 20,
                    ),
                    child: _isScanningActive
                        // IF SCANNING IS ACTIVE: Show Text AND Stop Button
                        ? Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Text(
                                "Hold still. Gathering clinical data...",
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: Colors.white70,
                                  fontSize: 16,
                                ),
                              ),
                              const SizedBox(height: 15),
                              SizedBox(
                                width: double.infinity,
                                height: 50,
                                child: ElevatedButton.icon(
                                  onPressed: () async {
                                    // 1. Stop the AI Image stream safely
                                    try {
                                      await _controller.stopImageStream();
                                    } catch (e) {
                                      /* ignore if it wasn't running */
                                    }

                                    // 2. Reset the UI back to the idle state
                                    setState(() {
                                      _isScanningActive = false;
                                      _consecutiveFrames = 0;
                                    });
                                  },
                                  icon: const Icon(
                                    Icons.stop_circle,
                                    color: Colors.white,
                                  ),
                                  label: const Text(
                                    "Stop Scanning",
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.redAccent
                                        .withOpacity(0.8),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          )
                        // IF IDLE: Show Begin Scan and Gallery Buttons
                        : Row(
                            children: [
                              // 1. Begin Scan Button
                              Expanded(
                                child: SizedBox(
                                  height: 60,
                                  child: ElevatedButton.icon(
                                    onPressed: () {
                                      setState(() {
                                        _isScanningActive = true;
                                      });
                                      _startLiveAIFeed();
                                    },
                                    icon: const Icon(
                                      Icons.document_scanner,
                                      color: Colors.white,
                                    ),
                                    label: const Text(
                                      "Begin Scan",
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 18,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: Colors.blueAccent,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(20),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 15),

                              // 2. Gallery Upload Button
                              Container(
                                height: 60,
                                width: 60,
                                decoration: BoxDecoration(
                                  color: Colors.white10,
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: Colors.white24,
                                    width: 1,
                                  ),
                                ),
                                child: IconButton(
                                  icon: const Icon(
                                    Icons.photo_library,
                                    color: Colors.white,
                                    size: 28,
                                  ),
                                  tooltip: "Upload from Gallery",
                                  onPressed: _pickImageFromGallery,
                                ),
                              ),
                            ],
                          ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Helper widget to draw the clinical reticle corners
  Widget _buildCorner({required bool top, required bool left}) {
    return Container(
      width: 30,
      height: 30,
      decoration: BoxDecoration(
        border: Border(
          top: top
              ? const BorderSide(color: Colors.blueAccent, width: 4)
              : BorderSide.none,
          bottom: !top
              ? const BorderSide(color: Colors.blueAccent, width: 4)
              : BorderSide.none,
          left: left
              ? const BorderSide(color: Colors.blueAccent, width: 4)
              : BorderSide.none,
          right: !left
              ? const BorderSide(color: Colors.blueAccent, width: 4)
              : BorderSide.none,
        ),
      ),
    );
  }
}
