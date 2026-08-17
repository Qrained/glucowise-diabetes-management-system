import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import '../config/api.dart';

class DoctorRecordService {
  static String get _baseUrl => ApiConfig.baseUrl;

  // Get all doctor records for a patient
  static Future<List<Map<String, dynamic>>> getDoctorRecords(
    int patientId,
  ) async {
    try {
      final uri = Uri.parse('$_baseUrl/api/patient/$patientId/doctor-records');
      final response = await http
          .get(uri, headers: {'Content-Type': 'application/json'})
          .timeout(
            const Duration(seconds: 15),
            onTimeout: () {
              throw Exception(
                'Connection timeout. Please check your network connection.',
              );
            },
          );

      if (response.statusCode == 200) {
        final List<dynamic> data = json.decode(response.body) as List<dynamic>;
        return data.map((item) => item as Map<String, dynamic>).toList();
      } else if (response.statusCode == 404) {
        // Patient not found - return empty list
        return [];
      } else {
        final error = json.decode(response.body);
        throw Exception(error['error'] ?? 'Failed to fetch doctor records');
      }
    } catch (e) {
      if (e.toString().contains('timeout') ||
          e.toString().contains('Connection')) {
        rethrow;
      }
      throw Exception('Error fetching doctor records: ${e.toString()}');
    }
  }

  // Create a new doctor record
  static Future<Map<String, dynamic>> createDoctorRecord({
    required int patientId,
    required String visitDate,
    // Glucose measurements
    String? bloodGlucoseMgDl,
    String? bloodGlucoseMmolL,
    // HbA1c measurements (NEW)
    String? hba1cNgsp,
    String? hba1cIfcc,
    // Lipid profile (NEW)
    String? totalCholesterol,
    String? hdlCholesterol,
    String? ldlCholesterol,
    String? triglycerides,
    // Kidney function tests (NEW)
    String? creatinine,
    String? egfr,
    String? urea,
    // Liver function tests (NEW)
    String? alt,
    String? ast,
    // Other measurements
    String? bloodPressure,
    String? weight,
    String? notes,
    // Urine tests
    String? urineKetone,
    String? urineProtein,
    String? urineGlucose,
    // Medications
    List<Map<String, dynamic>>? medications,
    // File attachment
    File? file,
  }) async {
    try {
      final uri = Uri.parse('$_baseUrl/api/patient/$patientId/doctor-records');

      var request = http.MultipartRequest('POST', uri);

      // Add form fields
      request.fields['visit_date'] = visitDate;
      request.fields['patient_id'] = patientId.toString();

      // Glucose measurements
      if (bloodGlucoseMgDl != null && bloodGlucoseMgDl.isNotEmpty) {
        request.fields['blood_glucose_mg_dl'] = bloodGlucoseMgDl;
      }
      if (bloodGlucoseMmolL != null && bloodGlucoseMmolL.isNotEmpty) {
        request.fields['blood_glucose_mmol_l'] = bloodGlucoseMmolL;
      }

      // HbA1c measurements (NEW)
      if (hba1cNgsp != null && hba1cNgsp.isNotEmpty) {
        request.fields['hba1c_ngsp'] = hba1cNgsp;
      }
      if (hba1cIfcc != null && hba1cIfcc.isNotEmpty) {
        request.fields['hba1c_ifcc'] = hba1cIfcc;
      }

      // Lipid profile (NEW)
      if (totalCholesterol != null && totalCholesterol.isNotEmpty) {
        request.fields['total_cholesterol'] = totalCholesterol;
      }
      if (hdlCholesterol != null && hdlCholesterol.isNotEmpty) {
        request.fields['hdl_cholesterol'] = hdlCholesterol;
      }
      if (ldlCholesterol != null && ldlCholesterol.isNotEmpty) {
        request.fields['ldl_cholesterol'] = ldlCholesterol;
      }
      if (triglycerides != null && triglycerides.isNotEmpty) {
        request.fields['triglycerides'] = triglycerides;
      }

      // Kidney function tests (NEW)
      if (creatinine != null && creatinine.isNotEmpty) {
        request.fields['creatinine'] = creatinine;
      }
      if (egfr != null && egfr.isNotEmpty) {
        request.fields['egfr'] = egfr;
      }
      if (urea != null && urea.isNotEmpty) {
        request.fields['urea'] = urea;
      }

      // Liver function tests (NEW)
      if (alt != null && alt.isNotEmpty) {
        request.fields['alt'] = alt;
      }
      if (ast != null && ast.isNotEmpty) {
        request.fields['ast'] = ast;
      }

      // Other measurements
      if (bloodPressure != null && bloodPressure.isNotEmpty) {
        request.fields['blood_pressure'] = bloodPressure;
      }
      if (weight != null && weight.isNotEmpty) {
        request.fields['weight'] = weight;
      }
      if (notes != null && notes.isNotEmpty) {
        request.fields['notes'] = notes;
      }

      // Urine tests
      if (urineKetone != null && urineKetone.isNotEmpty) {
        request.fields['urine_ketone'] = urineKetone;
      }
      if (urineProtein != null && urineProtein.isNotEmpty) {
        request.fields['urine_protein'] = urineProtein;
      }
      if (urineGlucose != null && urineGlucose.isNotEmpty) {
        request.fields['urine_glucose'] = urineGlucose;
      }

      // Medications
      if (medications != null && medications.isNotEmpty) {
        request.fields['medications'] = jsonEncode(medications);
      }

      // Add file if provided
      if (file != null && await file.exists()) {
        final fileStream = http.ByteStream(file.openRead());
        final fileLength = await file.length();
        final fileName = file.path.split('/').last;

        final multipartFile = http.MultipartFile(
          'file',
          fileStream,
          fileLength,
          filename: fileName,
        );

        request.files.add(multipartFile);
      }

      final streamedResponse = await request.send().timeout(
        const Duration(seconds: 30),
        onTimeout: () {
          throw Exception(
            'Upload timeout. Please check your network connection.',
          );
        },
      );

      final response = await http.Response.fromStream(streamedResponse);

      if (response.statusCode == 201 || response.statusCode == 200) {
        final Map<String, dynamic> data =
            json.decode(response.body) as Map<String, dynamic>;
        return data;
      } else {
        final error = json.decode(response.body);
        throw Exception(error['error'] ?? 'Failed to create doctor record');
      }
    } catch (e) {
      if (e.toString().contains('timeout') ||
          e.toString().contains('Connection')) {
        rethrow;
      }
      throw Exception('Error creating doctor record: ${e.toString()}');
    }
  }

  // Update a doctor record
  static Future<Map<String, dynamic>> updateDoctorRecord({
    required int patientId,
    required int recordId,
    required String visitDate,
    // Glucose measurements
    String? bloodGlucoseMgDl,
    String? bloodGlucoseMmolL,
    // HbA1c measurements (NEW)
    String? hba1cNgsp,
    String? hba1cIfcc,
    // Lipid profile (NEW)
    String? totalCholesterol,
    String? hdlCholesterol,
    String? ldlCholesterol,
    String? triglycerides,
    // Kidney function tests (NEW)
    String? creatinine,
    String? egfr,
    String? urea,
    // Liver function tests (NEW)
    String? alt,
    String? ast,
    // Other measurements
    String? bloodPressure,
    String? weight,
    String? notes,
    // Urine tests
    String? urineKetone,
    String? urineProtein,
    String? urineGlucose,
    // Medications
    List<Map<String, dynamic>>? medications,
    // File attachment
    File? file,
  }) async {
    try {
      final uri = Uri.parse(
        '$_baseUrl/api/patient/$patientId/doctor-records/$recordId',
      );

      var request = http.MultipartRequest('PUT', uri);

      // Add form fields
      request.fields['visit_date'] = visitDate;

      // Glucose measurements
      if (bloodGlucoseMgDl != null && bloodGlucoseMgDl.isNotEmpty) {
        request.fields['blood_glucose_mg_dl'] = bloodGlucoseMgDl;
      }
      if (bloodGlucoseMmolL != null && bloodGlucoseMmolL.isNotEmpty) {
        request.fields['blood_glucose_mmol_l'] = bloodGlucoseMmolL;
      }

      // HbA1c measurements (NEW)
      if (hba1cNgsp != null && hba1cNgsp.isNotEmpty) {
        request.fields['hba1c_ngsp'] = hba1cNgsp;
      }
      if (hba1cIfcc != null && hba1cIfcc.isNotEmpty) {
        request.fields['hba1c_ifcc'] = hba1cIfcc;
      }

      // Lipid profile (NEW)
      if (totalCholesterol != null && totalCholesterol.isNotEmpty) {
        request.fields['total_cholesterol'] = totalCholesterol;
      }
      if (hdlCholesterol != null && hdlCholesterol.isNotEmpty) {
        request.fields['hdl_cholesterol'] = hdlCholesterol;
      }
      if (ldlCholesterol != null && ldlCholesterol.isNotEmpty) {
        request.fields['ldl_cholesterol'] = ldlCholesterol;
      }
      if (triglycerides != null && triglycerides.isNotEmpty) {
        request.fields['triglycerides'] = triglycerides;
      }

      // Kidney function tests (NEW)
      if (creatinine != null && creatinine.isNotEmpty) {
        request.fields['creatinine'] = creatinine;
      }
      if (egfr != null && egfr.isNotEmpty) {
        request.fields['egfr'] = egfr;
      }
      if (urea != null && urea.isNotEmpty) {
        request.fields['urea'] = urea;
      }

      // Liver function tests (NEW)
      if (alt != null && alt.isNotEmpty) {
        request.fields['alt'] = alt;
      }
      if (ast != null && ast.isNotEmpty) {
        request.fields['ast'] = ast;
      }

      // Other measurements
      if (bloodPressure != null && bloodPressure.isNotEmpty) {
        request.fields['blood_pressure'] = bloodPressure;
      }
      if (weight != null && weight.isNotEmpty) {
        request.fields['weight'] = weight;
      }
      if (notes != null && notes.isNotEmpty) {
        request.fields['notes'] = notes;
      }

      // Urine tests
      if (urineKetone != null && urineKetone.isNotEmpty) {
        request.fields['urine_ketone'] = urineKetone;
      }
      if (urineProtein != null && urineProtein.isNotEmpty) {
        request.fields['urine_protein'] = urineProtein;
      }
      if (urineGlucose != null && urineGlucose.isNotEmpty) {
        request.fields['urine_glucose'] = urineGlucose;
      }

      // Medications
      if (medications != null && medications.isNotEmpty) {
        request.fields['medications'] = jsonEncode(medications);
      }

      // Add file if provided
      if (file != null && await file.exists()) {
        final fileStream = http.ByteStream(file.openRead());
        final fileLength = await file.length();
        final fileName = file.path.split('/').last;

        final multipartFile = http.MultipartFile(
          'file',
          fileStream,
          fileLength,
          filename: fileName,
        );
        request.files.add(multipartFile);
      }

      final streamedResponse = await request.send().timeout(
        const Duration(seconds: 30),
        onTimeout: () {
          throw Exception(
            'Upload timeout. Please check your network connection.',
          );
        },
      );

      final response = await http.Response.fromStream(streamedResponse);

      if (response.statusCode == 200) {
        final Map<String, dynamic> data =
            json.decode(response.body) as Map<String, dynamic>;
        return data;
      } else {
        final error = json.decode(response.body);
        throw Exception(error['error'] ?? 'Failed to update doctor record');
      }
    } catch (e) {
      if (e.toString().contains('timeout') ||
          e.toString().contains('Connection')) {
        rethrow;
      }
      throw Exception('Error updating doctor record: ${e.toString()}');
    }
  }

  // Delete a doctor record
  static Future<void> deleteDoctorRecord(int patientId, int recordId) async {
    try {
      final uri = Uri.parse(
        '$_baseUrl/api/patient/$patientId/doctor-records/$recordId',
      );
      final response = await http
          .delete(uri, headers: {'Content-Type': 'application/json'})
          .timeout(
            const Duration(seconds: 15),
            onTimeout: () {
              throw Exception(
                'Connection timeout. Please check your network connection.',
              );
            },
          );

      if (response.statusCode != 200 && response.statusCode != 204) {
        final error = json.decode(response.body);
        throw Exception(error['error'] ?? 'Failed to delete doctor record');
      }
    } catch (e) {
      if (e.toString().contains('timeout') ||
          e.toString().contains('Connection')) {
        rethrow;
      }
      throw Exception('Error deleting doctor record: ${e.toString()}');
    }
  }
}
