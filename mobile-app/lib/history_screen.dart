import 'dart:io';
import 'package:flutter/material.dart';
import 'database_helper.dart';
import 'diagnosis_screen.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  List<Map<String, dynamic>> _scans = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    final scans = await DatabaseHelper.getAllScans();
    setState(() {
      _scans = scans;
      _isLoading = false;
    });
  }

  String _formatDate(String timestamp) {
    DateTime date = DateTime.parse(timestamp);
    return "${date.day}/${date.month}/${date.year} at ${date.hour}:${date.minute.toString().padLeft(2, '0')}";
  }

  Future<void> _deleteScan(int id, String imagePath) async {
    bool confirm =
        await showDialog(
          context: context,
          builder: (context) => AlertDialog(
            backgroundColor: Colors.grey[900],
            title: const Text(
              "Delete Scan?",
              style: TextStyle(color: Colors.white),
            ),
            content: const Text(
              "Are you sure you want to delete this scan? This cannot be undone.",
              style: TextStyle(color: Colors.white70),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text(
                  "Cancel",
                  style: TextStyle(color: Colors.blueAccent),
                ),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text(
                  "Delete",
                  style: TextStyle(color: Colors.redAccent),
                ),
              ),
            ],
          ),
        ) ??
        false;

    if (confirm) {
      await DatabaseHelper.deleteScan(id);

      final file = File(imagePath);
      if (await file.exists()) {
        await file.delete();
      }

      _loadHistory();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Scan deleted successfully.'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: const Text("Skin Analysis History"),
        backgroundColor: Colors.black87,
        elevation: 0,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: Colors.white))
          : _scans.isEmpty
          ? const Center(
              child: Text(
                "No scans saved yet.\nTake a snapshot to start tracking!",
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white54, fontSize: 16),
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: _scans.length,
              itemBuilder: (context, index) {
                final scan = _scans[index];
                final imageFile = File(scan['imagePath']);

                return Card(
                  color: Colors.white10,
                  margin: const EdgeInsets.only(bottom: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        ClipRidge(
                          borderRadius: BorderRadius.circular(10),
                          child: imageFile.existsSync()
                              ? Image.file(
                                  imageFile,
                                  width: 80,
                                  height: 80,
                                  fit: BoxFit.cover,
                                )
                              : Container(
                                  width: 80,
                                  height: 80,
                                  color: Colors.grey[800],
                                  child: const Icon(
                                    Icons.broken_image,
                                    color: Colors.white54,
                                  ),
                                ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                scan['condition']
                                    .toString()
                                    .replaceAll('_', ' ')
                                    .toUpperCase(),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                "Confidence: ${(scan['confidence'] * 100).toStringAsFixed(1)}%",
                                style: TextStyle(
                                  color: scan['confidence'] > 0.7
                                      ? Colors.greenAccent
                                      : Colors.orangeAccent,
                                  fontSize: 14,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                "Severity: ${scan['severity']} / 10.0",
                                style: const TextStyle(
                                  color: Colors.pinkAccent,
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                _formatDate(scan['timestamp']),
                                style: const TextStyle(
                                  color: Colors.white54,
                                  fontSize: 12,
                                ),
                              ),
                              const SizedBox(height: 12),

                              // --- UPDATED ROUTING BUTTON ---
                              SizedBox(
                                height: 30,
                                child: ElevatedButton(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.blueAccent
                                        .withOpacity(0.2),
                                    foregroundColor: Colors.blueAccent,
                                    elevation: 0,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                  ),
                                  onPressed: () {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (context) => DiagnosisScreen(
                                          imagePath: scan['imagePath'] ?? '',
                                          condition:
                                              scan['condition'] ?? 'Unknown',
                                          // Safe casting numeric types to double preventing SQLite integer type exceptions
                                          confidence:
                                              (scan['confidence'] as num?)
                                                  ?.toDouble() ??
                                              0.0,
                                          severity:
                                              (scan['severity'] as num?)
                                                  ?.toDouble() ??
                                              0.0,
                                          boundingBox:
                                              const {}, // Fallback empty map configuration
                                        ),
                                      ),
                                    );
                                  },
                                  child: const Text(
                                    "Diagnosis", // <-- Changed from "Get Routine"
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ),
                              // ---------------------------------
                            ],
                          ),
                        ),
                        IconButton(
                          icon: const Icon(
                            Icons.delete_outline,
                            color: Colors.redAccent,
                          ),
                          onPressed: () =>
                              _deleteScan(scan['id'], scan['imagePath']),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}

class ClipRidge extends StatelessWidget {
  final Widget child;
  final BorderRadius borderRadius;
  const ClipRidge({super.key, required this.child, required this.borderRadius});
  @override
  Widget build(BuildContext context) {
    return ClipRRect(borderRadius: borderRadius, child: child);
  }
}
