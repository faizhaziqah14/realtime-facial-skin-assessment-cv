import 'package:flutter/material.dart';
import 'dart:io';
import 'database_helper.dart';

class ComparisonScreen extends StatefulWidget {
  const ComparisonScreen({super.key});

  @override
  State<ComparisonScreen> createState() => _ComparisonScreenState();
}

class _ComparisonScreenState extends State<ComparisonScreen> {
  List<Map<String, dynamic>> _allScans = [];
  List<Map<String, dynamic>> _filteredScans = [];
  bool _isLoading = true;
  String _selectedCondition = "All";
  List<String> _availableConditions = ["All"];

  @override
  void initState() {
    super.initState();
    _fetchScans();
  }

  Future<void> _fetchScans() async {
    final scans = await DatabaseHelper.getAllScans();

    Set<String> conditions = {"All"};
    for (var scan in scans) {
      conditions.add(scan['condition'].toString().toUpperCase());
    }

    setState(() {
      _allScans = scans;
      _filteredScans = scans;
      _availableConditions = conditions.toList();
      _isLoading = false;
    });
  }

  void _filterScans(String? condition) {
    if (condition == null) return;
    setState(() {
      _selectedCondition = condition;
      if (condition == "All") {
        _filteredScans = _allScans;
      } else {
        _filteredScans = _allScans
            .where(
              (scan) => scan['condition'].toString().toUpperCase() == condition,
            )
            .toList();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: const Text("Progress Tracker"),
        backgroundColor: Colors.black87,
        elevation: 0,
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16.0),
            child: DropdownButton<String>(
              value: _selectedCondition,
              dropdownColor: Colors.grey[900],
              style: const TextStyle(
                color: Colors.blueAccent,
                fontWeight: FontWeight.bold,
              ),
              underline: const SizedBox(),
              icon: const Icon(Icons.filter_list, color: Colors.blueAccent),
              items: _availableConditions.map((String condition) {
                return DropdownMenuItem<String>(
                  value: condition,
                  child: Text(condition),
                );
              }).toList(),
              onChanged: _filterScans,
            ),
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: Colors.white))
          : _filteredScans.isEmpty
          ? const Center(
              child: Text(
                "No scans available for comparison.",
                style: TextStyle(color: Colors.white54),
              ),
            )
          : Column(
              children: [
                const SizedBox(height: 10),
                const Text(
                  "Scroll to compare progression",
                  style: TextStyle(color: Colors.white54, fontSize: 14),
                ),
                const SizedBox(height: 10),

                // --- NEW: THE VERTICAL GRID VIEW ---
                Expanded(
                  child: GridView.builder(
                    padding: const EdgeInsets.all(16),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2, // 2 items per row
                          crossAxisSpacing: 12, // Horizontal spacing
                          mainAxisSpacing: 12, // Vertical spacing
                          childAspectRatio:
                              0.75, // Makes the cards tall rectangles
                        ),
                    itemCount: _filteredScans.length,
                    itemBuilder: (context, index) {
                      final scan = _filteredScans[index];

                      DateTime date = DateTime.parse(scan['timestamp']);
                      String formattedDate =
                          "${date.day}/${date.month}/${date.year}";

                      return _buildSmartAlignCard(scan, formattedDate);
                    },
                  ),
                ),
              ],
            ),
    );
  }

  // --- UPDATED SMART ALIGN CARD FOR GRID LAYOUT ---
  Widget _buildSmartAlignCard(Map<String, dynamic> scan, String date) {
    Map<dynamic, dynamic> box = scan['boundingBox'] ?? {};
    double cx = box['cx'] ?? 0.5;
    double cy = box['cy'] ?? 0.5;

    double alignX = (cx * 2) - 1;
    double alignY = (cy * 2) - 1;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white10,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white24, width: 1),
        boxShadow: const [
          BoxShadow(color: Colors.black54, blurRadius: 8, offset: Offset(0, 4)),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Stack(
          children: [
            // 1. The Smart Aligned Image
            SizedBox.expand(
              child: Transform.scale(
                scale:
                    2.0, // Zoom in extra close since the cards are smaller now!
                alignment: Alignment(alignX, alignY),
                child: Image.file(File(scan['imagePath']), fit: BoxFit.cover),
              ),
            ),

            // 2. The Gradient Overlay
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              height: 100, // Smaller gradient for grid card
              child: Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                    colors: [Colors.black87, Colors.transparent],
                  ),
                ),
              ),
            ),

            // 3. The Clinical Data (Resized for 2-column grid)
            Positioned(
              bottom: 12,
              left: 12,
              right: 12,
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
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.0,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.blueAccent.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.blueAccent, width: 0.5),
                    ),
                    child: Text(
                      date,
                      style: const TextStyle(
                        color: Colors.blueAccent,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    "Severity: ${scan['severity']}",
                    style: TextStyle(
                      color: scan['severity'] > 6.0
                          ? Colors.redAccent
                          : Colors.orangeAccent,
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
