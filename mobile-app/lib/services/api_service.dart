import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:file_picker/file_picker.dart';
import 'firebase_service.dart';
import '../config/api.dart';
import 'package:flutter/foundation.dart';

class ApiService {
  // Use 192.0.2.1 for Android emulator, 192.0.2.1 for physical device/web
  //static const String baseUrl = 'http://192.0.2.1:3000/api';
  // Alternative for physical device: 'http://192.0.2.1:3000/api'
  // Get base URL from ApiConfig (adapts to platform: Android emulator, iOS, web, etc.)
  //static String get baseUrl => '${ApiConfig.baseUrl}/api';
  static String get baseUrl => ApiConfig.baseUrl;

  // Helper method to get headers with cache-busting for refresh operations
  static Map<String, String> get noCacheHeaders => {
    'Content-Type': 'application/json',
    'Cache-Control': 'no-cache, no-store, must-revalidate',
    'Pragma': 'no-cache',
    'Expires': '0',
  };

  // Submit nutritionist application
  static Future<Map<String, dynamic>> submitApplication({
    required String fullName,
    required String email,
    required String phone,
    required String qualification,
    required String password,
    String? about,
    String? specializations,
    required PlatformFile resumeFile,
    String? gender,
  }) async {
    try {
      final fcmToken = await FirebaseService.getStoredFCMToken();

      var request = http.MultipartRequest(
        'POST',
        Uri.parse('$baseUrl/api/nutritionist/apply'),
      );

      // Add form fields
      request.fields['fullName'] = fullName;
      request.fields['email'] = email;
      request.fields['phone'] = phone;
      request.fields['qualification'] = qualification;
      request.fields['password'] = password;
      request.fields['fcmToken'] = fcmToken ?? '';
      if (about != null && about.isNotEmpty) {
        request.fields['about'] = about;
      }
      if (specializations != null && specializations.isNotEmpty) {
        request.fields['specializations'] = specializations;
      }
      if (gender != null && gender.isNotEmpty) {
        request.fields['gender'] = gender;
      }

      // Add file
      if (resumeFile.readStream != null) {
        request.files.add(
          http.MultipartFile(
            'resume',
            resumeFile.readStream!,
            resumeFile.size,
            filename: resumeFile.name,
          ),
        );
      } else {
        // Fallback: read file from path
        final file = File(resumeFile.path!);
        final bytes = await file.readAsBytes();
        request.files.add(
          http.MultipartFile.fromBytes(
            'resume',
            bytes,
            filename: resumeFile.name,
          ),
        );
      }

      var response = await request.send();
      var responseBody = await response.stream.bytesToString();

      if (response.statusCode == 200) {
        return json.decode(responseBody);
      } else {
        return {
          'success': false,
          'error':
              'Failed to submit application: ${json.decode(responseBody)['error']}',
        };
      }
    } catch (e) {
      return {'success': false, 'error': 'Network error: $e'};
    }
  }

  // Check application status
  static Future<Map<String, dynamic>> checkApplicationStatus(
    String email,
  ) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/api/nutritionist/check-status'),
        headers: noCacheHeaders,
        body: json.encode({'email': email}),
      );

      if (response.statusCode == 200) {
        return json.decode(response.body);
      } else {
        return {
          'status': 'error',
          'message': 'Failed to check application status',
        };
      }
    } catch (e) {
      return {'status': 'error', 'message': 'Network error: $e'};
    }
  }

  // Validate email and phone uniqueness
  static Future<Map<String, dynamic>> validateEmailOrPhone({
    String? email,
    String? phone,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/api/nutritionist/validate'),
        headers: noCacheHeaders,
        body: json.encode({
          if (email != null && email.isNotEmpty) 'email': email,
          if (phone != null && phone.isNotEmpty) 'phone': phone,
        }),
      );

      debugPrint('📩 Status: ${response.statusCode}');
      debugPrint('📩 Body: ${response.body}');

      // Ensure response is JSON before decoding
      if (response.headers['content-type']?.contains('application/json') ??
          false) {
        final body = json.decode(response.body);

        if (response.statusCode == 200) {
          // ✅ No duplicates
          return {'available': true, 'message': body['message'] ?? 'Available'};
        } else {
          // ⚠️ Duplicate or validation error
          return {
            'available': false,
            'field': body['field'] ?? 'unknown',
            'message': body['error'] ?? body['message'] ?? 'Validation failed',
          };
        }
      } else {
        // ⚠️ Response is HTML (wrong IP or backend not found)
        return {
          'available': false,
          'message':
              'Server did not return JSON (check baseUrl or server connection).',
        };
      }
    } catch (e) {
      // ⚠️ Network or parsing error
      return {'available': false, 'message': 'Network error: $e'};
    }
  }

  // Get all applications (for admin)
  static Future<List<Map<String, dynamic>>> getApplications() async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/admin/applications'),
        headers: noCacheHeaders,
      );

      if (response.statusCode == 200) {
        List<dynamic> data = json.decode(response.body);
        return data.cast<Map<String, dynamic>>();
      } else {
        return [];
      }
    } catch (e) {
      debugPrint('Error fetching applications: $e');
      return [];
    }
  }

  // Approve application
  // Note: This is typically called from admin web, but kept for mobile app if needed
  static Future<Map<String, dynamic>> approveApplication(
    int applicationId,
    int adminId,
  ) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/api/admin/approve-application'),
        headers: noCacheHeaders,
        body: json.encode({'applicationId': applicationId, 'adminId': adminId}),
      );

      if (response.statusCode == 200) {
        return json.decode(response.body);
      } else {
        return {'success': false, 'error': 'Failed to approve application'};
      }
    } catch (e) {
      return {'success': false, 'error': 'Network error: $e'};
    }
  }

  // Reject application
  // Note: This is typically called from admin web, but kept for mobile app if needed
  static Future<Map<String, dynamic>> rejectApplication(
    int applicationId,
    int adminId,
    String rejectionReason,
  ) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/api/admin/reject-application'),
        headers: noCacheHeaders,
        body: json.encode({
          'applicationId': applicationId,
          'adminId': adminId,
          'rejectionReason': rejectionReason,
        }),
      );

      if (response.statusCode == 200) {
        return json.decode(response.body);
      } else {
        return {'success': false, 'error': 'Failed to reject application'};
      }
    } catch (e) {
      return {'success': false, 'error': 'Network error: $e'};
    }
  }

  // Get all approved nutritionists with ratings
  static Future<List<Map<String, dynamic>>> getNutritionists() async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/nutritionists'),
        headers: noCacheHeaders,
      );

      if (response.statusCode == 200) {
        final List<dynamic> data = json.decode(response.body);
        return data.cast<Map<String, dynamic>>().map((item) {
          final map = Map<String, dynamic>.from(item);
          map['specializations_list'] =
              (map['specializations_list'] as List?)?.cast<String>() ?? [];
          map['experiences'] =
              (map['experiences'] as List?)
                  ?.map((e) => Map<String, dynamic>.from(e))
                  .toList() ??
              [];
          return map;
        }).toList();
      } else {
        debugPrint(
          'Error fetching nutritionists: Status ${response.statusCode}',
        );
        return [];
      }
    } catch (e) {
      debugPrint('Error fetching nutritionists: $e');
      return [];
    }
  }

  static Future<List<Map<String, dynamic>>> getNutritionistReviews(
    int nutritionistId,
  ) async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/nutritionists/$nutritionistId/reviews'),
        headers: noCacheHeaders,
      );

      if (response.statusCode == 200) {
        final List<dynamic> data = json.decode(response.body);
        return data.cast<Map<String, dynamic>>();
      } else {
        debugPrint(
          'Error fetching nutritionist reviews: Status ${response.statusCode}',
        );
        return [];
      }
    } catch (e) {
      debugPrint('Error fetching nutritionist reviews: $e');
      return [];
    }
  }

  // Get nutritionist rating stats (average rating and total reviews)
  static Future<Map<String, dynamic>> getNutritionistStats(
    int nutritionistId,
  ) async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/nutritionist/$nutritionistId/profile'),
        headers: noCacheHeaders,
      );

      if (response.statusCode == 200) {
        final Map<String, dynamic> data = json.decode(response.body);
        return {
          'average_rating': data['rating'] ?? 0.0,
          'total_reviews': data['total_reviews'] ?? 0,
        };
      } else {
        debugPrint(
          'Error fetching nutritionist stats: Status ${response.statusCode}',
        );
        return {'average_rating': 0.0, 'total_reviews': 0};
      }
    } catch (e) {
      debugPrint('Error fetching nutritionist stats: $e');
      return {'average_rating': 0.0, 'total_reviews': 0};
    }
  }

  // Get all patients assigned to a nutritionist
  static Future<List<Map<String, dynamic>>> getNutritionistPatients(
    int nutritionistId, {
    String? filter, // 'all', 'pending', 'approved'
  }) async {
    try {
      final uri = filter != null && filter != 'all'
          ? Uri.parse(
              '$baseUrl/api/nutritionist/$nutritionistId/patients?filter=$filter',
            )
          : Uri.parse('$baseUrl/api/nutritionist/$nutritionistId/patients');

      final response = await http.get(
        uri,
        headers: noCacheHeaders,
      );

      if (response.statusCode == 200) {
        final List<dynamic> data = json.decode(response.body);
        return data.cast<Map<String, dynamic>>();
      } else {
        final body = json.decode(response.body);
        throw body['error'] ?? 'Failed to fetch patients';
      }
    } catch (e) {
      throw Exception('Failed to load patients: $e');
    }
  }

  static Future<void> approvePatientRequest(
    int nutritionistId,
    int requestId,
  ) async {
    try {
      final response = await http.post(
        Uri.parse(
          '$baseUrl/api/nutritionist/$nutritionistId/approve-patient/$requestId',
        ),
        headers: noCacheHeaders,
      );

      if (response.statusCode != 200) {
        final body = json.decode(response.body);
        throw body['error'] ?? 'Failed to approve patient request';
      }
    } catch (e) {
      throw Exception('Failed to approve patient: $e');
    }
  }

  static Future<void> rejectPatientRequest(
    int nutritionistId,
    int requestId,
    String reason,
  ) async {
    try {
      final response = await http.post(
        Uri.parse(
          '$baseUrl/api/nutritionist/$nutritionistId/reject-patient/$requestId',
        ),
        headers: noCacheHeaders,
        body: json.encode({'rejectionReason': reason}),
      );

      if (response.statusCode != 200) {
        final body = json.decode(response.body);
        throw body['error'] ?? 'Failed to reject patient request';
      }
    } catch (e) {
      throw Exception('Failed to reject patient: $e');
    }
  }

  static Future<Map<String, dynamic>> getPatientRejectionInfo(
    int patientId,
  ) async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/patients/$patientId/nutritionist-rejection'),
        headers: noCacheHeaders,
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        return Map<String, dynamic>.from(data);
      } else {
        final body = json.decode(response.body);
        throw body['error'] ?? 'Failed to fetch rejection info';
      }
    } catch (e) {
      throw Exception('Failed to load rejection info: $e');
    }
  }

  // Get a single nutritionist's own profile
  static Future<Map<String, dynamic>?> getNutritionistProfile(
    int nutritionistId,
  ) async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/nutritionist/$nutritionistId/profile'),
        headers: noCacheHeaders,
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        return Map<String, dynamic>.from(data);
      } else {
        final body = json.decode(response.body);
        throw body['error'] ?? 'Failed to fetch nutritionist profile';
      }
    } catch (e) {
      throw Exception('Failed to load nutritionist profile: $e');
    }
  }

  static Future<Map<String, dynamic>?> getSelectedNutritionist(
    int patientId,
  ) async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/patients/$patientId/selected-nutritionist'),
        headers: noCacheHeaders,
      );

      if (response.statusCode == 200) {
        final body = json.decode(response.body);
        final data = body['selectedNutritionist'];
        if (data == null) return null;
        
        // Include requestStatus and requestId in the returned data
        final result = Map<String, dynamic>.from(data);
        result['requestStatus'] = body['requestStatus'];
        result['requestId'] = body['requestId'];
        return result;
      } else {
        final body = json.decode(response.body);
        throw body['error'] ?? 'Failed to fetch selected nutritionist';
      }
    } catch (e) {
      throw Exception('Failed to load selected nutritionist: $e');
    }
  }

  static Future<Map<String, dynamic>?> selectNutritionist({
    required int patientId,
    required int nutritionistId,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/api/patients/$patientId/select-nutritionist'),
        headers: noCacheHeaders,
        body: json.encode({'nutritionistId': nutritionistId}),
      );

      final body = json.decode(response.body);
      if (response.statusCode == 200) {
        final data = body['selectedNutritionist'];
        return data != null ? Map<String, dynamic>.from(data) : null;
      } else {
        throw body['error'] ?? 'Failed to select nutritionist';
      }
    } catch (e) {
      throw Exception('Failed to select nutritionist: $e');
    }
  }

  static Future<void> cancelNutritionistSelection(int patientId) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/api/patients/$patientId/cancel-nutritionist'),
        headers: noCacheHeaders,
      );

      if (response.statusCode != 200 && response.statusCode != 201) {
        final body = json.decode(response.body);
        throw body['error'] ?? 'Failed to cancel nutritionist selection';
      }
    } catch (e) {
      throw Exception('Failed to cancel nutritionist selection: $e');
    }
  }

  static Future<List<Map<String, dynamic>>> getPatientNutritionistNotes(
    int patientId,
    int nutritionistId,
  ) async {
    try {
      final response = await http.get(
        Uri.parse(
          '$baseUrl/api/patients/$patientId/nutritionists/$nutritionistId/notes',
        ),
        headers: noCacheHeaders,
      );

      if (response.statusCode == 200) {
        final List<dynamic> data = json.decode(response.body);
        return data.cast<Map<String, dynamic>>();
      } else {
        final body = json.decode(response.body);
        throw body['error'] ?? 'Failed to fetch notes';
      }
    } catch (e) {
      throw Exception('Failed to load notes: $e');
    }
  }

  /// Fetch all notes for a patient (not scoped to a particular nutritionist).
  static Future<List<Map<String, dynamic>>> getPatientNotes(
    int patientId,
  ) async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/patients/$patientId/notes'),
        headers: noCacheHeaders,
      );

      if (response.statusCode == 200) {
        final List<dynamic> data = json.decode(response.body);
        return data.cast<Map<String, dynamic>>();
      } else {
        final body = json.decode(response.body);
        throw body['error'] ?? 'Failed to fetch patient notes';
      }
    } catch (e) {
      throw Exception('Failed to load patient notes: $e');
    }
  }

  static Future<Map<String, dynamic>> createPatientNutritionistNote(
    int patientId,
    int nutritionistId,
    String noteText,
  ) async {
    try {
      final response = await http.post(
        Uri.parse(
          '$baseUrl/api/patients/$patientId/nutritionists/$nutritionistId/notes',
        ),
        headers: noCacheHeaders,
        body: json.encode({'note_text': noteText}),
      );

      final body = json.decode(response.body);

      if (response.statusCode == 200 || response.statusCode == 201) {
        return Map<String, dynamic>.from(body);
      } else {
        throw body['error'] ?? 'Failed to create note';
      }
    } catch (e) {
      throw Exception('Failed to create note: $e');
    }
  }

  static Future<Map<String, dynamic>?> getPatientNutritionistFeedback(
    int patientId,
    int nutritionistId,
  ) async {
    try {
      final response = await http.get(
        Uri.parse(
          '$baseUrl/api/patients/$patientId/nutritionists/$nutritionistId/feedback',
        ),
        headers: noCacheHeaders,
      );

      if (response.statusCode == 200) {
        final body = json.decode(response.body);
        return body['feedback'] != null
            ? Map<String, dynamic>.from(body['feedback'])
            : null;
      } else {
        final body = json.decode(response.body);
        throw body['error'] ?? 'Failed to fetch feedback';
      }
    } catch (e) {
      throw Exception('Failed to load feedback: $e');
    }
  }

  static Future<Map<String, dynamic>> submitPatientFeedback({
    required int patientId,
    required int nutritionistId,
    required double rating,
    required String message,
  }) async {
    try {
      final response = await http.post(
        Uri.parse(
          '$baseUrl/api/patients/$patientId/nutritionists/$nutritionistId/feedback',
        ),
        headers: noCacheHeaders,
        body: json.encode({'rating': rating, 'message': message}),
      );

      if (response.statusCode == 200) {
        final body = json.decode(response.body);
        return Map<String, dynamic>.from(body['feedback']);
      } else {
        final body = json.decode(response.body);
        throw body['error'] ?? 'Failed to submit feedback';
      }
    } catch (e) {
      throw Exception('Failed to submit feedback: $e');
    }
  }

  static Future<String> uploadRecipeImage({
    required int patientId,
    required File imageFile,
  }) async {
    try {
      final uri = Uri.parse('$baseUrl/api/patients/$patientId/recipes/image');
      var request = http.MultipartRequest('POST', uri);

      // Determine MIME type from file extension
      String? contentType;
      final extension = imageFile.path.toLowerCase().split('.').last;
      switch (extension) {
        case 'jpg':
        case 'jpeg':
          contentType = 'image/jpeg';
          break;
        case 'png':
          contentType = 'image/png';
          break;
        case 'gif':
          contentType = 'image/gif';
          break;
        case 'webp':
          contentType = 'image/webp';
          break;
        default:
          contentType = 'image/jpeg'; // Default fallback
      }

      request.files.add(
        await http.MultipartFile.fromPath(
          'image',
          imageFile.path,
          contentType: MediaType.parse(contentType),
        ),
      );

      final response = await request.send().timeout(
        const Duration(seconds: 30),
        onTimeout: () {
          throw Exception('Upload timeout');
        },
      );

      final responseBody = await response.stream.bytesToString();

      if (response.statusCode == 200) {
        final decoded = json.decode(responseBody);
        // Return just the filename to store in DB (like patient images)
        // The full URL is constructed on the frontend when needed
        return decoded['filename'] as String;
      } else {
        final decoded = json.decode(responseBody);
        throw decoded['error'] ?? 'Failed to upload recipe image';
      }
    } catch (e) {
      throw Exception('Failed to upload recipe image: $e');
    }
  }

  /// Upload an image for a nutritional resource
  static Future<String> uploadNutritionalResourceImage({
    required int nutritionistId,
    required File imageFile,
  }) async {
    try {
      final uri = Uri.parse(
        '$baseUrl/api/nutritionist/$nutritionistId/nutritional-resources/image',
      );
      var request = http.MultipartRequest('POST', uri);

      // Determine MIME type from file extension
      String? contentType;
      final extension = imageFile.path.toLowerCase().split('.').last;
      switch (extension) {
        case 'jpg':
        case 'jpeg':
          contentType = 'image/jpeg';
          break;
        case 'png':
          contentType = 'image/png';
          break;
        case 'gif':
          contentType = 'image/gif';
          break;
        case 'webp':
          contentType = 'image/webp';
          break;
        default:
          contentType = 'image/jpeg'; // Default fallback
      }

      request.files.add(
        await http.MultipartFile.fromPath(
          'image',
          imageFile.path,
          contentType: MediaType.parse(contentType),
        ),
      );

      final response = await request.send().timeout(
        const Duration(seconds: 30),
        onTimeout: () {
          throw Exception('Upload timeout');
        },
      );

      final responseBody = await response.stream.bytesToString();

      if (response.statusCode == 200) {
        final decoded = json.decode(responseBody);
        if (decoded is Map && decoded.containsKey('imageUrl')) {
          return decoded['imageUrl'] as String;
        } else if (decoded is Map && decoded.containsKey('url')) {
          return decoded['url'] as String;
        } else if (decoded is String) {
          return decoded;
        }
        throw Exception('Invalid response format');
      } else {
        final decoded = json.decode(responseBody);
        throw decoded['error'] ?? 'Failed to upload image';
      }
    } catch (e) {
      throw Exception('Failed to upload nutritional resource image: $e');
    }
  }

  static Future<Map<String, dynamic>> createPatientRecipe({
    required int patientId,
    required String title,
    String? photoUrl,
    String? mealType,
    int? prepTimeMinutes,
    int? servings,
    String? instructions,
    int? calories,
    int? protein,
    int? carbs,
    int? fat,
    required List<Map<String, dynamic>> ingredients,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/api/patients/$patientId/recipes'),
        headers: noCacheHeaders,
        body: json.encode({
          'title': title,
          'photoUrl': photoUrl,
          'mealType': mealType,
          'prepTimeMinutes': prepTimeMinutes,
          'servings': servings,
          'instructions': instructions,
          'calories': calories,
          'protein': protein,
          'carbs': carbs,
          'fat': fat,
          'ingredients': ingredients,
        }),
      );

      final body = json.decode(response.body);

      if (response.statusCode == 200) {
        return Map<String, dynamic>.from(body['recipe'] ?? body);
      } else {
        throw body['error'] ?? 'Failed to create recipe';
      }
    } catch (e) {
      throw Exception('Failed to create recipe: $e');
    }
  }

  static Future<List<Map<String, dynamic>>> getPatientRecipes(
    int patientId,
  ) async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/patients/$patientId/recipes'),
        headers: noCacheHeaders,
      );

      final body = json.decode(response.body);

      if (response.statusCode == 200) {
        final List<dynamic> data = body is List ? body : [];
        return data.cast<Map<String, dynamic>>();
      } else {
        throw body['error'] ?? 'Failed to fetch recipes';
      }
    } catch (e) {
      throw Exception('Failed to fetch recipes: $e');
    }
  }

  static Future<Map<String, dynamic>> getPatientRecipe(
    int patientId,
    int recipeId,
  ) async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/patients/$patientId/recipes/$recipeId'),
        headers: noCacheHeaders,
      );

      final body = json.decode(response.body);

      if (response.statusCode == 200) {
        return Map<String, dynamic>.from(body);
      } else {
        throw body['error'] ?? 'Failed to fetch recipe';
      }
    } catch (e) {
      throw Exception('Failed to fetch recipe: $e');
    }
  }

  static Future<void> deletePatientRecipe(int patientId, int recipeId) async {
    try {
      final response = await http.delete(
        Uri.parse('$baseUrl/api/patients/$patientId/recipes/$recipeId'),
        headers: noCacheHeaders,
      );

      if (response.statusCode != 200 && response.statusCode != 204) {
        final body = json.decode(response.body);
        throw body['error'] ?? 'Failed to delete recipe';
      }
    } catch (e) {
      throw Exception('Failed to delete recipe: $e');
    }
  }

  // Get patient's assigned meal plan template
  static Future<Map<String, dynamic>?> getPatientMealPlanTemplate(
    int patientId,
  ) async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/patients/$patientId/meal-plan-template'),
        headers: noCacheHeaders,
      );

      if (response.statusCode == 200) {
        final body = json.decode(response.body);
        return Map<String, dynamic>.from(body);
      } else if (response.statusCode == 404) {
        // No template assigned
        return null;
      } else {
        final body = json.decode(response.body);
        throw body['error'] ?? 'Failed to fetch meal plan template';
      }
    } catch (e) {
      throw Exception('Failed to fetch meal plan template: $e');
    }
  }

  // Delete nutritionist recipe (REMOVED)
  /* static Future<void> deleteNutritionistRecipe(
    int nutritionistId,
    int recipeId,
  ) async {
    try {
      final response = await http.delete(
        Uri.parse(
          '$baseUrl/api/nutritionist/$nutritionistId/recipes/$recipeId',
        ),
        headers: noCacheHeaders,
      );

      if (response.statusCode != 200 && response.statusCode != 204) {
        final body = json.decode(response.body);
        throw body['error'] ?? 'Failed to delete recipe';
      }
    } catch (e) {
      throw Exception('Failed to delete recipe: $e');
    }
  } */

  static Future<Map<String, dynamic>> updatePatientRecipe({
    required int patientId,
    required int recipeId,
    required String title,
    String? photoUrl,
    String? mealType,
    int? prepTimeMinutes,
    int? servings,
    String? instructions,
    int? calories,
    int? protein,
    int? carbs,
    int? fat,
    required List<Map<String, dynamic>> ingredients,
  }) async {
    try {
      final response = await http.put(
        Uri.parse('$baseUrl/api/patients/$patientId/recipes/$recipeId'),
        headers: noCacheHeaders,
        body: json.encode({
          'title': title,
          'photoUrl': photoUrl,
          'mealType': mealType,
          'prepTimeMinutes': prepTimeMinutes,
          'servings': servings,
          'instructions': instructions,
          'calories': calories,
          'protein': protein,
          'carbs': carbs,
          'fat': fat,
          'ingredients': ingredients,
        }),
      );

      final body = json.decode(response.body);

      if (response.statusCode == 200) {
        return Map<String, dynamic>.from(body['recipe'] ?? body);
      } else {
        throw body['error'] ?? 'Failed to update recipe';
      }
    } catch (e) {
      throw Exception('Failed to update recipe: $e');
    }
  }

  // Food Diary Methods
  static Future<List<Map<String, dynamic>>> getFoodDiaryEntries(
    int patientId,
    DateTime date,
  ) async {
    try {
      final dateStr = date.toIso8601String().split('T')[0]; // YYYY-MM-DD
      final url = '$baseUrl/api/patients/$patientId/food-diary?date=$dateStr';
      debugPrint('ApiService: Fetching food diary from $url');
      
      final response = await http.get(
        Uri.parse(url),
        headers: noCacheHeaders,
      );

      debugPrint('ApiService: Food diary response status=${response.statusCode}');
      final body = json.decode(response.body);

      if (response.statusCode == 200) {
        final List<dynamic> data = body is List
            ? body
            : (body['entries'] ?? []);
        debugPrint('ApiService: Food diary returned ${data.length} entries');
        return data.cast<Map<String, dynamic>>();
      } else {
        debugPrint('ApiService: Food diary error: ${body['error']}');
        throw body['error'] ?? 'Failed to fetch food diary entries';
      }
    } catch (e) {
      debugPrint('ApiService: Food diary exception: $e');
      throw Exception('Failed to fetch food diary entries: $e');
    }
  }

  static Future<Map<String, dynamic>> addFoodDiaryEntry({
    required int patientId,
    int? recipeId,
    required String mealType,
    required DateTime date,
    required String title,
    String? photoUrl,
    int? calories,
    int? protein,
    int? carbs,
    int? fat,
    double? servings,
    String? notes,
  }) async {
    try {
      final dateStr = date.toIso8601String().split('T')[0]; // YYYY-MM-DD
      final response = await http.post(
        Uri.parse('$baseUrl/api/patients/$patientId/food-diary'),
        headers: noCacheHeaders,
        body: json.encode({
          'recipe_id': recipeId,
          'meal_type': mealType,
          'date': dateStr,
          'title': title,
          'photo_url': photoUrl,
          'calories_kcal': calories,
          'protein_g': protein,
          'carbs_g': carbs,
          'fat_g': fat,
          'servings': servings,
          'notes': notes,
        }),
      );

      final body = json.decode(response.body);

      if (response.statusCode == 200 || response.statusCode == 201) {
        return Map<String, dynamic>.from(body['entry'] ?? body);
      } else {
        throw body['error'] ?? 'Failed to add food diary entry';
      }
    } catch (e) {
      throw Exception('Failed to add food diary entry: $e');
    }
  }

  static Future<void> deleteFoodDiaryEntry(int patientId, int entryId) async {
    try {
      final response = await http.delete(
        Uri.parse('$baseUrl/api/patients/$patientId/food-diary/$entryId'),
        headers: noCacheHeaders,
      );

      if (response.statusCode != 200 && response.statusCode != 204) {
        final body = json.decode(response.body);
        throw body['error'] ?? 'Failed to delete food diary entry';
      }
    } catch (e) {
      throw Exception('Failed to delete food diary entry: $e');
    }
  }

  static Future<void> updateFoodDiaryEntry({
    required int patientId,
    required int entryId,
    required double servings,
    required int calories,
    required int protein,
    required int carbs,
    required int fat,
    String? mealType,
    DateTime? date,
  }) async {
    try {
      final bodyMap = <String, dynamic>{
        'servings': servings,
        'calories_kcal': calories,
        'protein_g': protein,
        'carbs_g': carbs,
        'fat_g': fat,
      };

      // Add optional fields if provided
      if (mealType != null) {
        bodyMap['meal_type'] = mealType;
      }
      if (date != null) {
        bodyMap['date'] = date.toIso8601String().split(
          'T',
        )[0]; // YYYY-MM-DD format
      }

      final response = await http.put(
        Uri.parse('$baseUrl/api/patients/$patientId/food-diary/$entryId'),
        headers: noCacheHeaders,
        body: json.encode(bodyMap),
      );

      if (response.statusCode != 200) {
        final body = json.decode(response.body);
        throw body['error'] ?? 'Failed to update food diary entry';
      }
    } catch (e) {
      throw Exception('Failed to update food diary entry: $e');
    }
  }

  // Body Measurements Methods
  static Future<List<Map<String, dynamic>>> getBodyMeasurements(
    int patientId,
    DateTime startDate,
    DateTime endDate,
  ) async {
    try {
      final startStr = startDate.toIso8601String().split('T')[0];
      final endStr = endDate.toIso8601String().split('T')[0];
      final response = await http.get(
        Uri.parse(
          '$baseUrl/api/patients/$patientId/body-measurements?startDate=$startStr&endDate=$endStr',
        ),
        headers: noCacheHeaders,
      );

      final body = json.decode(response.body);

      if (response.statusCode == 200) {
        final List<dynamic> data = body is List
            ? body
            : (body['measurements'] ?? []);
        return data.cast<Map<String, dynamic>>();
      } else {
        throw body['error'] ?? 'Failed to fetch body measurements';
      }
    } catch (e) {
      throw Exception('Failed to fetch body measurements: $e');
    }
  }

  static Future<Map<String, dynamic>> addBodyMeasurement({
    required int patientId,
    required DateTime date,
    double? waist,
    double? hips,
    double? chest,
    double? upperArmsLeft,
    double? upperArmsRight,
    double? thighsLeft,
    double? thighsRight,
  }) async {
    try {
      final dateStr = date.toIso8601String().split('T')[0];
      final response = await http.post(
        Uri.parse('$baseUrl/api/patients/$patientId/body-measurements'),
        headers: noCacheHeaders,
        body: json.encode({
          'date': dateStr,
          'waist': waist,
          'hips': hips,
          'chest': chest,
          'upper_arms_left': upperArmsLeft,
          'upper_arms_right': upperArmsRight,
          'thighs_left': thighsLeft,
          'thighs_right': thighsRight,
        }),
      );

      final body = json.decode(response.body);

      if (response.statusCode == 200 || response.statusCode == 201) {
        return Map<String, dynamic>.from(body['measurement'] ?? body);
      } else {
        throw body['error'] ?? 'Failed to add body measurement';
      }
    } catch (e) {
      throw Exception('Failed to add body measurement: $e');
    }
  }

  static Future<Map<String, dynamic>> updateBodyMeasurement({
    required int patientId,
    required int measurementId,
    required DateTime date,
    double? waist,
    double? hips,
    double? chest,
    double? upperArmsLeft,
    double? upperArmsRight,
    double? thighsLeft,
    double? thighsRight,
  }) async {
    try {
      final dateStr = date.toIso8601String().split('T')[0];
      final response = await http.put(
        Uri.parse(
          '$baseUrl/api/patients/$patientId/body-measurements/$measurementId',
        ),
        headers: noCacheHeaders,
        body: json.encode({
          'date': dateStr,
          'waist': waist,
          'hips': hips,
          'chest': chest,
          'upper_arms_left': upperArmsLeft,
          'upper_arms_right': upperArmsRight,
          'thighs_left': thighsLeft,
          'thighs_right': thighsRight,
        }),
      );

      final body = json.decode(response.body);

      if (response.statusCode == 200) {
        return Map<String, dynamic>.from(body['measurement'] ?? body);
      } else {
        throw body['error'] ?? 'Failed to update body measurement';
      }
    } catch (e) {
      throw Exception('Failed to update body measurement: $e');
    }
  }

  static Future<void> deleteBodyMeasurement(
    int patientId,
    int measurementId,
  ) async {
    try {
      final response = await http.delete(
        Uri.parse(
          '$baseUrl/api/patients/$patientId/body-measurements/$measurementId',
        ),
        headers: noCacheHeaders,
      );

      if (response.statusCode != 200 && response.statusCode != 204) {
        final body = json.decode(response.body);
        throw body['error'] ?? 'Failed to delete body measurement';
      }
    } catch (e) {
      throw Exception('Failed to delete body measurement: $e');
    }
  }

  // Weight Log API Methods

  static Future<List<Map<String, dynamic>>> getWeightEntries(
    int patientId,
    DateTime startDate,
    DateTime endDate,
  ) async {
    try {
      final startStr = startDate.toIso8601String().split('T')[0];
      final endStr = endDate.toIso8601String().split('T')[0];

      final response = await http.get(
        Uri.parse(
          '$baseUrl/api/patients/$patientId/weight-log?startDate=$startStr&endDate=$endStr',
        ),
        headers: noCacheHeaders,
      );

      final body = json.decode(response.body);

      if (response.statusCode == 200) {
        return List<Map<String, dynamic>>.from(body);
      } else {
        throw body['error'] ?? 'Failed to fetch weight entries';
      }
    } catch (e) {
      throw Exception('Failed to get weight entries: $e');
    }
  }

  static Future<Map<String, dynamic>> addWeightEntry({
    required int patientId,
    required DateTime date,
    required double weight,
  }) async {
    try {
      final dateStr = date.toIso8601String().split('T')[0];
      final response = await http.post(
        Uri.parse('$baseUrl/api/patients/$patientId/weight-log'),
        headers: noCacheHeaders,
        body: json.encode({'date': dateStr, 'weight': weight}),
      );

      final body = json.decode(response.body);

      if (response.statusCode == 201) {
        return Map<String, dynamic>.from(body['entry'] ?? body);
      } else {
        throw body['error'] ?? 'Failed to add weight entry';
      }
    } catch (e) {
      throw Exception('Failed to add weight entry: $e');
    }
  }

  static Future<Map<String, dynamic>> updateWeightEntry({
    required int patientId,
    required int weightId,
    required DateTime date,
    required double weight,
  }) async {
    try {
      final dateStr = date.toIso8601String().split('T')[0];
      final response = await http.put(
        Uri.parse('$baseUrl/api/patients/$patientId/weight-log/$weightId'),
        headers: noCacheHeaders,
        body: json.encode({'date': dateStr, 'weight': weight}),
      );

      final body = json.decode(response.body);

      if (response.statusCode == 200) {
        return Map<String, dynamic>.from(body['entry'] ?? body);
      } else {
        throw body['error'] ?? 'Failed to update weight entry';
      }
    } catch (e) {
      throw Exception('Failed to update weight entry: $e');
    }
  }

  static Future<void> deleteWeightEntry(int patientId, int weightId) async {
    try {
      final response = await http.delete(
        Uri.parse('$baseUrl/api/patients/$patientId/weight-log/$weightId'),
        headers: noCacheHeaders,
      );

      if (response.statusCode != 200 && response.statusCode != 204) {
        final body = json.decode(response.body);
        throw body['error'] ?? 'Failed to delete weight entry';
      }
    } catch (e) {
      throw Exception('Failed to delete weight entry: $e');
    }
  }

// ============================================================================
  // CORRECTED GLUCOSE METHODS FOR api_service.dart
  // Copy these and REPLACE your existing glucose methods (around line 1290-1400)
  // ============================================================================

  // =====================
  // Enhanced Glucose Log API Methods
  // =====================

  /// Add a glucose entry with optional notes
  static Future<Map<String, dynamic>> addGlucoseEntry({
    required int patientId,
    required DateTime dateTime,
    required double glucose,
    required String glucoseType,
    String? notes,
  }) async {
    try {
      final response = await http.post(
        Uri.parse(
          '$baseUrl/api/patient/$patientId/glucose'),
        headers: noCacheHeaders,
        body: json.encode({
          'date_time': dateTime.toIso8601String(),
          'glucose': glucose,
          'glucose_type': glucoseType,
          'notes': notes,
        }),
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        final body = json.decode(response.body);
        return Map<String, dynamic>.from(body);
      } else {
        final body = json.decode(response.body);
        throw body['error'] ?? 'Failed to add glucose entry';
      }
    } catch (e) {
      throw Exception('Failed to add glucose entry: $e');
    }
  }

  /// Get glucose entries for a date range
  static Future<List<Map<String, dynamic>>> getGlucoseEntries(
    int patientId,
    DateTime startDate,
    DateTime endDate,
  ) async {
    try {
      final startStr = startDate.toIso8601String().split('T')[0];
      final endStr = endDate.toIso8601String().split('T')[0];

      final response = await http.get(
        Uri.parse(
          '$baseUrl/api/patient/$patientId/glucose?start_date=$startStr&end_date=$endStr',
        ),
        headers: noCacheHeaders,
      );

      if (response.statusCode == 200) {
        final body = json.decode(response.body);
        if (body is List) {
          return List<Map<String, dynamic>>.from(body);
        } else if (body is Map && body.containsKey('entries')) {
          return List<Map<String, dynamic>>.from(body['entries']);
        }
        return [];
      } else {
        final body = json.decode(response.body);
        throw body['error'] ?? 'Failed to fetch glucose entries';
      }
    } catch (e) {
      throw Exception('Failed to fetch glucose entries: $e');
    }
  }

  /// Update a glucose entry with optional notes
  static Future<Map<String, dynamic>> updateGlucoseEntry({
    required int patientId,
    required int glucoseId,
    required DateTime dateTime,
    required double glucose,
    required String glucoseType,
    String? notes,
  }) async {
    try {
      final response = await http.put(
        Uri.parse(
          '$baseUrl/api/patient/$patientId/glucose/$glucoseId'),
        headers: noCacheHeaders,
        body: json.encode({
          'date_time': dateTime.toIso8601String(),
          'glucose': glucose,
          'glucose_type': glucoseType,
          'notes': notes,
        }),
      );

      if (response.statusCode == 200) {
        final body = json.decode(response.body);
        return Map<String, dynamic>.from(body);
      } else {
        final body = json.decode(response.body);
        throw body['error'] ?? 'Failed to update glucose entry';
      }
    } catch (e) {
      throw Exception('Failed to update glucose entry: $e');
    }
  }

  /// Delete a glucose entry
  static Future<void> deleteGlucoseEntry({
    required int patientId,
    required int glucoseId,
  }) async {
    try {
      final response = await http.delete(
        Uri.parse(
          '$baseUrl/api/patient/$patientId/glucose/$glucoseId'),
        headers: noCacheHeaders,
      );

      if (response.statusCode != 200 && response.statusCode != 204) {
        final body = json.decode(response.body);
        throw body['error'] ?? 'Failed to delete glucose entry';
      }
    } catch (e) {
      throw Exception('Failed to delete glucose entry: $e');
    }
  }

  // =====================
  // HbA1c API Methods
  // =====================

  /// Add an HbA1c entry
  static Future<Map<String, dynamic>> addHbA1cEntry({
    required int patientId,
    required DateTime dateTime,
    double? hba1cNgsp,
    double? hba1cIfcc,
    String? notes,
  }) async {
    try {
      if (hba1cNgsp == null && hba1cIfcc == null) {
        throw Exception('At least one HbA1c value must be provided');
      }

      final response = await http.post(
        Uri.parse(
          '$baseUrl/api/patient/$patientId/hba1c',
        ), // Note: singular 'patient' for HbA1c
        headers: noCacheHeaders,
        body: json.encode({
          'date_time': dateTime.toIso8601String(),
          'hba1c_ngsp': hba1cNgsp,
          'hba1c_ifcc': hba1cIfcc,
          'notes': notes,
        }),
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        final body = json.decode(response.body);
        return Map<String, dynamic>.from(body);
      } else {
        final body = json.decode(response.body);
        throw body['error'] ?? 'Failed to add HbA1c entry';
      }
    } catch (e) {
      throw Exception('Failed to add HbA1c entry: $e');
    }
  }

  /// Get HbA1c entries for a date range
  static Future<List<Map<String, dynamic>>> getHbA1cEntries(
    int patientId,
    DateTime startDate,
    DateTime endDate,
  ) async {
    try {
      final response = await http.get(
        Uri.parse(
          '$baseUrl/api/patient/$patientId/hba1c?start_date=${startDate.toIso8601String()}&end_date=${endDate.toIso8601String()}',
        ),
        headers: noCacheHeaders,
      );

      if (response.statusCode == 200) {
        final body = json.decode(response.body);
        if (body is List) {
          return List<Map<String, dynamic>>.from(body);
        } else if (body is Map && body.containsKey('entries')) {
          return List<Map<String, dynamic>>.from(body['entries']);
        }
        return [];
      } else {
        final body = json.decode(response.body);
        throw body['error'] ?? 'Failed to fetch HbA1c entries';
      }
    } catch (e) {
      throw Exception('Failed to fetch HbA1c entries: $e');
    }
  }

  /// Update an HbA1c entry
  static Future<Map<String, dynamic>> updateHbA1cEntry({
    required int patientId,
    required int hba1cId,
    required DateTime dateTime,
    double? hba1cNgsp,
    double? hba1cIfcc,
    String? notes,
  }) async {
    try {
      final response = await http.put(
        Uri.parse('$baseUrl/api/patient/$patientId/hba1c/$hba1cId'),
        headers: noCacheHeaders,
        body: json.encode({
          'date_time': dateTime.toIso8601String(),
          'hba1c_ngsp': hba1cNgsp,
          'hba1c_ifcc': hba1cIfcc,
          'notes': notes,
        }),
      );

      if (response.statusCode == 200) {
        final body = json.decode(response.body);
        return Map<String, dynamic>.from(body);
      } else {
        final body = json.decode(response.body);
        throw body['error'] ?? 'Failed to update HbA1c entry';
      }
    } catch (e) {
      throw Exception('Failed to update HbA1c entry: $e');
    }
  }

  /// Delete an HbA1c entry
  static Future<void> deleteHbA1cEntry({
    required int patientId,
    required int hba1cId,
  }) async {
    try {
      final response = await http.delete(
        Uri.parse('$baseUrl/api/patient/$patientId/hba1c/$hba1cId'),
        headers: noCacheHeaders,
      );

      if (response.statusCode != 200 && response.statusCode != 204) {
        final body = json.decode(response.body);
        throw body['error'] ?? 'Failed to delete HbA1c entry';
      }
    } catch (e) {
      throw Exception('Failed to delete HbA1c entry: $e');
    }
  }

  /// Get latest HbA1c reading for a patient
  static Future<Map<String, dynamic>?> getLatestHbA1c(int patientId) async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/patient/$patientId/hba1c/latest'),
        headers: noCacheHeaders,
      );

      if (response.statusCode == 200) {
        final body = json.decode(response.body);
        return Map<String, dynamic>.from(body);
      } else if (response.statusCode == 404) {
        return null;
      } else {
        final body = json.decode(response.body);
        throw body['error'] ?? 'Failed to fetch latest HbA1c';
      }
    } catch (e) {
      throw Exception('Failed to fetch latest HbA1c: $e');
    }
  }

  // Exercise Log API Methods

  static Future<List<Map<String, dynamic>>> getExerciseEntries(
    int patientId,
    DateTime startDate,
    DateTime endDate,
  ) async {
    try {
      final startStr = startDate.toIso8601String().split('T')[0];
      final endStr = endDate.toIso8601String().split('T')[0];

      final response = await http.get(
        Uri.parse(
          '$baseUrl/api/patients/$patientId/exercises?startDate=$startStr&endDate=$endStr',
        ),
        headers: noCacheHeaders,
      );

      final body = json.decode(response.body);

      if (response.statusCode == 200) {
        return List<Map<String, dynamic>>.from(body);
      } else {
        throw body['error'] ?? 'Failed to fetch exercise entries';
      }
    } catch (e) {
      throw Exception('Failed to get exercise entries: $e');
    }
  }

  static Future<Map<String, dynamic>> addExerciseEntry({
    required int patientId,
    required DateTime date,
    required String name,
    required String type,
    required int durationMinutes,
    required double caloriesBurned,
  }) async {
    try {
      final dateStr = date.toIso8601String().split('T')[0];
      final response = await http.post(
        Uri.parse('$baseUrl/api/patients/$patientId/exercises'),
        headers: noCacheHeaders,
        body: json.encode({
          'name': name,
          'type': type,
          'date': dateStr,
          'durationMinutes': durationMinutes,
          'caloriesBurned': caloriesBurned,
        }),
      );

      final body = json.decode(response.body);

      if (response.statusCode == 201) {
        return Map<String, dynamic>.from(body['entry'] ?? body);
      } else {
        throw body['error'] ?? 'Failed to add exercise entry';
      }
    } catch (e) {
      throw Exception('Failed to add exercise entry: $e');
    }
  }

  static Future<Map<String, dynamic>> updateExerciseEntry({
    required int patientId,
    required int exerciseId,
    required DateTime date,
    required String name,
    required String type,
    required int durationMinutes,
    required double caloriesBurned,
  }) async {
    try {
      final dateStr = date.toIso8601String().split('T')[0];
      final response = await http.put(
        Uri.parse('$baseUrl/api/patients/$patientId/exercises/$exerciseId'),
        headers: noCacheHeaders,
        body: json.encode({
          'name': name,
          'type': type,
          'date': dateStr,
          'durationMinutes': durationMinutes,
          'caloriesBurned': caloriesBurned,
        }),
      );

      final body = json.decode(response.body);

      if (response.statusCode == 200) {
        return Map<String, dynamic>.from(body['entry'] ?? body);
      } else {
        throw body['error'] ?? 'Failed to update exercise entry';
      }
    } catch (e) {
      throw Exception('Failed to update exercise entry: $e');
    }
  }

  static Future<void> deleteExerciseEntry(int patientId, int exerciseId) async {
    try {
      final response = await http.delete(
        Uri.parse('$baseUrl/api/patients/$patientId/exercises/$exerciseId'),
        headers: noCacheHeaders,
      );

      if (response.statusCode != 200 && response.statusCode != 204) {
        final body = json.decode(response.body);
        throw body['error'] ?? 'Failed to delete exercise entry';
      }
    } catch (e) {
      throw Exception('Failed to delete exercise entry: $e');
    }
  }

  // Upload nutritionist profile image
  static Future<String> uploadNutritionistProfileImage({
    required int nutritionistId,
    required File imageFile,
  }) async {
    try {
      final uri = Uri.parse(
        '$baseUrl/api/nutritionist/$nutritionistId/profile/image',
      );
      var request = http.MultipartRequest('POST', uri);

      // Determine MIME type from file extension
      String? contentType;
      final extension = imageFile.path.toLowerCase().split('.').last;
      switch (extension) {
        case 'jpg':
        case 'jpeg':
          contentType = 'image/jpeg';
          break;
        case 'png':
          contentType = 'image/png';
          break;
        case 'gif':
          contentType = 'image/gif';
          break;
        case 'webp':
          contentType = 'image/webp';
          break;
        default:
          contentType = 'image/jpeg'; // Default fallback
      }

      request.files.add(
        await http.MultipartFile.fromPath(
          'image',
          imageFile.path,
          contentType: MediaType.parse(contentType),
        ),
      );

      final response = await request.send().timeout(
        const Duration(seconds: 30),
        onTimeout: () {
          throw Exception('Upload timeout');
        },
      );

      final responseBody = await response.stream.bytesToString();

      if (response.statusCode == 200) {
        final decoded = json.decode(responseBody);
        return decoded['profile_image'] as String;
      } else {
        final decoded = json.decode(responseBody);
        throw decoded['error'] ?? 'Failed to upload profile image';
      }
    } catch (e) {
      throw Exception('Failed to upload profile image: $e');
    }
  }

  // NOTE: Nutritionist recipe methods have been removed.
  // Nutritionists now create meal plan templates instead of recipes.

  // Upload recipe image for nutritionist (REMOVED)
  /* static Future<String> uploadNutritionistRecipeImage({
    required int nutritionistId,
    required File imageFile,
  }) async {
    try {
      final uri = Uri.parse(
        '$baseUrl/api/nutritionist/$nutritionistId/recipes/image',
      );
      var request = http.MultipartRequest('POST', uri);

      // Determine MIME type from file extension
      String? contentType;
      final extension = imageFile.path.toLowerCase().split('.').last;
      switch (extension) {
        case 'jpg':
        case 'jpeg':
          contentType = 'image/jpeg';
          break;
        case 'png':
          contentType = 'image/png';
          break;
        case 'gif':
          contentType = 'image/gif';
          break;
        case 'webp':
          contentType = 'image/webp';
          break;
        default:
          contentType = 'image/jpeg'; // Default fallback
      }

      request.files.add(
        await http.MultipartFile.fromPath(
          'image',
          imageFile.path,
          contentType: MediaType.parse(contentType),
        ),
      );

      final response = await request.send().timeout(
        const Duration(seconds: 30),
        onTimeout: () {
          throw Exception('Upload timeout');
        },
      );

      final responseBody = await response.stream.bytesToString();

      if (response.statusCode == 200) {
        final decoded = json.decode(responseBody);
        return decoded['filename'] as String;
      } else {
        final decoded = json.decode(responseBody);
        throw decoded['error'] ?? 'Failed to upload recipe image';
      }
    } catch (e) {
      throw Exception('Failed to upload recipe image: $e');
    }
  } */

  // Create recipe for nutritionist (REMOVED)
  /* static Future<Map<String, dynamic>> createNutritionistRecipe({
    required int nutritionistId,
    required String title,
    String? photoUrl,
    String? mealType,
    int? prepTimeMinutes,
    int? servings,
    String? instructions,
    int? calories,
    int? protein,
    int? carbs,
    int? fat,
    required List<Map<String, dynamic>> ingredients,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/api/nutritionist/$nutritionistId/recipes'),
        headers: noCacheHeaders,
        body: json.encode({
          'title': title,
          'photoUrl': photoUrl,
          'mealType': mealType,
          'prepTimeMinutes': prepTimeMinutes,
          'servings': servings,
          'instructions': instructions,
          'calories': calories,
          'protein': protein,
          'carbs': carbs,
          'fat': fat,
          'ingredients': ingredients,
        }),
      );

      final body = json.decode(response.body);

      if (response.statusCode == 200 || response.statusCode == 201) {
        return Map<String, dynamic>.from(body['recipe'] ?? body);
      } else {
        throw body['error'] ?? 'Failed to create recipe';
      }
    } catch (e) {
      throw Exception('Failed to create recipe: $e');
    }
  } */

  // Update recipe for nutritionist (REMOVED)
  /* static Future<Map<String, dynamic>> updateNutritionistRecipe({
    required int nutritionistId,
    required int recipeId,
    required String title,
    String? photoUrl,
    String? mealType,
    int? prepTimeMinutes,
    int? servings,
    String? instructions,
    int? calories,
    int? protein,
    int? carbs,
    int? fat,
    required List<Map<String, dynamic>> ingredients,
  }) async {
    try {
      final response = await http.put(
        Uri.parse(
          '$baseUrl/api/nutritionist/$nutritionistId/recipes/$recipeId',
        ),
        headers: noCacheHeaders,
        body: json.encode({
          'title': title,
          'photoUrl': photoUrl,
          'mealType': mealType,
          'prepTimeMinutes': prepTimeMinutes,
          'servings': servings,
          'instructions': instructions,
          'calories': calories,
          'protein': protein,
          'carbs': carbs,
          'fat': fat,
          'ingredients': ingredients,
        }),
      );

      final body = json.decode(response.body);

      if (response.statusCode == 200) {
        return Map<String, dynamic>.from(body['recipe'] ?? body);
      } else {
        throw body['error'] ?? 'Failed to update recipe';
      }
    } catch (e) {
      throw Exception('Failed to update recipe: $e');
    }
  } */

  // Get all recipes for a nutritionist (REMOVED)
  /* static Future<List<Map<String, dynamic>>> getNutritionistRecipes(
    int nutritionistId,
  ) async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/nutritionist/$nutritionistId/recipes'),
        headers: noCacheHeaders,
      );

      if (response.statusCode == 200) {
        final List<dynamic> data = json.decode(response.body);
        return data.map((item) => Map<String, dynamic>.from(item)).toList();
      } else {
        final body = json.decode(response.body);
        throw body['error'] ?? 'Failed to fetch recipes';
      }
    } catch (e) {
      throw Exception('Failed to fetch nutritionist recipes: $e');
    }
  } */

  // Get a single nutritionist recipe by ID (REMOVED)
  /* static Future<Map<String, dynamic>> getNutritionistRecipe(
    int nutritionistId,
    int recipeId,
  ) async {
    try {
      final response = await http.get(
        Uri.parse(
          '$baseUrl/api/nutritionist/$nutritionistId/recipes/$recipeId',
        ),
        headers: noCacheHeaders,
      );

      final body = json.decode(response.body);

      if (response.statusCode == 200) {
        return Map<String, dynamic>.from(body);
      } else {
        throw body['error'] ?? 'Failed to fetch recipe';
      }
    } catch (e) {
      throw Exception('Failed to fetch nutritionist recipe: $e');
    }
  } */

  // Assign/Copy nutritionist recipe to a patient (REMOVED)
  /* static Future<Map<String, dynamic>> assignNutritionistRecipeToPatient({
    required int nutritionistId,
    required int recipeId,
    required int patientId,
  }) async {
    try {
      final response = await http.post(
        Uri.parse(
          '$baseUrl/api/nutritionist/$nutritionistId/recipes/$recipeId/assign-to-patient/$patientId',
        ),
        headers: noCacheHeaders,
      );

      final body = json.decode(response.body);

      if (response.statusCode == 200 || response.statusCode == 201) {
        return Map<String, dynamic>.from(body['recipe'] ?? body);
      } else {
        throw body['error'] ?? 'Failed to assign recipe to patient';
      }
    } catch (e) {
      throw Exception('Failed to assign recipe to patient: $e');
    }
  } */
  // End of removed nutritionist recipe methods

  // =====================
  // Messaging API Methods
  // =====================

  /// Get all message contacts for a patient (nutritionists they've messaged with)
  static Future<List<Map<String, dynamic>>> getPatientMessageContacts(
    int patientId,
  ) async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/patients/$patientId/messages/contacts'),
        headers: noCacheHeaders,
      );

      final body = json.decode(response.body);

      if (response.statusCode == 200) {
        final List<dynamic> data = body is List ? body : [];
        return data.cast<Map<String, dynamic>>();
      } else {
        throw body['error'] ?? 'Failed to fetch message contacts';
      }
    } catch (e) {
      throw Exception('Failed to fetch message contacts: $e');
    }
  }

  /// Get messages in a patient ↔ nutritionist conversation
  static Future<List<Map<String, dynamic>>> getPatientConversationMessages({
    required int patientId,
    required int nutritionistId,
  }) async {
    try {
      final response = await http.get(
        Uri.parse(
          '$baseUrl/api/patients/$patientId/nutritionists/$nutritionistId/messages',
        ),
        headers: noCacheHeaders,
      );

      final body = json.decode(response.body);

      if (response.statusCode == 200) {
        final List<dynamic> data = body is Map && body['messages'] is List
            ? body['messages']
            : [];
        return data.cast<Map<String, dynamic>>();
      } else {
        throw body['error'] ?? 'Failed to fetch conversation messages';
      }
    } catch (e) {
      throw Exception('Failed to fetch conversation messages: $e');
    }
  }

  /// Send message as a patient to a nutritionist
  static Future<Map<String, dynamic>> sendPatientMessage({
    required int patientId,
    required int nutritionistId,
    required String message,
    String? attachmentType,
    String? attachmentUrl,
    String? attachmentName,
    int? attachmentSize,
    String? attachmentMime,
    int? attachmentPages,
  }) async {
    try {
      final response = await http.post(
        Uri.parse(
          '$baseUrl/api/patients/$patientId/nutritionists/$nutritionistId/messages',
        ),
        headers: noCacheHeaders,
        body: json.encode({
          'message': message,
          if (attachmentType != null) 'attachment_type': attachmentType,
          if (attachmentUrl != null) 'attachment_url': attachmentUrl,
          if (attachmentName != null) 'attachment_name': attachmentName,
          if (attachmentSize != null) 'attachment_size': attachmentSize,
          if (attachmentMime != null) 'attachment_mime': attachmentMime,
          if (attachmentPages != null) 'attachment_pages': attachmentPages,
        }),
      );

      final body = json.decode(response.body);

      if (response.statusCode == 201 || response.statusCode == 200) {
        final msg = (body is Map && body['message'] != null)
            ? body['message']
            : body;
        return Map<String, dynamic>.from(msg);
      } else {
        throw body['error'] ?? 'Failed to send message';
      }
    } catch (e) {
      throw Exception('Failed to send message: $e');
    }
  }

  /// Get all message contacts for a nutritionist (patients they've messaged with)
  static Future<List<Map<String, dynamic>>> getNutritionistMessageContacts(
    int nutritionistId,
  ) async {
    try {
      final response = await http.get(
        Uri.parse(
          '$baseUrl/api/nutritionist/$nutritionistId/messages/contacts',
        ),
        headers: noCacheHeaders,
      );

      final body = json.decode(response.body);

      if (response.statusCode == 200) {
        final List<dynamic> data = body is List ? body : [];
        return data.cast<Map<String, dynamic>>();
      } else {
        throw body['error'] ?? 'Failed to fetch nutritionist message contacts';
      }
    } catch (e) {
      throw Exception('Failed to fetch nutritionist message contacts: $e');
    }
  }

  /// Get messages in a nutritionist ↔ patient conversation
  static Future<List<Map<String, dynamic>>>
  getNutritionistConversationMessages({
    required int nutritionistId,
    required int patientId,
  }) async {
    try {
      final response = await http.get(
        Uri.parse(
          '$baseUrl/api/nutritionist/$nutritionistId/patients/$patientId/messages',
        ),
        headers: noCacheHeaders,
      );

      final body = json.decode(response.body);

      if (response.statusCode == 200) {
        final List<dynamic> data = body is Map && body['messages'] is List
            ? body['messages']
            : [];
        return data.cast<Map<String, dynamic>>();
      } else {
        throw body['error'] ?? 'Failed to fetch nutritionist messages';
      }
    } catch (e) {
      throw Exception('Failed to fetch nutritionist messages: $e');
    }
  }

  /// Send message as a nutritionist to a patient
  static Future<Map<String, dynamic>> sendNutritionistMessage({
    required int nutritionistId,
    required int patientId,
    required String message,
    String? attachmentType,
    String? attachmentUrl,
    String? attachmentName,
    int? attachmentSize,
    String? attachmentMime,
    int? attachmentPages,
  }) async {
    try {
      final response = await http.post(
        Uri.parse(
          '$baseUrl/api/nutritionist/$nutritionistId/patients/$patientId/messages',
        ),
        headers: noCacheHeaders,
        body: json.encode({
          'message': message,
          if (attachmentType != null) 'attachment_type': attachmentType,
          if (attachmentUrl != null) 'attachment_url': attachmentUrl,
          if (attachmentName != null) 'attachment_name': attachmentName,
          if (attachmentSize != null) 'attachment_size': attachmentSize,
          if (attachmentMime != null) 'attachment_mime': attachmentMime,
          if (attachmentPages != null) 'attachment_pages': attachmentPages,
        }),
      );

      final body = json.decode(response.body);

      if (response.statusCode == 201 || response.statusCode == 200) {
        final msg = (body is Map && body['message'] != null)
            ? body['message']
            : body;
        return Map<String, dynamic>.from(msg);
      } else {
        throw body['error'] ?? 'Failed to send nutritionist message';
      }
    } catch (e) {
      throw Exception('Failed to send nutritionist message: $e');
    }
  }

  /// Upload chat attachment for a patient message
  static Future<Map<String, dynamic>> uploadPatientMessageAttachment({
    required int patientId,
    required File file,
  }) async {
    try {
      final uri = Uri.parse(
        '$baseUrl/api/patients/$patientId/messages/attachments',
      );
      final request = http.MultipartRequest('POST', uri);
      request.files.add(await http.MultipartFile.fromPath('file', file.path));
      final response = await request.send();
      final body = await response.stream.bytesToString();
      final decoded = json.decode(body);
      if (response.statusCode == 200) {
        return Map<String, dynamic>.from(decoded);
      } else {
        throw decoded['error'] ?? 'Failed to upload attachment';
      }
    } catch (e) {
      throw Exception('Failed to upload attachment: $e');
    }
  }

  /// Upload chat attachment for a nutritionist message
  static Future<Map<String, dynamic>> uploadNutritionistMessageAttachment({
    required int nutritionistId,
    required File file,
  }) async {
    try {
      final uri = Uri.parse(
        '$baseUrl/api/nutritionist/$nutritionistId/messages/attachments',
      );
      final request = http.MultipartRequest('POST', uri);
      request.files.add(await http.MultipartFile.fromPath('file', file.path));
      final response = await request.send();
      final body = await response.stream.bytesToString();
      final decoded = json.decode(body);
      if (response.statusCode == 200) {
        return Map<String, dynamic>.from(decoded);
      } else {
        throw decoded['error'] ?? 'Failed to upload attachment';
      }
    } catch (e) {
      throw Exception('Failed to upload attachment: $e');
    }
  }

  // =====================
  // Message Edit/Delete API Methods
  // =====================

  /// Edit a message (nutritionist)
  static Future<Map<String, dynamic>> editNutritionistMessage({
    required int nutritionistId,
    required int messageId,
    required String newMessage,
  }) async {
    try {
      final response = await http.put(
        Uri.parse(
          '$baseUrl/api/nutritionist/$nutritionistId/messages/$messageId',
        ),
        headers: noCacheHeaders,
        body: json.encode({'message': newMessage}),
      );

      final body = json.decode(response.body);

      if (response.statusCode == 200) {
        return Map<String, dynamic>.from(body);
      } else {
        throw body['error'] ?? 'Failed to edit message';
      }
    } catch (e) {
      throw Exception('Failed to edit message: $e');
    }
  }

  /// Delete a message (nutritionist)
  static Future<void> deleteNutritionistMessage({
    required int nutritionistId,
    required int messageId,
  }) async {
    try {
      final response = await http.delete(
        Uri.parse(
          '$baseUrl/api/nutritionist/$nutritionistId/messages/$messageId',
        ),
        headers: noCacheHeaders,
      );

      if (response.statusCode != 200) {
        final body = json.decode(response.body);
        throw body['error'] ?? 'Failed to delete message';
      }
    } catch (e) {
      throw Exception('Failed to delete message: $e');
    }
  }

  /// Edit a message (patient)
  static Future<Map<String, dynamic>> editPatientMessage({
    required int patientId,
    required int messageId,
    required String newMessage,
  }) async {
    try {
      final response = await http.put(
        Uri.parse('$baseUrl/api/patients/$patientId/messages/$messageId'),
        headers: noCacheHeaders,
        body: json.encode({'message': newMessage}),
      );

      final body = json.decode(response.body);

      if (response.statusCode == 200) {
        return Map<String, dynamic>.from(body);
      } else {
        throw body['error'] ?? 'Failed to edit message';
      }
    } catch (e) {
      throw Exception('Failed to edit message: $e');
    }
  }

  /// Delete a message (patient)
  static Future<void> deletePatientMessage({
    required int patientId,
    required int messageId,
  }) async {
    try {
      final response = await http.delete(
        Uri.parse('$baseUrl/api/patients/$patientId/messages/$messageId'),
        headers: noCacheHeaders,
      );

      if (response.statusCode != 200) {
        final body = json.decode(response.body);
        throw body['error'] ?? 'Failed to delete message';
      }
    } catch (e) {
      throw Exception('Failed to delete message: $e');
    }
  }

  // =====================
  // Notifications API Methods
  // =====================

  /// Get notifications for a user (patient or nutritionist)
  static Future<List<Map<String, dynamic>>> getNotifications({
    required int userId,
    required String role, // 'patient' or 'nutritionist'
    String?
    type, // Optional filter by type: 'messages', 'task', 'progress', etc.
    bool unreadOnly = false,
  }) async {
    try {
      String url = '$baseUrl/api/$role/$userId/notifications';
      if (type != null || unreadOnly) {
        final params = <String>[];
        if (type != null) params.add('type=$type');
        if (unreadOnly) params.add('unread_only=true');
        url += '?${params.join('&')}';
      }

      debugPrint('🔔 Fetching notifications from: $url');
      final response = await http.get(
        Uri.parse(url),
        headers: noCacheHeaders,
      );

      debugPrint('🔔 Response status: ${response.statusCode}');
      debugPrint('🔔 Response body length: ${response.body.length}');

      if (response.statusCode == 200) {
        final List<dynamic> data = json.decode(response.body);
        debugPrint('🔔 Parsed ${data.length} notifications from response');
        if (data.isNotEmpty) {
          debugPrint(
            '🔔 First notification keys: ${(data[0] as Map).keys.toList()}',
          );
          debugPrint('🔔 First notification: ${data[0]}');
        }
        return data.cast<Map<String, dynamic>>();
      } else {
        final body = json.decode(response.body);
        debugPrint('🔔 Error response: $body');
        throw body['error'] ?? 'Failed to fetch notifications';
      }
    } catch (e) {
      throw Exception('Failed to load notifications: $e');
    }
  }

  /// Mark a notification as read
  static Future<void> markNotificationAsRead({
    required int userId,
    required String role,
    required int notificationId,
  }) async {
    try {
      final response = await http.put(
        Uri.parse(
          '$baseUrl/api/$role/$userId/notifications/$notificationId/read',
        ),
        headers: noCacheHeaders,
      );

      if (response.statusCode != 200) {
        final body = json.decode(response.body);
        throw body['error'] ?? 'Failed to mark notification as read';
      }
    } catch (e) {
      throw Exception('Failed to mark notification as read: $e');
    }
  }

  /// Mark all notifications as read
  static Future<void> markAllNotificationsAsRead({
    required int userId,
    required String role,
  }) async {
    try {
      final response = await http.put(
        Uri.parse('$baseUrl/api/$role/$userId/notifications/read-all'),
        headers: noCacheHeaders,
      );

      if (response.statusCode != 200) {
        final body = json.decode(response.body);
        throw body['error'] ?? 'Failed to mark all notifications as read';
      }
    } catch (e) {
      throw Exception('Failed to mark all notifications as read: $e');
    }
  }

  /// Mark conversation notifications as read (for specific chat)
  static Future<void> markConversationNotificationsAsRead({
    required int userId,
    required String role,
    required int conversationPartnerId,
  }) async {
    try {
      final response = await http.put(
        Uri.parse(
          '$baseUrl/api/$role/$userId/notifications/conversation/$conversationPartnerId/read',
        ),
        headers: noCacheHeaders,
      );

      if (response.statusCode != 200) {
        final body = json.decode(response.body);
        debugPrint(
          'Failed to mark conversation notifications as read: ${body['error']}',
        );
        // Don't throw - this is a nice-to-have feature
      }
    } catch (e) {
      debugPrint('Failed to mark conversation notifications as read: $e');
      // Don't throw - continue even if this fails
    }
  }

  /// Get unread notification count
  static Future<int> getUnreadNotificationCount({
    required int userId,
    required String role,
  }) async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/$role/$userId/notifications/unread-count'),
        headers: noCacheHeaders,
      );

      if (response.statusCode == 200) {
        final body = json.decode(response.body);
        return body['unreadCount'] as int? ?? 0;
      } else {
        final body = json.decode(response.body);
        throw body['error'] ?? 'Failed to fetch unread count';
      }
    } catch (e) {
      throw Exception('Failed to get unread count: $e');
    }
  }

  // =====================
  // Barcode Food Lookup API Methods
  // =====================

  /// Get food by barcode (checks database first, then OpenFoodFacts)
  static Future<Map<String, dynamic>?> getFoodByBarcode(String barcode) async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/foods/barcode/$barcode'),
        headers: noCacheHeaders,
      );

      if (response.statusCode == 200) {
        final body = json.decode(response.body);
        // Backend returns food directly (not wrapped in 'food' key)
        return Map<String, dynamic>.from(body);
      } else if (response.statusCode == 404) {
        // Return null if not found (not an error)
        return null;
      } else {
        final body = json.decode(response.body);
        throw body['error'] ?? 'Failed to fetch food by barcode';
      }
    } catch (e) {
      throw Exception('Failed to get food by barcode: $e');
    }
  }

  /// Save manually entered food with barcode
  static Future<Map<String, dynamic>> saveManualFoodWithBarcode({
    required String barcode,
    required String name,
    required String servingSize,
    required int caloriesPerServing,
    required double carbsPerServing,
    required double proteinPerServing,
    required double fatPerServing,
    String? photoUrl,
    String? category,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/api/foods/barcode/$barcode/manual'),
        headers: noCacheHeaders,
        body: json.encode({
          'name': name,
          'serving_size': servingSize,
          'calories_per_serving': caloriesPerServing,
          'carbs_per_serving': carbsPerServing,
          'protein_per_serving': proteinPerServing,
          'fat_per_serving': fatPerServing,
          'photo_url': photoUrl,
          'category': category ?? 'General',
        }),
      );

      final body = json.decode(response.body);

      if (response.statusCode == 200 || response.statusCode == 201) {
        // Backend returns food directly (not wrapped in 'food' key)
        return Map<String, dynamic>.from(body);
      } else {
        throw body['error'] ?? 'Failed to save manual food';
      }
    } catch (e) {
      throw Exception('Failed to save manual food: $e');
    }
  }

  // ========== Nutritional Resources ==========

  /// Get all nutritional resources (optionally filtered by category)
  static Future<List<Map<String, dynamic>>> getNutritionalResources({
    String? category,
    bool? isActive,
  }) async {
    try {
      String url = '$baseUrl/api/nutritional-resources';
      final queryParams = <String>[];
      if (category != null) queryParams.add('category=$category');
      if (isActive != null) queryParams.add('isActive=${isActive ? 1 : 0}');
      if (queryParams.isNotEmpty) {
        url += '?${queryParams.join('&')}';
      }

      final response = await http.get(Uri.parse(url));

      if (response.statusCode == 200) {
        final body = json.decode(response.body);
        if (body is List) {
          return List<Map<String, dynamic>>.from(body);
        } else if (body is Map && body.containsKey('resources')) {
          return List<Map<String, dynamic>>.from(body['resources']);
        }
        return [];
      } else {
        final body = json.decode(response.body);
        throw body['error'] ?? 'Failed to fetch nutritional resources';
      }
    } catch (e) {
      throw Exception('Failed to fetch nutritional resources: $e');
    }
  }

  /// Create a new nutritional resource
  static Future<Map<String, dynamic>> createNutritionalResource({
    required int nutritionistId,
    required String title,
    required String
    type, // article, tip, infographic, guide, reference, exercise
    String? description,
    String? descriptionDelta,
    String? content,
    String? contentDelta,
    required String category, // Diet, Monitoring, Lifestyle, Medical, Cultural
    String? imageUrl,
    String? setsReps, // For exercises: e.g., "2-3 sets × 10-15 reps"
    String? videoUrl, // YouTube or other video link for exercises
    bool isActive = true,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/api/nutritional-resources'),
        headers: noCacheHeaders,
        body: json.encode({
          'nutritionistId': nutritionistId,
          'title': title,
          'type': type,
          'description': description,
          'descriptionDelta': descriptionDelta,
          'content': content,
          'contentDelta': contentDelta,
          'category': category,
          'imageUrl': imageUrl,
          'setsReps': setsReps,
          'videoUrl': videoUrl,
          'isActive': isActive ? 1 : 0,
        }),
      );

      if (response.statusCode == 201 || response.statusCode == 200) {
        final body = json.decode(response.body);
        if (body is Map && body.containsKey('resource')) {
          return Map<String, dynamic>.from(body['resource']);
        }
        return Map<String, dynamic>.from(body);
      } else {
        final body = json.decode(response.body);
        throw body['error'] ?? 'Failed to create nutritional resource';
      }
    } catch (e) {
      throw Exception('Failed to create nutritional resource: $e');
    }
  }

  /// Update an existing nutritional resource
  static Future<Map<String, dynamic>> updateNutritionalResource({
    required int resourceId,
    String? title,
    String? type,
    String? description,
    String? descriptionDelta,
    String? content,
    String? contentDelta,
    String? category,
    String? imageUrl,
    String? setsReps,
    String? videoUrl,
    bool? isActive,
  }) async {
    try {
      final Map<String, dynamic> updateData = {};
      if (title != null) updateData['title'] = title;
      if (type != null) updateData['type'] = type;
      if (description != null) updateData['description'] = description;
      if (descriptionDelta != null) {
        updateData['descriptionDelta'] = descriptionDelta;
      }
      if (content != null) updateData['content'] = content;
      if (contentDelta != null) updateData['contentDelta'] = contentDelta;
      if (category != null) updateData['category'] = category;
      if (imageUrl != null) updateData['imageUrl'] = imageUrl;
      if (setsReps != null) updateData['setsReps'] = setsReps;
      if (videoUrl != null) updateData['videoUrl'] = videoUrl;
      if (isActive != null) updateData['isActive'] = isActive ? 1 : 0;

      final response = await http.put(
        Uri.parse('$baseUrl/api/nutritional-resources/$resourceId'),
        headers: noCacheHeaders,
        body: json.encode(updateData),
      );

      if (response.statusCode == 200) {
        final body = json.decode(response.body);
        if (body is Map && body.containsKey('resource')) {
          return Map<String, dynamic>.from(body['resource']);
        }
        return Map<String, dynamic>.from(body);
      } else {
        final body = json.decode(response.body);
        throw body['error'] ?? 'Failed to update nutritional resource';
      }
    } catch (e) {
      throw Exception('Failed to update nutritional resource: $e');
    }
  }

  /// Delete a nutritional resource
  static Future<void> deleteNutritionalResource(int resourceId) async {
    try {
      final response = await http.delete(
        Uri.parse('$baseUrl/api/nutritional-resources/$resourceId'),
      );

      if (response.statusCode != 200 && response.statusCode != 204) {
        final body = json.decode(response.body);
        throw body['error'] ?? 'Failed to delete nutritional resource';
      }
    } catch (e) {
      throw Exception('Failed to delete nutritional resource: $e');
    }
  }
}

