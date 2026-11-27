import 'package:flutter/material.dart';
import 'database_helper.dart';
import 'skincare_logic.dart'; // 

class AddProductScreen extends StatefulWidget {
  final Map<String, dynamic>? existingProduct;

  const AddProductScreen({super.key, this.existingProduct});

  @override
  State<AddProductScreen> createState() => _AddProductScreenState();
}

class _AddProductScreenState extends State<AddProductScreen> {
  final _formKey = GlobalKey<FormState>();

  final _nameController = TextEditingController();
  final _brandController = TextEditingController();
  final _typeController = TextEditingController();
  final _conditionsController = TextEditingController();
  final _ingredientsController = TextEditingController();

  bool _isSaving = false;
  bool _isEditing = false;

  @override
  void initState() {
    super.initState();

    if (widget.existingProduct != null) {
      _isEditing = true;
      _nameController.text = widget.existingProduct!['name'];
      _brandController.text = widget.existingProduct!['brand'];
      _typeController.text = widget.existingProduct!['type'];

      List<dynamic> conditions = widget.existingProduct!['target_conditions'];
      _conditionsController.text = conditions.join(', ');

      List<dynamic> ingredients = widget.existingProduct!['active_ingredients'];
      _ingredientsController.text = ingredients.join(', ');
    }
  }

  Future<void> _saveProduct() async {
    if (_formKey.currentState!.validate()) {
      setState(() {
        _isSaving = true;
      });

      // 1. Extract the lists from the text boxes
      List<String> conditionsList = _conditionsController.text
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();

      List<String> ingredientsList = _ingredientsController.text
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();

      // --- 2. THE STRICT GATEKEEPER (NEW LOGIC) ---
      // Cross-reference the inputs with the SkincareLogic master dictionary
      String? validationError = SkincareLogic.validateProductEntry(
        conditionsList,
        ingredientsList,
      );

      if (validationError != null) {
        // Validation Failed! Block the save and throw the red error message.
        if (mounted) {
          setState(() {
            _isSaving = false;
          }); // Turn off the loading spinner
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                validationError,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              backgroundColor: Colors.redAccent,
              duration: const Duration(seconds: 4), // Give them time to read it
            ),
          );
        }
        return; // HALT EXECUTION: Do not proceed to the database!
      }
      // ---------------------------------------------

      // 3. Validation Passed! Package the data and save to SQLite
      final productData = {
        'name': _nameController.text.trim(),
        'brand': _brandController.text.trim(),
        'type': _typeController.text.trim(),
        'target_conditions': conditionsList,
        'active_ingredients': ingredientsList,
      };

      if (_isEditing) {
        productData['id'] = widget.existingProduct!['id'];
        await DatabaseHelper.updateProduct(productData);
      } else {
        await DatabaseHelper.insertProduct(productData);
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _isEditing
                  ? 'Product Updated Successfully!'
                  : 'Product Added Successfully!',
            ),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.pop(context, true);
      }
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _brandController.dispose();
    _typeController.dispose();
    _conditionsController.dispose();
    _ingredientsController.dispose();
    super.dispose();
  }

  Widget _buildTextField(
    TextEditingController controller,
    String label,
    String hint, {
    int maxLines = 1,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16.0),
      child: TextFormField(
        controller: controller,
        maxLines: maxLines,
        style: const TextStyle(color: Colors.white),
        decoration: InputDecoration(
          labelText: label,
          labelStyle: const TextStyle(color: Colors.white54),
          hintText: hint,
          hintStyle: const TextStyle(color: Colors.white24),
          filled: true,
          fillColor: Colors.white10,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide.none,
          ),
        ),
        validator: (value) => value == null || value.trim().isEmpty
            ? 'Please enter $label'
            : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: Text(_isEditing ? "Edit Product" : "Add Custom Product"),
        backgroundColor: Colors.black87,
        elevation: 0,
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            _buildTextField(
              _nameController,
              "Product Name",
              "e.g. Hydrating Cleanser",
            ),
            _buildTextField(_brandController, "Brand", "e.g. CeraVe"),
            _buildTextField(
              _typeController,
              "Type",
              "e.g. Cleanser, Serum, Moisturizer",
            ),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8.0),
              child: Divider(color: Colors.white24),
            ),
            _buildTextField(
              _conditionsController,
              "Target Conditions (Comma Separated)",
              "e.g. acne, dryness",
              maxLines: 2,
            ),
            _buildTextField(
              _ingredientsController,
              "Active Ingredients (Comma Separated)",
              "e.g. salicylic acid, hyaluronic acid",
              maxLines: 2,
            ),
            const SizedBox(height: 20),
            SizedBox(
              height: 50,
              child: ElevatedButton(
                onPressed: _isSaving ? null : _saveProduct,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.blueAccent,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: _isSaving
                    ? const CircularProgressIndicator(color: Colors.white)
                    : Text(
                        _isEditing ? "Update Product" : "Save Product",
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
