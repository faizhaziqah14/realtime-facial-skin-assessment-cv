import 'database_helper.dart';
import 'skincare_logic.dart';

class RecommendationEngine {
  static Future<List<Map<String, dynamic>>> getRecommendations(
    String detectedCondition,
    double severityScore,
  ) async {
    List<Map<String, dynamic>> allProducts =
        await DatabaseHelper.getAllProducts();
    List<Map<String, dynamic>> routineSteps = [];

    String condition = detectedCondition.toLowerCase().trim().replaceAll(
      '_',
      ' ',
    );

    // Fetch the required ingredients for this condition from the Master Dictionary
    List<String> requiredIngredients =
        SkincareLogic.conditionToIngredients[condition] ?? [];

    List<Map<String, dynamic>> getTopOptionsForStep(String expectedType) {
      // 1. Filter by Product Type (Cleanser, Serum, Moisturizer)
      var typeMatches = allProducts
          .where(
            (p) => p['type'].toString().toLowerCase().contains(
              expectedType.toLowerCase(),
            ),
          )
          .toList();

      if (typeMatches.isEmpty) return [];

      List<Map<String, dynamic>> validProducts = [];

      // 2. Evaluate every product using element array matching
      for (var product in typeMatches) {
        // Safely parse dynamically typed lists from decoded SQLite fields
        List<dynamic> rawTargets = product['target_conditions'] ?? [];
        List<dynamic> rawIngredients = product['active_ingredients'] ?? [];

        // Normalize list contents to uniform lowercase comparison arrays
        List<String> productTargets = rawTargets
            .map((e) => e.toString().toLowerCase().trim())
            .toList();
        List<String> productIngredients = rawIngredients
            .map((e) => e.toString().toLowerCase().trim())
            .toList();

        // --- UPGRADED ARRAY-BASED MATCHING ENGINE ---
        bool targetsCondition = productTargets.contains(condition);
        bool isGeneralFallback =
            productTargets.contains('normal') ||
            productTargets.contains('all skin types');

        // Element-by-element cross-reference check
        bool containsProvenIngredient = requiredIngredients.any(
          (reqIng) =>
              productIngredients.any((prodIng) => prodIng.contains(reqIng)),
        );

        int score = 0;

        if (condition != 'normal') {
          // Rule A: Direct match for the target condition with verified active chemistry
          if (targetsCondition && containsProvenIngredient) {
            score += 100;
          }
          // Rule B: Claims to treat the issue but lacks clinical active ingredients (REJECT)
          else if (targetsCondition && !containsProvenIngredient) {
            continue;
          }
          // Rule C: Basic support option allowed as a lower-scoring fallback
          else if (isGeneralFallback &&
              !productIngredients.any((ing) => ing.contains("acid")) &&
              !productIngredients.any((ing) => ing.contains("retinol"))) {
            score += 20;
          }
          // Rule D: Belongs to an unaligned condition pathway (REJECT)
          else {
            continue;
          }
        } else {
          // Scoring parameters optimized for clear/normal baseline skin profiles
          if (isGeneralFallback && containsProvenIngredient) {
            score += 100;
          } else if (isGeneralFallback) {
            score += 50;
          } else {
            continue;
          }
        }

        // --- SECONDARY SEVERITY-BASED SORTING SYSTEM ---
        if (severityScore >= 7.0) {
          // Direct aggressive compounds to the top for high severity scores
          if (productIngredients.any(
            (ing) =>
                ing.contains("salicylic") ||
                ing.contains("retinol") ||
                ing.contains("benzoyl") ||
                ing.contains("aha") ||
                ing.contains("bha") ||
                ing.contains("glycolic"),
          )) {
            score += 30;
          }
        } else {
          // Direct soothing and skin-barrier barrier restoration agents to the top for low severity scores
          if (productIngredients.any(
            (ing) =>
                ing.contains("niacinamide") ||
                ing.contains("centella") ||
                ing.contains("ceramide") ||
                ing.contains("panthenol"),
          )) {
            score += 30;
          }
        }

        if (score > 0) {
          validProducts.add({...product, 'matchScore': score});
        }
      }

      // Sort with highest match score appearing first
      validProducts.sort((a, b) => b['matchScore'].compareTo(a['matchScore']));
      return validProducts;
    }

    // --- BUILD THE THREE-STEP ROUTINE VIEW CONFIGURATION ---
    var cleansers = getTopOptionsForStep('cleanser');
    if (cleansers.isNotEmpty) {
      routineSteps.add({'step_title': 'Step 1: Cleanse', 'options': cleansers});
    }

    if (condition != 'normal') {
      var treatments = getTopOptionsForStep('serum');
      if (treatments.isEmpty) treatments = getTopOptionsForStep('treatment');

      if (treatments.isNotEmpty) {
        routineSteps.add({
          'step_title': 'Step 2: Treat (${detectedCondition.toUpperCase()})',
          'options': treatments,
        });
      }
    }

    var moisturizers = getTopOptionsForStep('moisturizer');
    if (moisturizers.isNotEmpty) {
      routineSteps.add({
        'step_title': 'Step 3: Moisturize & Protect',
        'options': moisturizers,
      });
    }

    return routineSteps;
  }
}
