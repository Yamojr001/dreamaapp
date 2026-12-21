// Pure Dart — zero Flutter UI imports.

import 'decimal_math.dart';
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
    this.ogttOverall,
  });

  final bool diagnosed;
  final bool emergencySymptoms;
  final int? ageYears;
  final String? sex;
  final bool? pregnantNow;
  final int? heightCm;
  final Object? weightKg;
  final Object? waistCm;
  final String? familyHistory;
  final String? priorHighGlucose;
  final int? systolic;
  final int? diastolic;
  final bool? onBpMedication;
  final String? activityBand;
  final bool? femaleHistory;
  final String? cardioHistory; // Collect-only: never scored
  final Object? glucoseValue;
  final GlucoseUnitType? glucoseUnit;
  final bool? fasted8h;
  final Object? hba1cPercent;
  final DateTime? labDate;
  final bool? readingContextIssue;
  final String? readingSource; // Accepted and ignored by engine
  final List<String> classicSymptoms;
  final List<String> supportingSymptoms;
  final bool? suddenOnset;
  final String? ogttOverall;

  int? glucoseMgdl() {
    if (glucoseValue == null || glucoseUnit == null) return null;
    return GlucoseUnit.toMgdl(glucoseValue!, glucoseUnit!);
  }

  int? hba1cTenths() {
    if (hba1cPercent == null) return null;
    return DecimalMath.hba1cTenths(hba1cPercent!);
  }

  bool glucoseUncertain() {
    if (glucoseValue == null) return false;
    return (fasted8h != true) || (readingContextIssue == true);
  }

  factory ScreeningInput.fromJson(Map<String, dynamic> json) {
    final labDateRaw = json['lab_date'] as String?;
    DateTime? parsedLabDate;
    if (labDateRaw != null) {
      final parts = labDateRaw.split('-').map(int.parse).toList();
      parsedLabDate = DateTime.utc(parts[0], parts[1], parts[2]);
    }
    return ScreeningInput(
      diagnosed: json['diagnosed'] == true,
      emergencySymptoms: json['emergency_symptoms'] == true,
      ageYears: (json['age_years'] as num?)?.toInt(),
      sex: json['sex'] as String?,
      pregnantNow: json['pregnant_now'] as bool?,
      heightCm: json['height_cm'] != null ? DecimalMath.roundHalfUpScaled(json['height_cm'] as Object, 0) : null,
      weightKg: json['weight_kg'] as Object?,
      waistCm: json['waist_cm'] as Object?,
      familyHistory: json['family_history'] as String?,
      priorHighGlucose: json['prior_high_glucose'] as String?,
      systolic: (json['systolic'] as num?)?.toInt(),
      diastolic: (json['diastolic'] as num?)?.toInt(),
      onBpMedication: json['on_bp_medication'] as bool?,
      activityBand: json['activity_band'] as String?,
      femaleHistory: json['female_history'] as bool?,
      cardioHistory: json['cardio_history'] as String?,
      glucoseValue: json['glucose_value'] as Object?,
      glucoseUnit: GlucoseUnit.parseUnit(json['glucose_unit'] as String?),
      fasted8h: json['fasted_8h'] as bool?,
      hba1cPercent: json['hba1c_percent'] as Object?,
      labDate: parsedLabDate,
      readingContextIssue: json['reading_context_issue'] as bool?,
      readingSource: json['reading_source'] as String?,
      classicSymptoms: ((json['classic_symptoms'] as List?) ?? const []).cast<String>(),
      supportingSymptoms: ((json['supporting_symptoms'] as List?) ?? const []).cast<String>(),
      suddenOnset: json['sudden_onset'] as bool?,
      ogttOverall: json['ogtt_overall'] as String?,
    );
  }

  /// Serialize using exact Build Guide Section 3 / OpenAPI keys (excluding null optional fields).
  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{
      'diagnosed': diagnosed,
      'emergency_symptoms': emergencySymptoms,
      'classic_symptoms': classicSymptoms,
      'supporting_symptoms': supportingSymptoms,
    };
    if (ageYears != null) map['age_years'] = ageYears;
    if (sex != null) map['sex'] = sex;
    if (pregnantNow != null) map['pregnant_now'] = pregnantNow;
    if (heightCm != null) map['height_cm'] = heightCm;
    if (weightKg != null) map['weight_kg'] = weightKg;
    if (waistCm != null) map['waist_cm'] = waistCm;
    if (familyHistory != null) map['family_history'] = familyHistory;
    if (priorHighGlucose != null) map['prior_high_glucose'] = priorHighGlucose;
    if (systolic != null) map['systolic'] = systolic;
    if (diastolic != null) map['diastolic'] = diastolic;
    if (onBpMedication != null) map['on_bp_medication'] = onBpMedication;
    if (activityBand != null) map['activity_band'] = activityBand;
    if (femaleHistory != null) map['female_history'] = femaleHistory;
    if (cardioHistory != null) map['cardio_history'] = cardioHistory;
    if (glucoseValue != null) map['glucose_value'] = glucoseValue;
    if (glucoseUnit != null) {
      map['glucose_unit'] = glucoseUnit == GlucoseUnitType.mmol ? 'mmol' : 'mgdl';
    }
    if (fasted8h != null) map['fasted_8h'] = fasted8h;
    if (hba1cPercent != null) map['hba1c_percent'] = hba1cPercent;
    if (labDate != null) {
      final y = labDate!.year.toString().padLeft(4, '0');
      final m = labDate!.month.toString().padLeft(2, '0');
      final d = labDate!.day.toString().padLeft(2, '0');
      map['lab_date'] = '$y-$m-$d';
    }
    if (readingContextIssue != null) map['reading_context_issue'] = readingContextIssue;
    if (readingSource != null) map['reading_source'] = readingSource;
    if (suddenOnset != null) map['sudden_onset'] = suddenOnset;
    if (ogttOverall != null) map['ogtt_overall'] = ogttOverall;
    return map;
  }
}

class ScreeningResult {
  const ScreeningResult({
    required this.kind,
    required this.engineVersion,
    required this.source,
    this.alertType,
    this.reason,
    this.score,
    this.tierIndex,
    this.tierName,
    this.confidence,
    this.reasons = const [],
    this.nextStepKey,
  });

  final String kind; // 'result' | 'alert' | 'monitoring' | 'referral'
  final String? alertType;
  final String? reason; // 'pregnancy' for referral
  final int? score; // integer 0..100
  final int? tierIndex; // 0..3
  final String? tierName;
  final String? confidence;
  final List<String> reasons;
  final String? nextStepKey;
  final String engineVersion;
  final String source;

  factory ScreeningResult.monitoring(String version, {String source = 'device'}) =>
      ScreeningResult(kind: 'monitoring', engineVersion: version, source: source);

  factory ScreeningResult.alert(String type, String version, {String source = 'device'}) =>
      ScreeningResult(kind: 'alert', alertType: type, engineVersion: version, source: source);

  factory ScreeningResult.referral(String reason, String nextStepKey, String version, {String source = 'device'}) =>
      ScreeningResult(
        kind: 'referral',
        reason: reason,
        nextStepKey: nextStepKey,
        engineVersion: version,
        source: source,
      );

  factory ScreeningResult.fromApiJson(Map<String, dynamic> json) {
    final tierName = json['tier'] as String?;
    final tierIndex = switch (tierName) {
      'Low' => 0,
      'Moderate' => 1,
      'High' => 2,
      'Very High' => 3,
      _ => (json['tier_index'] as num?)?.toInt(),
    };
    return ScreeningResult(
      kind: (json['kind'] as String?) ?? 'result',
      alertType: json['alert_type'] as String?,
      reason: json['reason'] as String?,
      score: (json['score'] as num?)?.toInt(),
      tierIndex: tierIndex,
      tierName: tierName,
      confidence: json['confidence'] as String?,
      reasons: ((json['reasons'] as List?) ?? const []).map((e) => e.toString()).toList(),
      nextStepKey: json['next_step_key'] as String?,
      engineVersion: (json['engine_version'] as String?) ?? 'drid-2.0.0',
      source: (json['source'] as String?) ?? 'server',
    );
  }

  Map<String, dynamic> toApiJson() => {
        'kind': kind,
        'alert_type': alertType,
        'reason': reason,
        'score': score,
        'tier': tierName,
        'tier_index': tierIndex,
        'confidence': confidence,
        'reasons': reasons,
        'next_step_key': nextStepKey,
        'engine_version': engineVersion,
        'source': source,
      };
}
