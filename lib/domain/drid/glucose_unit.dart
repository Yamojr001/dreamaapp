// Pure Dart — ZERO package:flutter imports allowed in lib/domain/drid/.

enum GlucoseUnitType { mmol, mgdl }

enum GlucoseUnitDetection { mmol, mgdl, ambiguous }

abstract final class GlucoseUnit {
  static const double mmolFactor = 18.0;
  static const double minPlausibleMgdl = 20.0;
  static const double maxPlausibleMgdl = 600.0;

  static GlucoseUnitDetection detect(double v) {
    if (v < 20.0) return GlucoseUnitDetection.mmol;
    if (v < 40.0) return GlucoseUnitDetection.ambiguous;
    return GlucoseUnitDetection.mgdl;
  }

  static double toMgdl(double v, GlucoseUnitType unit) {
    return unit == GlucoseUnitType.mmol ? v * mmolFactor : v;
  }

  static bool plausible(double mgdl) {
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
