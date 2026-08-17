import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter/foundation.dart';
import '../config/api.dart';

/// Food search service that searches foods from the database via API.
/// Supports thousands of foods stored in the database with images.
class FoodSearchService {
  static String get baseUrl => ApiConfig.baseUrl;

  /// Search for foods by name (case-insensitive, partial match)
  /// Returns a list of foods from the database
  static Future<List<Map<String, dynamic>>> searchFoods(String query) async {
    if (query.trim().isEmpty) {
      return [];
    }

    try {
      final uri = Uri.parse(
        '$baseUrl/api/foods/search',
      ).replace(queryParameters: {'q': query.trim(), 'limit': '50'});

      final response = await http
          .get(uri)
          .timeout(
            const Duration(seconds: 10),
            onTimeout: () {
              throw Exception('Connection timeout');
            },
          );

      if (response.statusCode == 200) {
        final List<dynamic> data = json.decode(response.body);
        return data.cast<Map<String, dynamic>>();
      } else {
        throw Exception('Failed to search foods: ${response.statusCode}');
      }
    } catch (e) {
      debugPrint('Error searching foods: $e');
      // Return empty list on error instead of throwing
      return [];
    }
  }

  /// Get a food by ID from the database
  static Future<Map<String, dynamic>?> getFoodById(int id) async {
    try {
      final uri = Uri.parse('$baseUrl/api/foods/$id');
      final response = await http
          .get(uri)
          .timeout(
            const Duration(seconds: 10),
            onTimeout: () {
              throw Exception('Connection timeout');
            },
          );

      if (response.statusCode == 200) {
        return Map<String, dynamic>.from(json.decode(response.body));
      } else if (response.statusCode == 404) {
        return null;
      } else {
        throw Exception('Failed to fetch food: ${response.statusCode}');
      }
    } catch (e) {
      debugPrint('Error fetching food: $e');
      return null;
    }
  }
}
