// Pure Dart — zero Flutter UI imports.

import 'decimal_math.dart';

enum GlucoseUnitType { mmol, mgdl }

enum GlucoseUnitDetection { mmol, mgdl, ambiguous }

abstract final class GlucoseUnit {
  static const int minPlausibleMgdl = 20;
  static const int maxPlausibleMgdl = 600;

  static GlucoseUnitDetection detect(num v) {
    if (v < 20) return GlucoseUnitDetection.mmol;
    if (v < 40) return GlucoseUnitDetection.ambiguous;
    return GlucoseUnitDetection.mgdl;
  }

  /// Convert to whole mg/dL, rounding half up AFTER conversion (matches drid_reference.py).
  static int toMgdl(Object value, GlucoseUnitType unit) {
    if (unit == GlucoseUnitType.mmol) {
      final hundredths = DecimalMath.roundHalfUpScaled(value, 2);
      return (hundredths * 18 + 50) ~/ 100;
    }
    return DecimalMath.roundHalfUpScaled(value, 0);
  }

  static bool plausible(int mgdl) {
    return mgdl >= minPlausibleMgdl && mgdl <= maxPlausibleMgdl;
  }

  static GlucoseUnitType? parseUnit(String? raw) {
    switch (raw) {
      case 'mmol':
        return GlucoseUnitType.mmol;
      case 'mgdl':
        return GlucoseUnitType.mgdl;
      default:
        return null;
    }
  }
}
