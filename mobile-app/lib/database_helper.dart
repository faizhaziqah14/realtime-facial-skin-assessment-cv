import 'package:flutter/services.dart' show rootBundle;
import 'package:csv/csv.dart';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import 'package:flutter/foundation.dart';
import 'dart:convert';

class DatabaseHelper {
  // 1. Initialize and open the database
  static Future<Database> initDb() async {
    final dbPath = await getDatabasesPath();
    final path = join(
      dbPath,
      'skin_analyzer.db',
    ); // Names the local database file

    return await openDatabase(
      path,
      version: 2, //
      onCreate: (db, version) async {
        // Create the table schema when the app runs for the very first time
        await db.execute('''
          CREATE TABLE scans(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            condition TEXT,
            confidence REAL,
            severity REAL,
            imagePath TEXT,
            timestamp TEXT,
            boundingBox TEXT
          )
        ''');
        await db.execute('''
          CREATE TABLE products(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name TEXT,
            brand TEXT,
            type TEXT,
            target_conditions TEXT, 
            active_ingredients TEXT
          )
        ''');
      },
      // --- DATABASE MIGRATION ---
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          debugPrint(
            "Upgrading Database to Version 2: Adding boundingBox column...",
          );
          try {
            // Safely injects the missing column into the existing database!
            await db.execute("ALTER TABLE scans ADD COLUMN boundingBox TEXT;");
          } catch (e) {
            debugPrint("Column might already exist: $e");
          }
        }
      },
    );
  }

  // 3. Function to insert a new scan into the database
  static Future<int> insertScan(Map<String, dynamic> scanData) async {
    final db = await initDb();
    return await db.insert(
      'scans',
      scanData,
      conflictAlgorithm:
          ConflictAlgorithm.replace, // Prevents duplicate entry crashes
    );
  }

  // 4. Function to retrieve all saved scans (We will use this later for the History Page)
  static Future<List<Map<String, dynamic>>> getAllScans() async {
    final db = await initDb();
    final List<Map<String, dynamic>> maps = await db.query(
      'scans',
      orderBy: 'timestamp DESC',
    );

    return List.generate(maps.length, (i) {
      // Create a mutable copy of the map
      var map = Map<String, dynamic>.from(maps[i]);

      // Decode the JSON coordinates, or default to dead-center if missing
      if (map['boundingBox'] != null) {
        map['boundingBox'] = jsonDecode(map['boundingBox']);
      } else {
        map['boundingBox'] = {'cx': 0.5, 'cy': 0.5};
      }
      return map;
    });
  }

  // 5. Function to delete a specific scan
  static Future<int> deleteScan(int id) async {
    final db = await initDb();
    return await db.delete('scans', where: 'id = ?', whereArgs: [id]);
  }

  // --- PRODUCT DATABASE FUNCTIONS ---

  // Function for the user to add their own custom products
  static Future<int> insertProduct(Map<String, dynamic> productData) async {
    final db = await initDb();

    // Convert Lists to JSON strings before saving to SQLite
    final dataToSave = {
      'name': productData['name'],
      'brand': productData['brand'],
      'type': productData['type'],
      'target_conditions': jsonEncode(productData['target_conditions']),
      'active_ingredients': jsonEncode(productData['active_ingredients']),
    };

    return await db.insert(
      'products',
      dataToSave,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // Retrieve all products and decode the JSON lists back into Dart Lists
  static Future<List<Map<String, dynamic>>> getAllProducts() async {
    final db = await initDb();
    final List<Map<String, dynamic>> maps = await db.query('products');

    return List.generate(maps.length, (i) {
      return {
        'id': maps[i]['id'],
        'name': maps[i]['name'],
        'brand': maps[i]['brand'],
        'type': maps[i]['type'],
        'target_conditions': jsonDecode(maps[i]['target_conditions']),
        'active_ingredients': jsonDecode(maps[i]['active_ingredients']),
      };
    });
  }

  // --- NEW: Function to UPDATE an existing product ---
  static Future<int> updateProduct(Map<String, dynamic> productData) async {
    final db = await initDb();

    final dataToSave = {
      'name': productData['name'],
      'brand': productData['brand'],
      'type': productData['type'],
      'target_conditions': jsonEncode(productData['target_conditions']),
      'active_ingredients': jsonEncode(productData['active_ingredients']),
    };

    return await db.update(
      'products',
      dataToSave,
      where: 'id = ?',
      whereArgs: [
        productData['id'],
      ], // Use the ID to find the exact row to update
    );
  }

  // --- NEW: Function to DELETE a product ---
  static Future<int> deleteProduct(int id) async {
    final db = await initDb();
    return await db.delete('products', where: 'id = ?', whereArgs: [id]);
  }

  // --- DATABASE SEEDING ---
  // Injects starter products into the database if it is currently empty
  // --- BULK EXCEL/CSV IMPORTER ---
  static Future<void> importFromCSV() async {
    final existingProducts = await getAllProducts();

    // Only inject if the database is completely empty
    if (existingProducts.isEmpty) {
      debugPrint("Database is empty. Importing from Excel/CSV...");

      try {
        // 1. Load the CSV file from your assets folder
        final csvData = await rootBundle.loadString(
          'assets/skincare_database.csv',
        );

        // 2. Parse the CSV file into rows and columns
        List<List<dynamic>> rows = const CsvToListConverter().convert(csvData);

        // 3. Loop through the rows (starting at index 1 to skip the header row!)
        for (int i = 1; i < rows.length; i++) {
          final row = rows[i];

          // Safely convert the comma-separated Excel cells back into Dart Lists
          List<String> conditionsList = row[3]
              .toString()
              .split(',')
              .map((e) => e.trim())
              .where((e) => e.isNotEmpty)
              .toList();

          List<String> ingredientsList = row[4]
              .toString()
              .split(',')
              .map((e) => e.trim())
              .where((e) => e.isNotEmpty)
              .toList();

          // Package the data for SQLite
          final productData = {
            'name': row[0].toString(),
            'brand': row[1].toString(),
            'type': row[2].toString(),
            'target_conditions':
                conditionsList, // SQLite will save this as JSON via your insertProduct function
            'active_ingredients': ingredientsList,
          };

          // Insert into database using your existing function
          await insertProduct(productData);
        }

        debugPrint(
          "✅ Successfully seeded database with ${rows.length - 1} products from CSV!",
        );
      } catch (e) {
        debugPrint("❌ Error loading CSV: $e");
      }
    } else {
      debugPrint("Database already has data. Skipping CSV import.");
    }
  }
}
