// Pure Dart — zero Flutter UI imports.

import 'glucose_unit.dart';

enum OgttCategory {
  normal(0, 'normal'),
  prediabetes(1, 'prediabetes'),
  diabetes(2, 'diabetes');

  const OgttCategory(this.severity, this.wireValue);
  final int severity;
  final String wireValue;
}

class OgttEvaluation {
  const OgttEvaluation({
    required this.stop,
    required this.fasting,
    required this.twoHour,
    required this.overall,
    required this.late,
    required this.indicativeOnly,
  });

  final String? stop; // 'low' | 'high' | null
  final OgttCategory? fasting;
  final OgttCategory? twoHour;
  final OgttCategory? overall;
  final bool late;
  final bool indicativeOnly;
}

class OgttInterpreter {
  const OgttInterpreter({
    this.fastingPrediabetes = 100,
    this.fastingDiabetes = 126,
    this.twoHourPrediabetes = 140,
    this.twoHourDiabetes = 200,
    this.lateAfterMinutes = 130,
    this.baselineStopLow = 70,
    this.baselineStopHigh = 250,
  });

  final int fastingPrediabetes;
  final int fastingDiabetes;
  final int twoHourPrediabetes;
  final int twoHourDiabetes;
  final int lateAfterMinutes;
  final int baselineStopLow;
  final int baselineStopHigh;

  factory OgttInterpreter.fromRulesMap(Map<String, dynamic> ogtt) {
    final fasting = (ogtt['fasting'] as List).map((e) => (e as num).toInt()).toList();
    final twoHour = (ogtt['two_hour'] as List).map((e) => (e as num).toInt()).toList();
    return OgttInterpreter(
      fastingPrediabetes: fasting[0],
      fastingDiabetes: fasting[1],
      twoHourPrediabetes: twoHour[0],
      twoHourDiabetes: twoHour[1],
      lateAfterMinutes: (ogtt['late_after_minutes'] as num?)?.toInt() ?? (120 + ((ogtt['late_minutes'] as num?)?.toInt() ?? 10)),
      baselineStopLow: (ogtt['baseline_stop_low_mgdl'] as num?)?.toInt() ?? 70,
      baselineStopHigh: (ogtt['baseline_stop_high_mgdl'] as num?)?.toInt() ?? 250,
    );
  }

  String? baselineStop(int fastingMgdl) {
    if (fastingMgdl < baselineStopLow) return 'low';
    if (fastingMgdl > baselineStopHigh) return 'high';
    return null;
  }

  OgttCategory fasting(int mgdl) {
    if (mgdl >= fastingDiabetes) return OgttCategory.diabetes;
    if (mgdl >= fastingPrediabetes) return OgttCategory.prediabetes;
    return OgttCategory.normal;
  }

  OgttCategory twoHour(int mgdl) {
    if (mgdl >= twoHourDiabetes) return OgttCategory.diabetes;
    if (mgdl >= twoHourPrediabetes) return OgttCategory.prediabetes;
    return OgttCategory.normal;
  }

  bool isLate(int minutesAfterDrink) => minutesAfterDrink > lateAfterMinutes;

  OgttEvaluation evaluateValues({
    required Object baselineValue,
    required GlucoseUnitType baselineUnit,
    Object? secondValue,
    GlucoseUnitType? secondUnit,
    int? minutesAfterDrink,
    String? baselineSource,
    String? secondSource,
  }) {
    final b = GlucoseUnit.toMgdl(baselineValue, baselineUnit);
    final stop = baselineStop(b);
    final indicative = baselineSource == 'meter' || secondSource == 'meter';
    if (stop != null) {
      return OgttEvaluation(
        stop: stop,
        fasting: null,
        twoHour: null,
        overall: null,
        late: false,
        indicativeOnly: indicative,
      );
    }

    final fCat = fasting(b);
    if (secondValue == null || secondUnit == null) {
      return OgttEvaluation(
        stop: null,
        fasting: fCat,
        twoHour: null,
        overall: null,
        late: false,
        indicativeOnly: indicative,
      );
    }

    final t = GlucoseUnit.toMgdl(secondValue, secondUnit);
    final hCat = twoHour(t);
    final oCat = fCat.severity >= hCat.severity ? fCat : hCat;
    return OgttEvaluation(
      stop: null,
      fasting: fCat,
      twoHour: hCat,
      overall: oCat,
      late: minutesAfterDrink != null ? isLate(minutesAfterDrink) : false,
      indicativeOnly: indicative,
    );
  }
}
