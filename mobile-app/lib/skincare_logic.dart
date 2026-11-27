class SkincareLogic {
  static const Map<String, List<String>> conditionToIngredients = {
    'acne': [
      'salicylic acid',
      'tea tree',
      'benzoyl peroxide',
      'niacinamide',
      'sulfur',
    ],
    'dryness': [
      'hyaluronic acid',
      'ceramide',
      'glycerin',
      'squalane',
      'panthenol',
    ],
    'wrinkles': [
      'retinol',
      'peptides',
      'vitamin c',
      'bakuchiol',
      'glycolic acid',
    ],
    'enlarged pores': [
      'niacinamide',
      'bha',
      'salicylic acid',
      'clay',
      'retinol',
    ],
    'hyperpigmentation': [
      'vitamin c',
      'alpha arbutin',
      'tranexamic acid',
      'kojic acid',
      'niacinamide',
      'licorice root',
    ],
    'normal': ['sunscreen', 'green tea', 'centella', 'niacinamide'],
  };

  static String? validateProductEntry(
    List<String> conditions,
    List<String> ingredients,
  ) {
    if (conditions.isEmpty) {
      return "Please select at least one target condition.";
    }
    if (ingredients.isEmpty) {
      return "Please add at least one active ingredient.";
    }

    List<String> cleanIngredients = ingredients
        .map((e) => e.toLowerCase().trim())
        .where((e) => e.isNotEmpty)
        .toList();

    for (String condition in conditions) {
      String cleanCondition = condition.toLowerCase().trim().replaceAll(
        '_',
        ' ',
      );

      if (conditionToIngredients.containsKey(cleanCondition)) {
        List<String> requiredIngredients =
            conditionToIngredients[cleanCondition]!;

        bool hasMatchingIngredient = cleanIngredients.any(
          (ing) => requiredIngredients.any((req) => ing.contains(req)),
        );

        if (!hasMatchingIngredient) {
          return "Invalid Product: A product targeting '${cleanCondition.toUpperCase()}' must contain at least one of these proven ingredients: ${requiredIngredients.join(', ')}.";
        }
      }
    }
    return null;
  }
}
