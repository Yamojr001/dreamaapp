// Pure Dart — ZERO package:flutter imports allowed in lib/domain/drid/.

import 'rule_set.dart';
import 'screening_models.dart';

class ScoringEngine {
  const ScoringEngine(this.rules);

  final RuleSet rules;

  ScreeningResult evaluate(
    ScreeningInput input,
    DateTime today, {
    String source = 'device',
  }) {
    final v = rules.version;

    // 1. Monitoring gate
    if (input.diagnosed) {
      return ScreeningResult.monitoring(v, source: source);
    }

    // 2. Emergency gate
    if (input.emergencySymptoms) {
      return ScreeningResult.alert('emergency', v, source: source);
    }

    // 3. Glucose alerts (before pregnancy referral!)
    final g = input.glucoseMgdl();
    if (g != null && g < rules.lowAlertMgdl) {
      return ScreeningResult.alert('hypoglycemia', v, source: source);
    }
    if (g != null && g > rules.highAlertMgdl) {
      return ScreeningResult.alert('severe_hyperglycemia', v, source: source);
    }

    // 4. Pregnancy referral (no score)
    if (input.pregnantNow == true) {
      return ScreeningResult.referral('pregnancy', 'speak_to_clinic_pregnancy', v, source: source);
    }

    // 5. Weighted float score over answered items only
    final subs = rules.subscores(input);
    final answered = <String, double>{};
    subs.forEach((k, val) {
      if (val != null) answered[k] = val;
    });

    double top = 0.0;
    double bottom = 0.0;
    answered.forEach((key, subScore) {
      final w = rules.weights[key] ?? 0.0;
      top += w * subScore;
      bottom += w;
    });

    final double? score = bottom > 0.0 ? (100.0 * top / bottom) : null;
    var tier = score == null ? 0 : rules.tierFor(score);
    final reasons = rules.reasonsFor(answered);

    // 6. Diagnostic override
    final inDiag = input.inDiagnosticRange(
      fastingThreshold: rules.diagnosticFastingMgdl,
      hba1cThreshold: rules.diagnosticHba1cPercent,
    );
    if (inDiag && !input.readingUncertain()) {
      if (tier < rules.diagnosticMinTier) tier = rules.diagnosticMinTier;
      reasons.add('diagnostic_range');
    }

    // 7. Symptom escalation (+ provisional sudden_onset rule)
    final classicCount = input.classicSymptoms
        .where((s) => rules.classicSymptomsCatalog.contains(s))
        .toSet()
        .length;
    String? overrideNextStep;

    if (classicCount >= 2) {
      if (tier < 2) tier = 2;
      reasons.add('classic_symptoms');
      if (input.suddenOnset == true && classicCount >= rules.suddenOnsetMinClassic) {
        tier = rules.suddenOnsetTier;
        reasons.add('sudden_onset');
        overrideNextStep = rules.suddenOnsetNextStepKey;
      }
    } else if (classicCount == 1 || input.supportingSymptoms.length >= 2) {
      tier = (tier + 1).clamp(0, 3);
      reasons.add('symptoms');
    }

    // 8. Confidence
    final confidence = _confidence(input, answered, today);
    final tierRule = rules.tierRule(tier);

    return ScreeningResult(
      kind: 'result',
      score: score,
      tierIndex: tier,
      tierName: tierRule.name,
      confidence: confidence,
      reasons: reasons,
      nextStepKey: overrideNextStep ?? tierRule.nextStepKey,
      engineVersion: v,
      source: source,
    );
  }

  String _confidence(ScreeningInput input, Map<String, double> answered, DateTime today) {
    if (input.hasRecentLab(today, rules.labMaxAgeDays)) return 'High';
    if (answered.length >= rules.mediumMinAnsweredItems) return 'Medium';
    return 'Low';
  }
}
