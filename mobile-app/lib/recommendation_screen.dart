import 'package:flutter/material.dart';
import 'recommendation_engine.dart';
import 'add_product_screen.dart';

class RecommendationScreen extends StatefulWidget {
  final String condition;
  final double severity;

  // This screen requires the user's condition and severity to function!
  const RecommendationScreen({
    super.key,
    required this.condition,
    required this.severity,
  });

  @override
  State<RecommendationScreen> createState() => _RecommendationScreenState();
}

class _RecommendationScreenState extends State<RecommendationScreen> {
  List<Map<String, dynamic>> _recommendedProducts = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _fetchRecommendations();
  }

  Future<void> _fetchRecommendations() async {
    // Run the algorithm using the data passed into this screen
    final products = await RecommendationEngine.getRecommendations(
      widget.condition,
      widget.severity,
    );

    setState(() {
      _recommendedProducts = products;
      _isLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: const Text("Your Prescribed Routine"),
        backgroundColor: Colors.black87,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.add_box, color: Colors.blueAccent),
            tooltip: "Add Custom Product",
            onPressed: () async {
              // Wait for the AddProductScreen to close
              final bool? productAdded = await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const AddProductScreen(),
                ),
              );

              // If it returns true (meaning a product was saved), instantly refresh the algorithm!
              if (productAdded == true) {
                setState(() {
                  _isLoading = true;
                });
                _fetchRecommendations();
              }
            },
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: Colors.white))
          : _recommendedProducts.isEmpty
          ? _buildEmptyState()
          : _buildProductList(),
    );
  }

  // What to show if the database is empty (which it currently is!)
  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.inventory_2_outlined,
              size: 80,
              color: Colors.white24,
            ),
            const SizedBox(height: 20),
            Text(
              "Analyzing for ${widget.condition} (Severity: ${widget.severity})...\n\nNo matching products found in the database yet!",
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white54, fontSize: 16),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProductList() {
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _recommendedProducts.length, // This is now the number of STEPS
      itemBuilder: (context, stepIndex) {
        // Extract the step data
        final stepData = _recommendedProducts[stepIndex];
        final String stepTitle = stepData['step_title'];
        final List<Map<String, dynamic>> options =
            List<Map<String, dynamic>>.from(stepData['options']);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // --- THE STEP HEADER ---
            Padding(
              padding: const EdgeInsets.only(top: 16.0, bottom: 12.0),
              child: Row(
                children: [
                  const Icon(
                    Icons.check_circle,
                    color: Colors.blueAccent,
                    size: 24,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    stepTitle,
                    style: const TextStyle(
                      color: Colors.blueAccent,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.2,
                    ),
                  ),
                ],
              ),
            ),

            // --- THE PRODUCT OPTIONS FOR THIS STEP ---
            ...options.asMap().entries.map((entry) {
              int optionIndex = entry.key;
              var product = entry.value;
              final ingredients = List<String>.from(
                product['active_ingredients'],
              );

              // Only give the gold star to the #1 choice in this category
              bool isTopMatch = optionIndex == 0;

              return Card(
                color: Colors.white10,
                margin: const EdgeInsets.only(
                  bottom: 12,
                  left: 16,
                ), // Indented slightly to group under the step
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(15),
                  side: BorderSide(
                    color: isTopMatch
                        ? Colors.amber.withOpacity(0.5)
                        : Colors.white12,
                    width: isTopMatch ? 2 : 1,
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Badge Row
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            isTopMatch
                                ? "🌟 #1 RECOMMENDATION"
                                : "Alternative Option",
                            style: TextStyle(
                              color: isTopMatch ? Colors.amber : Colors.white54,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 1.2,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),

                      // Product Info
                      Text(
                        product['name'],
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        product['brand'],
                        style: const TextStyle(
                          color: Colors.white54,
                          fontSize: 14,
                        ),
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 12.0),
                        child: Divider(color: Colors.white24, height: 1),
                      ),

                      // Ingredients
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: ingredients.map((ingredient) {
                          return Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.greenAccent.withOpacity(0.2),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: Colors.greenAccent.withOpacity(0.5),
                              ),
                            ),
                            child: Text(
                              ingredient,
                              style: const TextStyle(
                                color: Colors.greenAccent,
                                fontSize: 12,
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ],
                  ),
                ),
              );
            }),

            const SizedBox(height: 10), // Spacing before the next Step Category
          ],
        );
      },
    );
  }
}
