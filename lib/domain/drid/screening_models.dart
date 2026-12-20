// Pure Dart — ZERO package:flutter imports allowed in lib/domain/drid/.

import 'glucose_unit.dart';

class ScreeningInput {
  const ScreeningInput({
    required this.diagnosed,
    required this.emergencySymptoms,
    this.ageYears,
    this.sex,
    this.pregnantNow,
    this.heightCm,
    this.weightKg,
    this.waistCm,
    this.familyHistory,
    this.priorHighGlucose,
    this.systolic,
    this.diastolic,
    this.onBpMedication,
    this.activityBand,
    this.femaleHistory,
    this.cardioHistory,
    this.glucoseValue,
    this.glucoseUnit,
    this.fasted8h,
    this.hba1cPercent,
    this.labDate,
    this.readingContextIssue,
    this.readingSource,
    this.classicSymptoms = const [],
    this.supportingSymptoms = const [],
    this.suddenOnset,
    this.hasDiabetesRangeOgtt = false,
  });

  final bool diagnosed;
  final bool emergencySymptoms;
  final int? ageYears;
  final String? sex; // 'male' | 'female'
  final bool? pregnantNow;
  final double? heightCm;
  final double? weightKg;
  final double? waistCm;
  final String? familyHistory; // parent_or_sibling | other_relative | none | unknown
  final String? priorHighGlucose; // yes | no | not_sure
  final int? systolic;
  final int? diastolic;
  final bool? onBpMedication;
  final String? activityBand; // under_60 | 60_to_149 | 150_plus
  final bool? femaleHistory;
  final String? cardioHistory; // Collect-only: NEVER read by ScoringEngine
  final double? glucoseValue;
  final GlucoseUnitType? glucoseUnit;
  final bool? fasted8h;
  final double? hba1cPercent;
  final DateTime? labDate;
  final bool? readingContextIssue;
  final String? readingSource; // laboratory | meter
  final List<String> classicSymptoms;
  final List<String> supportingSymptoms;
  final bool? suddenOnset;
  final bool hasDiabetesRangeOgtt;

  double? glucoseMgdl() {
    if (glucoseValue == null || glucoseUnit == null) return null;
    return GlucoseUnit.toMgdl(glucoseValue!, glucoseUnit!);
  }

  bool readingUncertain() => readingContextIssue == true;

  bool hasRecentLab(DateTime today, int maxAgeDays) {
    final hasLabVal = glucoseMgdl() != null || hba1cPercent != null;
    if (!hasLabVal || readingUncertain()) return false;
    if (labDate == null) return false;
    final ageDays = today.difference(labDate!).inDays;
    return ageDays >= 0 && ageDays <= maxAgeDays;
  }

  bool inDiagnosticRange({
    double fastingThreshold = 126.0,
    double hba1cThreshold = 6.5,
  }) {
    final g = glucoseMgdl();
    final fastingDiag = g != null && fasted8h == true && g >= fastingThreshold;
    final hba1cDiag = hba1cPercent != null && hba1cPercent! >= hba1cThreshold;
    return fastingDiag || hba1cDiag || hasDiabetesRangeOgtt;
  }

  factory ScreeningInput.fromJson(Map<String, dynamic> json) {
    return ScreeningInput(
      diagnosed: json['diagnosed'] == true,
      emergencySymptoms: json['emergency_symptoms'] == true,
      ageYears: (json['age_years'] as num?)?.toInt(),
      sex: json['sex'] as String?,
      pregnantNow: json['pregnant_now'] as bool?,
      heightCm: (json['height_cm'] as num?)?.toDouble(),
      weightKg: (json['weight_kg'] as num?)?.toDouble(),
      waistCm: (json['waist_cm'] as num?)?.toDouble(),
      familyHistory: json['family_history'] as String?,
      priorHighGlucose: json['prior_high_glucose'] as String?,
      systolic: (json['systolic'] as num?)?.toInt(),
      diastolic: (json['diastolic'] as num?)?.toInt(),
      onBpMedication: json['on_bp_medication'] as bool?,
      activityBand: json['activity_band'] as String?,
      femaleHistory: json['female_history'] as bool?,
      cardioHistory: json['cardio_history'] as String?,
      glucoseValue: (json['glucose_value'] as num?)?.toDouble(),
      glucoseUnit: GlucoseUnit.parseUnit(json['glucose_unit'] as String?),
      fasted8h: json['fasted_8h'] as bool?,
      hba1cPercent: (json['hba1c_percent'] as num?)?.toDouble(),
      labDate: json['lab_date'] != null ? DateTime.parse(json['lab_date'] as String) : null,
      readingContextIssue: json['reading_context_issue'] as bool?,
      readingSource: json['reading_source'] as String?,
      classicSymptoms: ((json['classic_symptoms'] as List?) ?? const []).cast<String>(),
      supportingSymptoms: ((json['supporting_symptoms'] as List?) ?? const []).cast<String>(),
      suddenOnset: json['sudden_onset'] as bool?,
      hasDiabetesRangeOgtt: json['has_diabetes_range_ogtt'] == true,
    );
  }
}

class ScreeningResult {
  const ScreeningResult({
    required this.kind,
    required this.engineVersion,
    required this.source,
    this.alertType,
    this.referralType,
    this.score,
    this.tierIndex,
    this.tierName,
    this.confidence,
    this.reasons = const [],
    this.nextStepKey,
  });

  final String kind; // 'result' | 'alert' | 'monitoring' | 'referral'
  final String? alertType;
  final String? referralType;
  final double? score;
  final int? tierIndex; // 0..3 inside engine
  final String? tierName; // 'Low' | 'Moderate' | 'High' | 'Very High'
  final String? confidence; // 'High' | 'Medium' | 'Low'
  final List<String> reasons;
  final String? nextStepKey;
  final String engineVersion;
  final String source; // 'server' | 'device'

  factory ScreeningResult.monitoring(String version, {String source = 'device'}) =>
      ScreeningResult(kind: 'monitoring', engineVersion: version, source: source);

  factory ScreeningResult.alert(String type, String version, {String source = 'device'}) =>
      ScreeningResult(kind: 'alert', alertType: type, engineVersion: version, source: source);

  factory ScreeningResult.referral(String type, String nextStepKey, String version, {String source = 'device'}) =>
      ScreeningResult(
        kind: 'referral',
        referralType: type,
        nextStepKey: nextStepKey,
        engineVersion: version,
        source: source,
      );
}
