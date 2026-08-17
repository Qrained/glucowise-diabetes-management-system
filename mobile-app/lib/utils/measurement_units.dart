import 'package:shared_preferences/shared_preferences.dart';

enum MeasurementUnit { cm, inches }

class MeasurementUnits {
  static const String _prefKey = 'measurement_unit';
  static const MeasurementUnit _defaultUnit = MeasurementUnit.cm;

  // Get current unit preference
  static Future<MeasurementUnit> getUnit() async {
    final prefs = await SharedPreferences.getInstance();
    final unitString = prefs.getString(_prefKey);
    if (unitString == null) return _defaultUnit;
    return unitString == 'inches' ? MeasurementUnit.inches : MeasurementUnit.cm;
  }

  // Save unit preference
  static Future<void> setUnit(MeasurementUnit unit) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefKey, unit == MeasurementUnit.inches ? 'inches' : 'cm');
  }

  // Convert cm to inches
  static double cmToInches(double cm) {
    return cm / 2.54;
  }

  // Convert inches to cm
  static double inchesToCm(double inches) {
    return inches * 2.54;
  }

  // Format value with unit
  static String formatValue(double? value, MeasurementUnit unit) {
    if (value == null) return '--';
    final displayValue = unit == MeasurementUnit.inches 
        ? cmToInches(value) 
        : value;
    final unitString = unit == MeasurementUnit.inches ? 'in' : 'cm';
    return '${displayValue.toStringAsFixed(1)} $unitString';
  }

  // Get unit string
  static String getUnitString(MeasurementUnit unit) {
    return unit == MeasurementUnit.inches ? 'in' : 'cm';
  }

  // Parse input value (user enters in their preferred unit, convert to cm for storage)
  static double? parseInput(String? input, MeasurementUnit unit) {
    if (input == null || input.trim().isEmpty) return null;
    final value = double.tryParse(input.trim());
    if (value == null) return null;
    // Convert to cm for storage (database always stores in cm)
    return unit == MeasurementUnit.inches ? inchesToCm(value) : value;
  }

  // Convert stored value (cm) to display unit
  static double? convertForDisplay(double? value, MeasurementUnit unit) {
    if (value == null) return null;
    return unit == MeasurementUnit.inches ? cmToInches(value) : value;
  }
}

