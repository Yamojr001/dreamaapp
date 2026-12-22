// Pure Dart — zero Flutter UI imports.

import 'decimal_math.dart';
import 'ogtt_interpreter.dart';
import 'screening_models.dart';

class TierRule {
  const TierRule({
    required this.tier,
    required this.max,
    required this.name,
    required this.nextStepKey,
  });

  final int tier;
  final int max;
  final String name;
  final String nextStepKey;
}

class RuleSet {
  const RuleSet({
    required this.version,
    required this.weights,
    required this.tiers,
    required this.severeLowAlertMgdl,
    required this.lowAlertMgdl,
    required this.highAlertMgdl,
    required this.diagnosticFastingMgdl,
    required this.diagnosticHba1cTenths,
    required this.diagnosticOgttOverall,
    required this.diagnosticMinTier,
    required this.fastingElevatedMgdl,
    required this.fastingElevatedMinTier,
    required this.ogttImpairedOverall,
    required this.ogttImpairedMinTier,
    required this.randomWithSymptomsMgdl,
    required this.randomWithSymptomsMinTier,
    required this.randomSuddenOnsetTier,
    required this.labMaxAgeDays,
    required this.highConfMinAnswered,
    required this.mediumConfMinAnswered,
    required this.mediumConfWithLabMinAnswered,
    required this.classicSymptomsCatalog,
    required this.suddenOnsetMinClassic,
    required this.suddenOnsetTier,
    required this.suddenOnsetNextStepKey,
    required this.subscoresS10,
    required this.ogttInterpreter,
  });

  final String version;
  final Map<String, int> weights;
  final List<TierRule> tiers;
  final int severeLowAlertMgdl;
  final int lowAlertMgdl;
  final int highAlertMgdl;
  final int diagnosticFastingMgdl;
  final int diagnosticHba1cTenths;
  final String diagnosticOgttOverall;
  final int diagnosticMinTier;
  final int fastingElevatedMgdl;
  final int fastingElevatedMinTier;
  final String ogttImpairedOverall;
  final int ogttImpairedMinTier;
  final int randomWithSymptomsMgdl;
  final int randomWithSymptomsMinTier;
  final int randomSuddenOnsetTier;
  final int labMaxAgeDays;
  final int highConfMinAnswered;
  final int mediumConfMinAnswered;
  final int mediumConfWithLabMinAnswered;
  final Set<String> classicSymptomsCatalog;
  final int suddenOnsetMinClassic;
  final int suddenOnsetTier;
  final String suddenOnsetNextStepKey;
  final Map<String, dynamic> subscoresS10;
  final OgttInterpreter ogttInterpreter;

  factory RuleSet.fromJson(Map<String, dynamic> json) {
    final weightsRaw = json['weights'] as Map<String, dynamic>;
    final weights = weightsRaw.map((k, v) => MapEntry(k, (v as num).toInt()));
    final tiersList = (json['tiers'] as List).asMap().entries.map((entry) {
      final m = entry.value as Map<String, dynamic>;
      return TierRule(
        tier: (m['tier'] as num?)?.toInt() ?? entry.key,
        max: (m['max'] as num).toInt(),
        name: m['name'] as String,
        nextStepKey: (m['next_step_key'] as String?) ?? '',
      );
    }).toList();

    final alerts = json['alerts'] as Map<String, dynamic>;
    final diag = (json['diagnostic_override'] as Map<String, dynamic>?) ?? const {};
    final gOv = (json['glucose_overrides'] as Map<String, dynamic>?) ?? const {};
    final conf = (json['confidence'] as Map<String, dynamic>?) ?? const {};
    final sudden = (json['sudden_onset'] as Map<String, dynamic>?) ?? const {};

    return RuleSet(
      version: json['version'] as String,
      weights: weights,
      tiers: tiersList,
      severeLowAlertMgdl: (alerts['severe_low_mgdl'] as num?)?.toInt() ?? 54,
      lowAlertMgdl: (alerts['low_mgdl'] as num).toInt(),
      highAlertMgdl: (alerts['high_mgdl'] as num).toInt(),
      diagnosticFastingMgdl: (diag['fasting_glucose_mgdl'] as num?)?.toInt() ?? 126,
      diagnosticHba1cTenths: (diag['hba1c_tenths'] as num?)?.toInt() ?? 65,
      diagnosticOgttOverall: (diag['ogtt_overall'] as String?) ?? 'diabetes',
      diagnosticMinTier: (diag['min_tier'] as num?)?.toInt() ?? 2,
      fastingElevatedMgdl: (gOv['fasting_elevated_mgdl'] as num?)?.toInt() ?? 100,
      fastingElevatedMinTier: (gOv['fasting_elevated_min_tier'] as num?)?.toInt() ?? 1,
      ogttImpairedOverall: (gOv['ogtt_impaired_overall'] as String?) ?? 'prediabetes',
      ogttImpairedMinTier: (gOv['ogtt_impaired_min_tier'] as num?)?.toInt() ?? 1,
      randomWithSymptomsMgdl: (gOv['random_with_symptoms_mgdl'] as num?)?.toInt() ?? 200,
      randomWithSymptomsMinTier: (gOv['random_with_symptoms_min_tier'] as num?)?.toInt() ?? 2,
      randomSuddenOnsetTier: (gOv['random_sudden_onset_tier'] as num?)?.toInt() ?? 3,
      labMaxAgeDays: (json['lab_max_age_days'] as num?)?.toInt() ?? 90,
      highConfMinAnswered: (conf['high_min_answered'] as num?)?.toInt() ?? 5,
      mediumConfMinAnswered: (conf['medium_min_answered'] as num?)?.toInt() ?? 5,
      mediumConfWithLabMinAnswered: (conf['medium_with_lab_min_answered'] as num?)?.toInt() ?? 3,
      classicSymptomsCatalog: ((json['classic_symptoms'] as List?) ?? const ['urination', 'thirst', 'weight_loss', 'hunger'])
          .cast<String>()
          .toSet(),
      suddenOnsetMinClassic: (sudden['min_classic'] as num?)?.toInt() ?? 2,
      suddenOnsetTier: (sudden['tier'] as num?)?.toInt() ?? 3,
      suddenOnsetNextStepKey: (sudden['next_step_key'] as String?) ?? 'see_doctor_24_48h',
      subscoresS10: (json['subscores_s10'] as Map<String, dynamic>?) ?? const {},
      ogttInterpreter: OgttInterpreter.fromRulesMap(json['ogtt'] as Map<String, dynamic>),
    );
  }

  /// Sub-scores in integer tenths (0, 3, 5, 7, 10) or null. Matches drid_reference.py exactly.
  Map<String, int?> subscores(ScreeningInput input) {
    final cfg = subscoresS10;
    final s = <String, int?>{};

    // 1. Glucose
    final cand = <int>[];
    final gMg = input.glucoseMgdl();
    if (gMg != null) {
      cand.add(_evalThresholds(gMg, (cfg['glucose'] as Map)['fasting_mgdl'] as List));
    }
    final a1c10 = input.hba1cTenths();
    if (a1c10 != null) {
      cand.add(_evalThresholds(a1c10, (cfg['glucose'] as Map)['hba1c_tenths'] as List));
    }
    s['glucose'] = cand.isEmpty ? null : cand.reduce((a, b) => a > b ? a : b);

    // 2. Body
    final body = <int>[];
    if (input.heightCm != null && input.weightKg != null) {
      final b = DecimalMath.bmiTenths(input.weightKg!, input.heightCm!);
      body.add(_evalThresholds(b, (cfg['body'] as Map)['bmi_tenths'] as List));
    }
    if (input.waistCm != null) {
      final wCfg = (cfg['body'] as Map)['waist_cm'] as Map;
      final thr = input.sex == 'male' ? (wCfg['male_gte'] as num).toInt() : (wCfg['female_gte'] as num).toInt();
      final wRounded = DecimalMath.roundHalfUpScaled(input.waistCm!, 0);
      body.add(wRounded >= thr ? (wCfg['high_s10'] as num).toInt() : (wCfg['low_s10'] as num).toInt());
    }
    s['body'] = body.isEmpty ? null : body.reduce((a, b) => a > b ? a : b);

    // 3. Family
    s['family'] = _evalEnum(input.familyHistory, cfg['family'] as Map);

    // 4. Age
    s['age'] = input.ageYears != null ? _evalThresholds(input.ageYears!, cfg['age'] as List) : null;

    // 5. Blood pressure
    final bpCfg = cfg['bp'] as Map;
    if (input.onBpMedication == true) {
      s['bp'] = (bpCfg['on_medication_s10'] as num).toInt();
    } else if (input.systolic != null && input.diastolic != null) {
      if (input.systolic! >= (bpCfg['high_systolic_gte'] as num).toInt() ||
          input.diastolic! >= (bpCfg['high_diastolic_gte'] as num).toInt()) {
        s['bp'] = (bpCfg['high_s10'] as num).toInt();
      } else if (input.systolic! >= (bpCfg['elevated_systolic_gte'] as num).toInt()) {
        s['bp'] = (bpCfg['elevated_s10'] as num).toInt();
      } else {
        s['bp'] = (bpCfg['normal_s10'] as num).toInt();
      }
    } else {
      s['bp'] = null;
    }

    // 6. Activity
    s['activity'] = _evalEnum(input.activityBand, cfg['activity'] as Map);

    // 7. Female history
    if (input.sex == 'female' && input.femaleHistory != null) {
      final fMap = cfg['female_hx'] as Map;
      s['female_hx'] = (fMap[input.femaleHistory! ? 'yes' : 'no'] as num).toInt();
    } else {
      s['female_hx'] = null;
    }

    // 8. Prior high glucose
    s['prior_high_glucose'] = _evalEnum(input.priorHighGlucose, cfg['prior_high_glucose'] as Map);

    return s;
  }

  int tierFor(int score) {
    for (final t in tiers) {
      if (score <= t.max) return t.tier;
    }
    return tiers.last.tier;
  }

  TierRule tierRule(int tierIndex) {
    return tiers.firstWhere((t) => t.tier == tierIndex, orElse: () => tiers.last);
  }

  int _evalThresholds(int value, List bands) {
    for (final raw in bands) {
      final band = raw as Map;
      if (band.containsKey('lt') && value < (band['lt'] as num).toInt()) {
        return (band['s10'] as num).toInt();
      }
      if (band.containsKey('gte') && value >= (band['gte'] as num).toInt()) {
        return (band['s10'] as num).toInt();
      }
    }
    return ((bands.last as Map)['s10'] as num).toInt();
  }

  int? _evalEnum(String? val, Map map) {
    if (val == null || !map.containsKey(val) || map[val] == null) return null;
    return (map[val] as num).toInt();
  }
}
