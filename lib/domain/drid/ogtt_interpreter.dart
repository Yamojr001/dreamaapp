// Pure Dart — ZERO package:flutter imports allowed in lib/domain/drid/.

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
    required this.fasting,
    required this.twoHour,
    required this.overall,
    required this.late,
    required this.indicativeOnly,
    required this.baselineStopAlert,
  });

  final OgttCategory fasting;
  final OgttCategory? twoHour;
  final OgttCategory? overall;
  final bool late;
  final bool indicativeOnly;
  final String? baselineStopAlert; // 'hypoglycemia' | 'severe_hyperglycemia' | null
}

class OgttInterpreter {
  const OgttInterpreter({
    this.fastingPrediabetes = 100.0,
    this.fastingDiabetes = 126.0,
    this.twoHourPrediabetes = 140.0,
    this.twoHourDiabetes = 200.0,
    this.lateThresholdMinutes = 10,
    this.baselineStopLow = 70.0,
    this.baselineStopHigh = 250.0,
  });

  final double fastingPrediabetes;
  final double fastingDiabetes;
  final double twoHourPrediabetes;
  final double twoHourDiabetes;
  final int lateThresholdMinutes;
  final double baselineStopLow;
  final double baselineStopHigh;

  factory OgttInterpreter.fromRulesMap(Map<String, dynamic> ogtt) {
    final fasting = (ogtt['fasting'] as List).map((e) => (e as num).toDouble()).toList();
    final twoHour = (ogtt['two_hour'] as List).map((e) => (e as num).toDouble()).toList();
    return OgttInterpreter(
      fastingPrediabetes: fasting[0],
      fastingDiabetes: fasting[1],
      twoHourPrediabetes: twoHour[0],
      twoHourDiabetes: twoHour[1],
      lateThresholdMinutes: (ogtt['late_minutes'] as num).toInt(),
      baselineStopLow: (ogtt['baseline_stop_low_mgdl'] as num?)?.toDouble() ?? 70.0,
      baselineStopHigh: (ogtt['baseline_stop_high_mgdl'] as num?)?.toDouble() ?? 250.0,
    );
  }

  String? baselineStopAlert(double fastingMgdl) {
    if (fastingMgdl < baselineStopLow) return 'hypoglycemia';
    if (fastingMgdl > baselineStopHigh) return 'severe_hyperglycemia';
    return null;
  }

  OgttCategory fasting(double mgdl) {
    if (mgdl >= fastingDiabetes) return OgttCategory.diabetes;
    if (mgdl >= fastingPrediabetes) return OgttCategory.prediabetes;
    return OgttCategory.normal;
  }

  OgttCategory twoHour(double mgdl) {
    if (mgdl >= twoHourDiabetes) return OgttCategory.diabetes;
    if (mgdl >= twoHourPrediabetes) return OgttCategory.prediabetes;
    return OgttCategory.normal;
  }

  OgttCategory overall(double fastingMgdl, double twoHourMgdl) {
    final a = fasting(fastingMgdl);
    final b = twoHour(twoHourMgdl);
    return a.severity >= b.severity ? a : b;
  }

  bool isLate(int elapsedMinutes) {
    return elapsedMinutes > (120 + lateThresholdMinutes);
  }

  OgttEvaluation evaluate({
    required double fastingMgdl,
    double? twoHourMgdl,
    int? elapsedMinutes,
    String? baselineSource,
    String? secondSource,
  }) {
    final fCat = fasting(fastingMgdl);
    final stop = baselineStopAlert(fastingMgdl);
    final indicative = baselineSource == 'meter' || secondSource == 'meter';
    if (stop != null || twoHourMgdl == null) {
      return OgttEvaluation(
        fasting: fCat,
        twoHour: null,
        overall: null,
        late: false,
        indicativeOnly: indicative,
        baselineStopAlert: stop,
      );
    }
    final tCat = twoHour(twoHourMgdl);
    final oCat = fCat.severity >= tCat.severity ? fCat : tCat;
    return OgttEvaluation(
      fasting: fCat,
      twoHour: tCat,
      overall: oCat,
      late: elapsedMinutes != null ? isLate(elapsedMinutes) : false,
      indicativeOnly: indicative,
      baselineStopAlert: null,
    );
  }
}
