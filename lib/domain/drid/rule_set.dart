// Pure Dart — ZERO package:flutter imports allowed in lib/domain/drid/.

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
  final double max;
  final String name;
  final String nextStepKey;
}

class RuleSet {
  const RuleSet({
    required this.version,
    required this.weights,
    required this.tiers,
    required this.lowAlertMgdl,
    required this.highAlertMgdl,
    required this.diagnosticFastingMgdl,
    required this.diagnosticHba1cPercent,
    required this.diagnosticMinTier,
    required this.labMaxAgeDays,
    required this.mediumMinAnsweredItems,
    required this.classicSymptomsCatalog,
    required this.suddenOnsetMinClassic,
    required this.suddenOnsetTier,
    required this.suddenOnsetNextStepKey,
    required this.subscoreSpecs,
    required this.ogttInterpreter,
  });

  final String version;
  final Map<String, double> weights;
  final List<TierRule> tiers;
  final double lowAlertMgdl;
  final double highAlertMgdl;
  final double diagnosticFastingMgdl;
  final double diagnosticHba1cPercent;
  final int diagnosticMinTier;
  final int labMaxAgeDays;
  final int mediumMinAnsweredItems;
  final Set<String> classicSymptomsCatalog;
  final int suddenOnsetMinClassic;
  final int suddenOnsetTier;
  final String suddenOnsetNextStepKey;
  final Map<String, dynamic> subscoreSpecs;
  final OgttInterpreter ogttInterpreter;

  factory RuleSet.fromJson(Map<String, dynamic> json) {
    final weightsRaw = json['weights'] as Map<String, dynamic>;
    final weights = weightsRaw.map((k, v) => MapEntry(k, (v as num).toDouble()));
    final tiersList = (json['tiers'] as List).asMap().entries.map((entry) {
      final m = entry.value as Map<String, dynamic>;
      return TierRule(
        tier: (m['tier'] as num?)?.toInt() ?? entry.key,
        max: (m['max'] as num).toDouble(),
        name: m['name'] as String,
        nextStepKey: (m['next_step_key'] as String?) ?? '',
      );
    }).toList();

    final alerts = json['alerts'] as Map<String, dynamic>;
    final diag = (json['diagnostic_override'] as Map<String, dynamic>?) ?? const {};
    final conf = (json['confidence'] as Map<String, dynamic>?) ?? const {};
    final sudden = (json['sudden_onset'] as Map<String, dynamic>?) ?? const {};

    return RuleSet(
      version: json['version'] as String,
      weights: weights,
      tiers: tiersList,
      lowAlertMgdl: (alerts['low_mgdl'] as num).toDouble(),
      highAlertMgdl: (alerts['high_mgdl'] as num).toDouble(),
      diagnosticFastingMgdl: (diag['fasting_glucose_mgdl'] as num?)?.toDouble() ?? 126.0,
      diagnosticHba1cPercent: (diag['hba1c_percent'] as num?)?.toDouble() ?? 6.5,
      diagnosticMinTier: (diag['min_tier'] as num?)?.toInt() ?? 2,
      labMaxAgeDays: (json['lab_max_age_days'] as num?)?.toInt() ?? 90,
      mediumMinAnsweredItems: (conf['medium_min_answered_items'] as num?)?.toInt() ?? 5,
      classicSymptomsCatalog: ((json['classic_symptoms'] as List?) ?? const ['urination', 'thirst', 'weight_loss', 'hunger'])
          .cast<String>()
          .toSet(),
      suddenOnsetMinClassic: (sudden['min_classic'] as num?)?.toInt() ?? 2,
      suddenOnsetTier: (sudden['tier'] as num?)?.toInt() ?? 3,
      suddenOnsetNextStepKey: (sudden['next_step_key'] as String?) ?? 'see_doctor_24_48h',
      subscoreSpecs: (json['subscores'] as Map<String, dynamic>?) ?? const {},
      ogttInterpreter: OgttInterpreter.fromRulesMap(json['ogtt'] as Map<String, dynamic>),
    );
  }

  /// Evaluates sub-scores purely from the rules JSON table.
  /// Never reads collect-only fields (cardio_history, state, lga).
  Map<String, double?> subscores(ScreeningInput input) {
    final result = <String, double?>{};
    for (final entry in subscoreSpecs.entries) {
      final key = entry.key;
      final spec = entry.value;
      if (spec is! Map<String, dynamic>) continue;
      if (spec['status'] == 'PENDING_DRID_V2_SPEC') continue;

      if (key == 'prior_high_glucose' && spec['type'] == 'enum') {
        final map = spec['map'] as Map<String, dynamic>;
        final raw = input.priorHighGlucose;
        result[key] = raw != null && map.containsKey(raw) ? (map[raw] as num?)?.toDouble() : null;
      } else if (spec['type'] == 'enum') {
        final map = spec['map'] as Map<String, dynamic>;
        final raw = _enumValueFor(key, input);
        result[key] = raw != null && map.containsKey(raw) ? (map[raw] as num?)?.toDouble() : null;
      } else if (spec['type'] == 'bands') {
        final numeric = _numericValueFor(key, input);
        result[key] = numeric == null ? null : _evalBands(numeric, spec['bands'] as List);
      }
    }
    return result;
  }

  String? _enumValueFor(String key, ScreeningInput input) {
    switch (key) {
      case 'family':
        return input.familyHistory;
      case 'activity':
        return input.activityBand;
      case 'female_hx':
        if (input.sex != 'female' || input.femaleHistory == null) return null;
        return input.femaleHistory! ? 'yes' : 'no';
      default:
        return null;
    }
  }

  double? _numericValueFor(String key, ScreeningInput input) {
    switch (key) {
      case 'age':
        return input.ageYears?.toDouble();
      case 'glucose':
        return input.readingUncertain() ? null : input.glucoseMgdl();
      default:
        return null;
    }
  }

  double? _evalBands(double value, List bands) {
    for (final raw in bands) {
      final band = raw as Map<String, dynamic>;
      final minVal = (band['min'] as num?)?.toDouble();
      final maxVal = (band['max'] as num?)?.toDouble();
      final geMin = minVal == null || value >= minVal;
      final leMax = maxVal == null || value <= maxVal;
      if (geMin && leMax) return (band['score'] as num).toDouble();
    }
    return null;
  }

  int tierFor(double score) {
    for (final t in tiers) {
      if (score <= t.max) return t.tier;
    }
    return tiers.last.tier;
  }

  TierRule tierRule(int tierIndex) {
    return tiers.firstWhere((t) => t.tier == tierIndex, orElse: () => tiers.last);
  }

  List<String> reasonsFor(Map<String, double> answered) {
    final out = <String>[];
    for (final entry in answered.entries) {
      final spec = subscoreSpecs[entry.key];
      if (spec is Map<String, dynamic>) {
        final threshold = (spec['reason_threshold'] as num?)?.toDouble() ?? 0.5;
        final reasonKey = spec['reason_key'] as String?;
        if (reasonKey != null && entry.value >= threshold) {
          out.add(reasonKey);
        }
      }
    }
    return out;
  }
}
