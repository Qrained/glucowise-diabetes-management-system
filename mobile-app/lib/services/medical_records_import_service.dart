import 'dart:io';
import 'dart:ui' as ui;
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:syncfusion_flutter_pdf/pdf.dart';
import 'package:printing/printing.dart';

class MedicalRecordsImportService {
  /// Extract text from PDF blood test
  /// Automatically handles both digital PDFs (text layer) and scanned PDFs (OCR).
  /// Processes all pages in the PDF.
  static Future<Map<String, dynamic>> extractFromPdf(File file) async {
    try {
      // First, try text extraction for digital PDFs
      final PdfDocument document = PdfDocument(inputBytes: await file.readAsBytes());
      final PdfTextExtractor extractor = PdfTextExtractor(document);
      String extractedText = extractor.extractText();
      final pageCount = document.pages.count;
      document.dispose();
      
      // Check if PDF has meaningful text content
      if (extractedText.trim().isNotEmpty && extractedText.length > 50) {
        // Digital PDF with text layer - use text extraction
        print('📄 Using TEXT EXTRACTION (digital PDF, ${extractedText.length} chars, $pageCount pages)');
        return _parseMedicalData(extractedText);
      } else {
        // Scanned PDF without text layer - use OCR on all pages
        print('📷 Using OCR (scanned PDF, $pageCount pages)');
        return await _extractFromScannedPdf(file, pageCount);
      }
    } catch (e) {
      throw Exception('Failed to extract PDF: ${e.toString()}');
    }
  }

  /// Extract text from scanned PDF using OCR
  /// Processes all pages and combines the extracted text
  static Future<Map<String, dynamic>> _extractFromScannedPdf(File file, int pageCount) async {
    try {
      final fileBytes = await file.readAsBytes();
      final StringBuffer combinedText = StringBuffer();
      
      // Process each page
      for (int pageNum = 0; pageNum < pageCount; pageNum++) {
        try {
          // Rasterize the PDF page to an image using printing package
          final rasterStream = Printing.raster(
            fileBytes,
            pages: [pageNum],
            dpi: 200, // Higher DPI for better OCR accuracy
          );
          
          // Listen to the stream - PdfRaster is the rasterized page itself
          await for (final pdfRaster in rasterStream) {
            // Get PNG bytes directly from PdfRaster
            final pngBytes = await pdfRaster.toImage().then((img) async {
              final byteData = await img.toByteData(format: ui.ImageByteFormat.png);
              return byteData!.buffer.asUint8List();
            });
            
            // Create temporary file for OCR
            final tempDir = Directory.systemTemp;
            final tempImageFile = File(
              '${tempDir.path}/temp_pdf_page_${DateTime.now().millisecondsSinceEpoch}_p${pageNum + 1}.png'
            );
            await tempImageFile.writeAsBytes(pngBytes);
            
            // Apply OCR to the image
            final textRecognizer = TextRecognizer(script: TextRecognitionScript.latin);
            final inputImage = InputImage.fromFile(tempImageFile);
            final recognizedText = await textRecognizer.processImage(inputImage);
            textRecognizer.close();
            
            // Add page text to combined text
            if (recognizedText.text.isNotEmpty) {
              combinedText.writeln('--- Page ${pageNum + 1} ---');
              combinedText.writeln(recognizedText.text);
              combinedText.writeln();
            }
            
            // Clean up temp file
            try {
              await tempImageFile.delete();
            } catch (e) {
              // Ignore cleanup errors
            }
          }
        } catch (pageError) {
          // If one page fails, continue with others
          combinedText.writeln('--- Page ${pageNum + 1}: Error extracting ---');
        }
      }
      
      // Parse the combined text from all pages
      final extractedText = combinedText.toString();
      if (extractedText.trim().isEmpty) {
        throw Exception('Could not extract text from any page of the PDF');
      }
      
      // Debug logging - print raw extracted text
      print('=== RAW OCR EXTRACTED TEXT (${extractedText.length} chars) ===');
      print(extractedText);
      print('=== END RAW TEXT ===');
      
      final result = _parseMedicalData(extractedText);
      
      // Debug logging - show extraction results
      print('=== EXTRACTION RESULTS ===');
      print('Success: ${result['success']}');
      print('Fields found: ${result.keys.where((k) => k != 'success' && k != 'rawText' && result[k] != null).length}');
      result.forEach((key, value) {
        if (key != 'success' && key != 'rawText' && value != null) {
          print('  $key: $value');
        }
      });
      print('=== END RESULTS ===');
      
      return result;
    } catch (e) {
      throw Exception('Failed to extract from scanned PDF: ${e.toString()}');
    }
  }

  /// Extract text from image using OCR
  static Future<Map<String, dynamic>> extractFromImage(File imageFile) async {
    try {
      // Initialize text recognizer
      final textRecognizer = TextRecognizer(script: TextRecognitionScript.latin);
      
      // Process image
      final InputImage inputImage = InputImage.fromFile(imageFile);
      final RecognizedText recognizedText = await textRecognizer.processImage(inputImage);
      
      // Close recognizer
      textRecognizer.close();
      
      // Get extracted text
      String extractedText = recognizedText.text;
      
      // Parse the extracted text
      return _parseMedicalData(extractedText);
    } catch (e) {
      throw Exception('Failed to extract from image: ${e.toString()}');
    }
  }

  /// Parse medical data from extracted text
  static Map<String, dynamic> _parseMedicalData(String text) {
    final Map<String, dynamic> result = {
      'patientName': null,
      'patientAge': null,
      'patientGender': null,
      'testDate': null,
      'hba1cNgsp': null,
      'hba1cIfcc': null,
      'glucose': null,
      'glucoseUnit': null,
      'totalCholesterol': null,
      'hdlCholesterol': null,
      'ldlCholesterol': null,
      'triglycerides': null,
      'creatinine': null,
      'egfr': null,
      'urea': null,
      'alt': null,
      'ast': null,
      'bloodPressure': null,
      'weight': null,
      'urineKetone': null,
      'urineProtein': null,
      'urineGlucose': null,
      'rawText': text, // Include raw text for debugging
      'confidence': 'medium', // Default confidence
    };

    // Extract patient name - IMPROVED to handle extra spaces and line breaks
    final namePatterns = [
      RegExp(r'Name\s*[:：]\s*([A-Z][A-Za-z\s]+?)(?=\n|NRIC|$)', caseSensitive: false),
      RegExp(r'Patient\s+Name\s*[:：]\s*([A-Z][A-Za-z\s]+?)(?=\n|NRIC|$)', caseSensitive: false),
    ];
    for (var pattern in namePatterns) {
      final match = pattern.firstMatch(text);
      if (match != null) {
        result['patientName'] = match.group(1)?.trim();
        break;
      }
    }

    // Extract age - IMPROVED to handle extra spaces
    final ageMatch = RegExp(r'Age\s*[:：]\s*(\d+)', caseSensitive: false).firstMatch(text);
    if (ageMatch != null) {
      result['patientAge'] = int.tryParse(ageMatch.group(1)!);
    }

    // Extract gender - IMPROVED to handle concatenated text (e.g., "FemaleSample")
    final genderPatterns = [
      RegExp(r'Gender\s*[:：]\s*(Male|Female)', caseSensitive: false),
      RegExp(r'Sex\s*[:：]\s*(Male|Female|M|F)', caseSensitive: false),
    ];
    for (var pattern in genderPatterns) {
      final match = pattern.firstMatch(text);
      if (match != null) {
        final gender = match.group(1)!.toUpperCase();
        result['patientGender'] = gender.startsWith('M') ? 'Male' : 'Female';
        break;
      }
    }

    // Extract test date - IMPROVED: Look for date near "Collected" or "Reported"  
    final datePatterns = [
      // Look for "Collected: DD.MM.YYYY HH:MM:SS" - extract just the date part
      RegExp(r'Collected\s*[:：]\s*(\d{1,2}[./-]\d{1,2}[./-]\d{2,4})', caseSensitive: false),
      // Look for "Reported: DD.MM.YYYY HH:MM:SS"
      RegExp(r'Reported\s*[:：]\s*(\d{1,2}[./-]\d{1,2}[./-]\d{2,4})', caseSensitive: false),
      // Look for "Test Date:" or "Date:" (but not "DOB:")
      RegExp(r'Test\s+Date\s*[:：]\s*(\d{1,2}[./-]\d{1,2}[./-]\d{2,4})', caseSensitive: false),
      RegExp(r'(?<!D)(?<!DO)(?<!DOB)\s+Date\s*[:：]\s*(\d{1,2}[./-]\d{1,2}[./-]\d{2,4})', caseSensitive: false),
    ];
    
    for (var pattern in datePatterns) {
      final match = pattern.firstMatch(text);
      if (match != null) {
        String dateStr = match.group(1)!;
        // Convert dots to slashes for consistency: 12.11.2025 -> 12/11/2025
        dateStr = dateStr.replaceAll('.', '/');
        result['testDate'] = dateStr;
        break;
      }
    }

    // Extract HbA1c NGSP (%) - with validation
    final hba1cNgspMatch = RegExp(
      r'HbA1c\s*[^\d]*NGSP\s*[^\d]*([\d.]+)\s*%',
      caseSensitive: false,
    ).firstMatch(text);
    if (hba1cNgspMatch != null) {
      final value = double.tryParse(hba1cNgspMatch.group(1)!);
      // Validate range - HbA1c NGSP typically 4.0-15.0%
      if (value != null && value >= 3.0 && value <= 20.0) {
        result['hba1cNgsp'] = value;
      }
    }

    // Extract HbA1c IFCC (mmol/mol) - with validation
    final hba1cIfccMatch = RegExp(
      r'HbA1c\s*[^\d]*IFCC\s*[^\d]*(\d+)\s*mmol/mol',
      caseSensitive: false,
    ).firstMatch(text);
    if (hba1cIfccMatch != null) {
      final value = int.tryParse(hba1cIfccMatch.group(1)!);
      // Validate range - HbA1c IFCC typically 20-140 mmol/mol
      if (value != null && value >= 15 && value <= 200) {
        result['hba1cIfcc'] = value;
      }
    }

    // Extract Glucose - IMPROVED with validation
    final glucosePatterns = [
      // "Glucose - Plasma 4.0 mmol/L"
      RegExp(r'Glucose\s*[-–]\s*Plasma\s*[:：]?\s*([\d.]+)\s*(mmol/L|mg/dL)', caseSensitive: false),
      // "Glucose: 4.6 mmol/L" or "Glucose 4.6 mmol/L"
      RegExp(r'Glucose\s*[:：]?\s*([\d.]+)\s*(mmol/L|mg/dL)', caseSensitive: false),
      // "Fasting Glucose 4.6 mmol/L"
      RegExp(r'Fasting\s+Glucose\s*[:：]?\s*([\d.]+)\s*(mmol/L|mg/dL)', caseSensitive: false),
    ];
    
    for (var pattern in glucosePatterns) {
      final match = pattern.firstMatch(text);
      if (match != null) {
        final value = double.tryParse(match.group(1)!);
        final unit = match.group(2);
        
        // Validate range based on unit
        bool isValid = false;
        if (unit == 'mmol/L' && value != null && value >= 2.0 && value <= 30.0) {
          isValid = true;
        } else if (unit == 'mg/dL' && value != null && value >= 40 && value <= 500) {
          isValid = true;
        }
        
        if (isValid) {
          result['glucose'] = value;
          result['glucoseUnit'] = unit;
          break;
        }
      }
    }

    // Extract Total Cholesterol - IMPROVED to look on same line
    final totalCholPatterns = [
      // "Total Cholesterol 5.1 mmol/L" or "Total Cholesterol: 5.1" (same line, closer match)
      RegExp(r'Total\s+Cholesterol\s*[:：]?\s*([\d.]+)\s*(?:mmol/L)?', caseSensitive: false),
      // "TOTAL CHOLESTEROL   5.1" (with spaces)
      RegExp(r'TOTAL\s+CHOLESTEROL\s+([\d.]+)', caseSensitive: false),
    ];
    
    for (var pattern in totalCholPatterns) {
      final match = pattern.firstMatch(text);
      if (match != null) {
        final value = double.tryParse(match.group(1)!);
        // Validate range - Total Cholesterol typically 2.0-10.0 mmol/L
        if (value != null && value >= 2.0 && value <= 15.0) {
          result['totalCholesterol'] = value;
          break;
        }
      }
    }

    // Extract HDL Cholesterol - IMPROVED to look on same line with validation
    final hdlPatterns = [
      // "HDL-Cholesterol 1.6" or "HDL Cholesterol: 1.6"
      RegExp(r'HDL[-\s]*Cholesterol\s*[:：]?\s*([\d.]+)', caseSensitive: false),
      // "HDL 1.6 mmol/L" (word boundary to avoid partial matches)
      RegExp(r'\bHDL\s*[:：]?\s*([\d.]+)\s*(?:mmol/L)?', caseSensitive: false),
    ];
    
    for (var pattern in hdlPatterns) {
      final match = pattern.firstMatch(text);
      if (match != null) {
        final value = double.tryParse(match.group(1)!);
        // Validate range - HDL typically 0.5-3.0 mmol/L
        if (value != null && value >= 0.5 && value <= 4.0) {
          result['hdlCholesterol'] = value;
          break;
        }
      }
    }

    // Extract LDL Cholesterol - IMPROVED with validation
    final ldlPatterns = [
      // "LDL-Cholesterol 3.5" or "LDL Cholesterol: 3.5"
      RegExp(r'LDL[-\s]*Cholesterol\s*[:：]?\s*([\d.]+)', caseSensitive: false),
      // "Non-HDL-Cholesterol 3.5"
      RegExp(r'Non[-\s]*HDL[-\s]*Cholesterol\s*[:：]?\s*([\d.]+)', caseSensitive: false),
      // "LDL 3.5 mmol/L"
      RegExp(r'\bLDL\s*[:：]?\s*([\d.]+)\s*(?:mmol/L)?', caseSensitive: false),
    ];
    
    for (var pattern in ldlPatterns) {
      final match = pattern.firstMatch(text);
      if (match != null) {
        final value = double.tryParse(match.group(1)!);
        // Validate range - LDL typically 1.0-7.0 mmol/L
        if (value != null && value >= 1.0 && value <= 8.0) {
          result['ldlCholesterol'] = value;
          break;
        }
      }
    }

    // Extract Triglycerides - IMPROVED with validation
    final trigPatterns = [
      // "Triglycerides 0.8" or "Triglycerides: 0.8"
      RegExp(r'Triglycerides?\s*[:：]?\s*([\d.]+)', caseSensitive: false),
      // "Trig 0.8"
      RegExp(r'\bTrig\s*[:：]?\s*([\d.]+)', caseSensitive: false),
    ];
    
    for (var pattern in trigPatterns) {
      final match = pattern.firstMatch(text);
      if (match != null) {
        final value = double.tryParse(match.group(1)!);
        // Validate range - Triglycerides typically 0.3-5.0 mmol/L
        if (value != null && value >= 0.3 && value <= 10.0) {
          result['triglycerides'] = value;
          break;
        }
      }
    }

    // Extract Creatinine - with validation
    final creatPatterns = [
      RegExp(r'Creatinine\s*[:：]?\s*(\d+)\s*(?:µmol/L|umol/L|μmol/L)?', caseSensitive: false),
      RegExp(r'Creatinine\s*[-–]\s*Serum\s*[:：]?\s*(\d+)', caseSensitive: false),
    ];
    
    for (var pattern in creatPatterns) {
      final match = pattern.firstMatch(text);
      if (match != null) {
        final value = int.tryParse(match.group(1)!);
        // Validate range - Creatinine typically 30-500 µmol/L
        if (value != null && value >= 30 && value <= 500) {
          result['creatinine'] = value;
          break;
        }
      }
    }

    // Extract eGFR - with validation
    final egfrPatterns = [
      RegExp(r'eGFR\s*[:：]?\s*(\d+)\s*(?:mL/min|ml/min)?', caseSensitive: false),
      RegExp(r'GFR\s*[:：]?\s*(\d+)\s*(?:mL/min|ml/min)?', caseSensitive: false),
    ];
    
    for (var pattern in egfrPatterns) {
      final match = pattern.firstMatch(text);
      if (match != null) {
        final value = int.tryParse(match.group(1)!);
        // Validate range - eGFR typically 15-150 mL/min
        if (value != null && value >= 15 && value <= 150) {
          result['egfr'] = value;
          break;
        }
      }
    }

    // Extract Blood Pressure - FIXED: Only match if labeled as BP
    final bpPatterns = [
      // "Blood Pressure: 120/80"
      RegExp(r'Blood\s+Pressure\s*[:：]\s*(\d{2,3})\s*/\s*(\d{2,3})', caseSensitive: false),
      // "BP: 120/80"
      RegExp(r'\bBP\s*[:：]\s*(\d{2,3})\s*/\s*(\d{2,3})', caseSensitive: false),
    ];
    
    for (var pattern in bpPatterns) {
      final match = pattern.firstMatch(text);
      if (match != null) {
        result['bloodPressure'] = '${match.group(1)}/${match.group(2)}';
        break;
      }
    }

    // Calculate confidence score - IMPROVED
    int foundFields = 0;
    // int totalImportantFields = 9; // More comprehensive
    
    if (result['hba1cNgsp'] != null) foundFields++;
    if (result['glucose'] != null) foundFields++;
    if (result['totalCholesterol'] != null) foundFields++;
    if (result['hdlCholesterol'] != null) foundFields++;
    if (result['ldlCholesterol'] != null) foundFields++;
    if (result['triglycerides'] != null) foundFields++;
    if (result['testDate'] != null) foundFields++;
    if (result['patientName'] != null) foundFields++;
    if (result['creatinine'] != null || result['egfr'] != null) foundFields++;

    if (foundFields >= 7) {
      result['confidence'] = 'high';
    } else if (foundFields >= 4) {
      result['confidence'] = 'medium';
    } else {
      result['confidence'] = 'low';
    }

    return result;
  }

  /// Determine status for medical values
  static Map<String, String> getValueStatus(Map<String, dynamic> data) {
    final Map<String, String> statuses = {};

    // HbA1c Status
    if (data['hba1cNgsp'] != null) {
      final hba1c = data['hba1cNgsp'] as double;
      if (hba1c < 5.7) {
        statuses['hba1c'] = 'Normal';
      } else if (hba1c < 6.5) {
        statuses['hba1c'] = 'Prediabetes';
      } else {
        statuses['hba1c'] = 'Diabetes';
      }
    }

    // Glucose Status (mmol/L)
    if (data['glucose'] != null && data['glucoseUnit'] == 'mmol/L') {
      final glucose = data['glucose'] as double;
      if (glucose < 4.1) {
        statuses['glucose'] = 'Low';
      } else if (glucose <= 5.9) {
        statuses['glucose'] = 'Normal';
      } else if (glucose <= 7.0) {
        statuses['glucose'] = 'Prediabetes';
      } else {
        statuses['glucose'] = 'High';
      }
    }

    // Total Cholesterol Status (mmol/L)
    if (data['totalCholesterol'] != null) {
      final chol = data['totalCholesterol'] as double;
      if (chol < 5.2) {
        statuses['totalCholesterol'] = 'Normal';
      } else if (chol < 6.2) {
        statuses['totalCholesterol'] = 'Borderline';
      } else {
        statuses['totalCholesterol'] = 'High';
      }
    }

    // HDL Cholesterol Status (mmol/L)
    if (data['hdlCholesterol'] != null) {
      final hdl = data['hdlCholesterol'] as double;
      if (hdl >= 1.0) {
        statuses['hdl'] = 'Normal';
      } else {
        statuses['hdl'] = 'Low';
      }
    }

    // LDL Cholesterol Status (mmol/L)
    if (data['ldlCholesterol'] != null) {
      final ldl = data['ldlCholesterol'] as double;
      if (ldl < 3.4) {
        statuses['ldl'] = 'Normal';
      } else if (ldl < 4.1) {
        statuses['ldl'] = 'Borderline';
      } else {
        statuses['ldl'] = 'High';
      }
    }

    // Triglycerides Status (mmol/L)
    if (data['triglycerides'] != null) {
      final trig = data['triglycerides'] as double;
      if (trig < 1.7) {
        statuses['triglycerides'] = 'Normal';
      } else if (trig < 2.3) {
        statuses['triglycerides'] = 'Borderline';
      } else {
        statuses['triglycerides'] = 'High';
      }
    }

    return statuses;
  }

  /// Get color for status
  static String getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'normal':
        return '#34C759'; // Green
      case 'borderline':
      case 'prediabetes':
        return '#FF9500'; // Orange
      case 'high':
      case 'diabetes':
        return '#FF3B30'; // Red
      case 'low':
        return '#007AFF'; // Blue
      default:
        return '#8E8E93'; // Gray
    }
  }

  /// Format extracted data for display
  static String formatForDisplay(Map<String, dynamic> data) {
    final buffer = StringBuffer();
    
    if (data['patientName'] != null) {
      buffer.writeln('Patient: ${data['patientName']}');
    }
    if (data['testDate'] != null) {
      buffer.writeln('Date: ${data['testDate']}');
    }
    
    buffer.writeln('\n--- Blood Test Results ---');
    
    if (data['hba1cNgsp'] != null) {
      buffer.writeln('HbA1c: ${data['hba1cNgsp']}%');
    }
    if (data['hba1cIfcc'] != null) {
      buffer.writeln('HbA1c (IFCC): ${data['hba1cIfcc']} mmol/mol');
    }
    if (data['glucose'] != null) {
      buffer.writeln('Glucose: ${data['glucose']} ${data['glucoseUnit'] ?? 'mmol/L'}');
    }
    if (data['totalCholesterol'] != null) {
      buffer.writeln('Total Cholesterol: ${data['totalCholesterol']} mmol/L');
    }
    if (data['hdlCholesterol'] != null) {
      buffer.writeln('HDL Cholesterol: ${data['hdlCholesterol']} mmol/L');
    }
    if (data['ldlCholesterol'] != null) {
      buffer.writeln('LDL Cholesterol: ${data['ldlCholesterol']} mmol/L');
    }
    if (data['triglycerides'] != null) {
      buffer.writeln('Triglycerides: ${data['triglycerides']} mmol/L');
    }
    
    buffer.writeln('\nConfidence: ${data['confidence']}');
    
    return buffer.toString();
  }
}
