import 'package:flutter/material.dart';
import 'dart:io';

import 'skincare_logic.dart'; // The Master Dictionary
import 'recommendation_screen.dart'; // Where we will route them next!

class DiagnosisScreen extends StatelessWidget {
  final String imagePath;
  final String condition;
  final double confidence;
  final double severity;
  final Map<dynamic, dynamic> boundingBox;

  const DiagnosisScreen({
    super.key,
    required this.imagePath,
    required this.condition,
    required this.confidence,
    required this.severity,
    required this.boundingBox,
  });

  @override
  Widget build(BuildContext context) {
    // Query the dictionary to get the required ingredients for this condition
    final String safeCondition = condition
        .toLowerCase()
        .replaceAll('_', ' ')
        .trim();
    final List<String> requiredIngredients =
        SkincareLogic.conditionToIngredients[safeCondition] ?? [];

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: const Text("Analysis Complete"),
        backgroundColor: Colors.black87,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // 1. The Captured Image
              Container(
                decoration: BoxDecoration(
                  border: Border.all(
                    color: Colors.blueAccent.withOpacity(0.5),
                    width: 3,
                  ),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(17),
                  child: Image.file(
                    File(imagePath),
                    height: 250,
                    width: 250,
                    fit: BoxFit.cover,
                  ),
                ),
              ),
              const SizedBox(height: 30),

              // 2. The Diagnosis
              Text(
                condition.toString().replaceAll('_', ' ').toUpperCase(),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.5,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                "Severity Score: $severity / 10.0",
                style: TextStyle(
                  color: severity > 6.0
                      ? Colors.redAccent
                      : Colors.orangeAccent,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24.0),
                child: Divider(color: Colors.white24, height: 1),
              ),

              // 3. The Ingredient Education Interstitial
              if (safeCondition != 'normal') ...[
                const Text(
                  "Clinical Recommendation",
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 14,
                    letterSpacing: 1.2,
                  ),
                ),
                const SizedBox(height: 10),
                const Text(
                  "To safely and effectively treat this condition, your routine must include products formulated with one or more of these active ingredients:",
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white54,
                    fontSize: 14,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 20),

                // Display the ingredients as clinical "Chips"
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  alignment: WrapAlignment.center,
                  children: requiredIngredients.map((ingredient) {
                    return Chip(
                      label: Text(
                        ingredient.toUpperCase(),
                        style: const TextStyle(
                          color: Colors.greenAccent,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      backgroundColor: Colors.greenAccent.withOpacity(0.1),
                      side: BorderSide(
                        color: Colors.greenAccent.withOpacity(0.5),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                    );
                  }).toList(),
                ),
              ] else ...[
                // If the skin is completely normal and healthy!
                const Icon(Icons.verified, color: Colors.greenAccent, size: 60),
                const SizedBox(height: 15),
                const Text(
                  "Your skin barrier is healthy and balanced! We will recommend a gentle, protective routine to maintain this baseline.",
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 16,
                    height: 1.5,
                  ),
                ),
              ],

              const SizedBox(height: 40),

              // 4. The Bridge to the Routine
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () {
                    // Navigate to the Engine to build the routine!
                    Navigator.pushReplacement(
                      context,
                      MaterialPageRoute(
                        builder: (context) => RecommendationScreen(
                          condition: condition,
                          severity: severity,
                        ),
                      ),
                    );
                  },
                  icon: const Icon(Icons.science, color: Colors.white),
                  label: const Text(
                    "Find Formulated Products",
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blueAccent,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(15),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
