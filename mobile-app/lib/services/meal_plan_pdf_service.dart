import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

class MealPlanPdfService {
  // Smart column width distribution (total = 531pt)
  static const double dayColumnWidth = 50;
  static const double breakfastColumnWidth = 100;
  static const double snackColumnWidth = 70;
  static const double lunchColumnWidth = 80;
  static const double dinnerColumnWidth = 80;
  static const double dessertColumnWidth = 96;
  static const double totalColumnWidth = 55;

  static Future<void> generateAndSharePdf({
    required String templateName,
    required int durationDays,
    required String patientName,
    required Map<int, Map<String, Map<String, dynamic>>> organizedEntries,
    required int targetCalories,
    required int targetCarbs,
    required int targetProtein,
    required int targetFat,
    String? nutritionistNote,
    String? nutritionistName,
    int? weekNumber,
  }) async {
    final pdf = pw.Document();

    // Short day names
    const dayNames = ['MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT', 'SUN'];
    const mealTypes = ['BREAKFAST', 'SNACK', 'LUNCH', 'DINNER', 'DESSERT'];
    
    final weeksInPlan = (durationDays / 7).ceil();
    final monthDescription = weeksInPlan > 4 ? '${(durationDays / 30).ceil()}-Month Plan' : '$weeksInPlan-Week Plan';

    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              // Header
              pw.Center(
                child: pw.Text(
                  'WEEKLY MEAL PLANNER',
                  style: pw.TextStyle(
                    fontSize: 32,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfColor.fromHex('#1A237E'),
                    letterSpacing: 2,
                  ),
                ),
              ),
              
              pw.SizedBox(height: 16),
              
              pw.Divider(color: PdfColor.fromHex('#1A237E'), thickness: 2),
              
              pw.SizedBox(height: 12),
              
              // Metadata row
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        'WEEK:',
                        style: pw.TextStyle(
                          fontSize: 11,
                          fontWeight: pw.FontWeight.bold,
                          color: PdfColor.fromHex('#1A237E'),
                        ),
                      ),
                      pw.Text(
                        weekNumber != null ? 'Week $weekNumber' : '_____________',
                        style: const pw.TextStyle(fontSize: 10),
                      ),
                    ],
                  ),
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        'MONTH:',
                        style: pw.TextStyle(
                          fontSize: 11,
                          fontWeight: pw.FontWeight.bold,
                          color: PdfColor.fromHex('#1A237E'),
                        ),
                      ),
                      pw.Text(
                        '_____________',
                        style: const pw.TextStyle(fontSize: 10),
                      ),
                    ],
                  ),
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        'PATIENT:',
                        style: pw.TextStyle(
                          fontSize: 11,
                          fontWeight: pw.FontWeight.bold,
                          color: PdfColor.fromHex('#1A237E'),
                        ),
                      ),
                      pw.Text(
                        patientName,
                        style: const pw.TextStyle(fontSize: 10),
                      ),
                    ],
                  ),
                ],
              ),
              
              pw.SizedBox(height: 16),

              // Nutritionist Note
              if (nutritionistNote != null && nutritionistNote.isNotEmpty) ...[
                pw.Container(
                  padding: const pw.EdgeInsets.all(10),
                  decoration: pw.BoxDecoration(
                    color: PdfColor.fromHex('#E3F2FD'),
                    border: pw.Border.all(color: PdfColor.fromHex('#2196F3')),
                  ),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        'Note from ${nutritionistName ?? "Nutritionist"}:',
                        style: pw.TextStyle(
                          fontSize: 9,
                          fontWeight: pw.FontWeight.bold,
                          color: PdfColor.fromHex('#1976D2'),
                        ),
                      ),
                      pw.SizedBox(height: 4),
                      pw.Text(
                        nutritionistNote,
                        style: const pw.TextStyle(fontSize: 8),
                      ),
                    ],
                  ),
                ),
                pw.SizedBox(height: 12),
              ],

              // Meal Plan Table with fixed column widths
              pw.Expanded(
                child: pw.Table(
                  border: pw.TableBorder.all(color: PdfColor.fromHex('#1A237E'), width: 2),
                  columnWidths: {
                    0: const pw.FixedColumnWidth(dayColumnWidth),
                    1: const pw.FixedColumnWidth(breakfastColumnWidth),
                    2: const pw.FixedColumnWidth(snackColumnWidth),
                    3: const pw.FixedColumnWidth(lunchColumnWidth),
                    4: const pw.FixedColumnWidth(dinnerColumnWidth),
                    5: const pw.FixedColumnWidth(dessertColumnWidth),
                    6: const pw.FixedColumnWidth(totalColumnWidth),
                  },
                  children: [
                    // Header Row
                    pw.TableRow(
                      decoration: pw.BoxDecoration(color: PdfColors.white),
                      children: [
                        pw.Container(
                          padding: const pw.EdgeInsets.all(6),
                          child: pw.Text(''),
                        ),
                        ...mealTypes.map((meal) => pw.Container(
                          padding: const pw.EdgeInsets.all(6),
                          child: pw.Center(
                            child: pw.Text(
                              meal,
                              style: pw.TextStyle(
                                fontSize: 9,
                                fontWeight: pw.FontWeight.bold,
                                color: PdfColor.fromHex('#1A237E'),
                              ),
                            ),
                          ),
                        )),
                        pw.Container(
                          padding: const pw.EdgeInsets.all(6),
                          child: pw.Center(
                            child: pw.Text(
                              'TOTAL',
                              style: pw.TextStyle(
                                fontSize: 9,
                                fontWeight: pw.FontWeight.bold,
                                color: PdfColor.fromHex('#FF9500'),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    
                    // Day Rows
                    ...List.generate(7, (dayIndex) {
                      final dayNumber = dayIndex + 1;
                      final dayName = dayNames[dayIndex];
                      
                      // Calculate total calories for the day
                      int totalCalories = 0;
                      for (var mealType in mealTypes) {
                        final mealKey = _getMealKey(mealType);
                        final entry = organizedEntries[dayNumber]?[mealKey];
                        if (entry?['calories'] != null) {
                          totalCalories += entry!['calories'] as int;
                        }
                      }
                      
                      return pw.TableRow(
                        decoration: pw.BoxDecoration(color: PdfColors.white),
                        children: [
                          // Day Name Cell
                          pw.Container(
                            padding: const pw.EdgeInsets.all(8),
                            child: pw.Text(
                              dayName,
                              style: pw.TextStyle(
                                fontSize: 10,
                                fontWeight: pw.FontWeight.bold,
                                color: PdfColor.fromHex('#1A237E'),
                              ),
                            ),
                          ),
                          
                          // Meal Cells
                          ...mealTypes.map((mealType) {
                            final mealKey = _getMealKey(mealType);
                            final entry = organizedEntries[dayNumber]?[mealKey];
                            final description = entry?['description'] ?? '';
                            final calories = entry?['calories'];
                            
                            return pw.Container(
                              padding: const pw.EdgeInsets.all(6),
                              constraints: const pw.BoxConstraints(minHeight: 70),
                              child: description.isEmpty
                                  ? pw.Center(
                                      child: pw.Text(
                                        '',
                                        style: pw.TextStyle(
                                          fontSize: 16,
                                          color: PdfColors.grey300,
                                        ),
                                      ),
                                    )
                                  : pw.Column(
                                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                                      mainAxisAlignment: pw.MainAxisAlignment.start,
                                      children: [
                                        pw.Text(
                                          description,
                                          style: const pw.TextStyle(
                                            fontSize: 8,
                                            color: PdfColors.black,
                                          ),
                                          maxLines: 5,
                                        ),
                                        if (calories != null) ...[
                                          pw.SizedBox(height: 4),
                                          pw.Text(
                                            '$calories cal',
                                            style: pw.TextStyle(
                                              fontSize: 7,
                                              color: PdfColors.grey700,
                                              fontWeight: pw.FontWeight.bold,
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                            );
                          }),
                          
                          // Total Calories Cell
                          pw.Container(
                            padding: const pw.EdgeInsets.all(6),
                            decoration: pw.BoxDecoration(
                              color: totalCalories > 0 
                                  ? PdfColor.fromHex('#FF9500').shade(0.9)
                                  : PdfColors.white,
                            ),
                            child: pw.Center(
                              child: pw.Text(
                                totalCalories > 0 ? '$totalCalories\ncal' : '-',
                                style: pw.TextStyle(
                                  fontSize: 10,
                                  fontWeight: pw.FontWeight.bold,
                                  color: totalCalories > 0 
                                      ? PdfColor.fromHex('#FF9500')
                                      : PdfColors.grey400,
                                ),
                                textAlign: pw.TextAlign.center,
                              ),
                            ),
                          ),
                        ],
                      );
                    }),
                  ],
                ),
              ),

              pw.SizedBox(height: 16),

              // Footer Quote
              pw.Center(
                child: pw.Text(
                  '"LET\'S BE HEALTHY!"',
                  style: pw.TextStyle(
                    fontSize: 18,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfColor.fromHex('#1A237E'),
                    letterSpacing: 1,
                  ),
                ),
              ),

              pw.SizedBox(height: 12),

              // Footer Info
              if (targetCalories > 0 || monthDescription.isNotEmpty)
                pw.Container(
                  padding: const pw.EdgeInsets.all(8),
                  decoration: pw.BoxDecoration(
                    color: PdfColor.fromHex('#F5F5F5'),
                  ),
                  child: pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      if (targetCalories > 0)
                        pw.Text(
                          'Daily Target: $targetCalories kcal',
                          style: pw.TextStyle(
                            fontSize: 8,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                      pw.Text(
                        monthDescription,
                        style: const pw.TextStyle(fontSize: 8),
                      ),
                      pw.Text(
                        'Generated: ${DateTime.now().toString().split(' ')[0]}',
                        style: pw.TextStyle(
                          fontSize: 8,
                          color: PdfColors.grey600,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          );
        },
      ),
    );

    await Printing.sharePdf(
      bytes: await pdf.save(),
      filename: '${templateName.replaceAll(' ', '_')}_Week${weekNumber ?? ''}.pdf',
    );
  }

  static String _getMealKey(String mealType) {
    switch (mealType) {
      case 'BREAKFAST':
        return 'Breakfast';
      case 'LUNCH':
        return 'Lunch';
      case 'DINNER':
        return 'Dinner';
      case 'SNACK':
      case 'SNACKS':
        return 'Snack';
      case 'DESSERT':
        return 'Dessert';
      default:
        return mealType;
    }
  }
}
