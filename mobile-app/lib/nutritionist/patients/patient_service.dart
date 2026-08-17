import 'package:glucosewise_new/services/api_service.dart';
import 'patient_model.dart';
import 'package:flutter/foundation.dart';

class PatientService {
  static Future<List<PatientModel>> getPatients(int nutritionistId, {String? filter}) async {
    try {
      debugPrint('PatientService: Fetching patients for nutritionistId: $nutritionistId, filter: $filter');
      final response = await ApiService.getNutritionistPatients(nutritionistId, filter: filter);
      debugPrint('PatientService: Received ${response.length} patients from API');
      final patients = response.map((json) {
        try {
          return PatientModel.fromJson(json);
        } catch (e) {
          debugPrint('PatientService: Error parsing patient JSON: $e');
          debugPrint('PatientService: JSON data: $json');
          rethrow;
        }
      }).toList();
      debugPrint('PatientService: Successfully parsed ${patients.length} patients');
      return patients;
    } catch (e) {
      debugPrint('PatientService: Error loading patients: $e');
      throw Exception('Failed to load patients: $e');
    }
  }

  // Backwards-compatible alias for legacy code paths that still call getClients.
  static Future<List<PatientModel>> getClients(int nutritionistId, {String? filter}) {
    return getPatients(nutritionistId, filter: filter);
  }

  static Future<void> approvePatient(int nutritionistId, int requestId) async {
    await ApiService.approvePatientRequest(nutritionistId, requestId);
  }

  static Future<void> rejectPatient(int nutritionistId, int requestId, String reason) async {
    await ApiService.rejectPatientRequest(nutritionistId, requestId, reason);
  }
}

