// Pure Dart — zero Flutter UI imports.

import 'decimal_math.dart';
import 'glucose_unit.dart';
import 'rule_set.dart';
import 'screening_models.dart';

class ScoringEngine {
  const ScoringEngine(this.rules);

  final RuleSet rules;

  /// Evaluates only the immediate clinical safety gates (Steps 1-4):
  /// monitoring mode, emergency alert, glucose alerts (<70 / >250), and pregnancy referral.
  /// Returns null when the user should proceed through the full risk questionnaire.
  ScreeningResult? checkImmediateGate(
    ScreeningInput input, {
    String source = 'device',
  }) {
    final v = rules.version;
    if (input.diagnosed) {
      return ScreeningResult.monitoring(v, source: source);
    }
    if (input.emergencySymptoms) {
      return ScreeningResult.alert('emergency', v, source: source);
    }
    final gMg = input.glucoseMgdl();
    if (gMg != null) {
      if (gMg < rules.severeLowAlertMgdl) {
        return ScreeningResult.alert('severe_hypoglycemia', v, source: source);
      }
      if (gMg < rules.lowAlertMgdl) {
        return ScreeningResult.alert('hypoglycemia', v, source: source);
      }
      if (gMg > rules.highAlertMgdl) {
        return ScreeningResult.alert('severe_hyperglycemia', v, source: source);
      }
    }
    if (input.pregnantNow == true) {
      return ScreeningResult.referral('pregnancy', 'speak_to_clinic_pregnancy', v, source: source);
    }
    return null;
  }

  /// Evaluates only glucose safety alerts (<70 / >250 mg/dL) from the locked rules.
  ScreeningResult? checkGlucoseAlert(
    Object value,
    GlucoseUnitType unit, {
    String source = 'device',
  }) {
    final input = ScreeningInput(
      diagnosed: false,
      emergencySymptoms: false,
      glucoseValue: value,
      glucoseUnit: unit,
    );
    return checkImmediateGate(input, source: source);
  }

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

    // 3. Glucose alerts (whole rounded mg/dL, before pregnancy referral)
    final gMg = input.glucoseMgdl();
    if (gMg != null) {
      if (gMg < rules.severeLowAlertMgdl) {
        return ScreeningResult.alert('severe_hypoglycemia', v, source: source);
      }
      if (gMg < rules.lowAlertMgdl) {
        return ScreeningResult.alert('hypoglycemia', v, source: source);
      }
      if (gMg > rules.highAlertMgdl) {
        return ScreeningResult.alert('severe_hyperglycemia', v, source: source);
      }
    }

    // 4. Pregnancy referral (no score)
    if (input.pregnantNow == true) {
      return ScreeningResult.referral('pregnancy', 'speak_to_clinic_pregnancy', v, source: source);
    }

    // 5. Pure-integer weighted score over answered items only
    final subs = rules.subscores(input);
    final answered = <String, int>{};
    subs.forEach((k, val) {
      if (val != null) answered[k] = val;
    });

    var totalWeight = 0;
    var weightedSum = 0;
    answered.forEach((key, s10) {
      final w = rules.weights[key] ?? 0;
      totalWeight += w;
      weightedSum += w * s10;
    });

    final int? score = totalWeight > 0 ? DecimalMath.weightedScore(weightedSum, totalWeight) : null;
    var tier = score == null ? 0 : rules.tierFor(score);
    final reasons = <String>[];

    // 6. ADA Glucose & Diagnostic overrides (final tier = higher of DRID tier and override tier)
    final uncertain = input.glucoseUncertain();
    final a1c10 = input.hba1cTenths();
    final c = input.classicSymptoms
        .where((s) => rules.classicSymptomsCatalog.contains(s))
        .toSet()
        .length;
    final k = input.supportingSymptoms.toSet().length;
    final hasAnySymptoms = c >= 1 || k >= 1;
    String? overrideNextStep;

    final inDiagnostic = (gMg != null && gMg >= rules.diagnosticFastingMgdl && !uncertain) ||
        (a1c10 != null && a1c10 >= rules.diagnosticHba1cTenths) ||
        (input.ogttOverall == rules.diagnosticOgttOverall);
    final randomHighSymptoms = gMg != null &&
        gMg >= rules.randomWithSymptomsMgdl &&
        input.fasted8h != true &&
        hasAnySymptoms;
    final inPrediabetes =
        (gMg != null && gMg >= rules.fastingElevatedMgdl && gMg < rules.diagnosticFastingMgdl && !uncertain) ||
            (input.ogttOverall == rules.ogttImpairedOverall);

    if (inDiagnostic) {
      if (tier < rules.diagnosticMinTier) tier = rules.diagnosticMinTier;
      reasons.add('diagnostic_range');
    } else if (randomHighSymptoms) {
      if (tier < rules.randomWithSymptomsMinTier) tier = rules.randomWithSymptomsMinTier;
      reasons.add('random_high_with_symptoms');
      if (input.suddenOnset == true) {
        tier = rules.randomSuddenOnsetTier;
        reasons.add('sudden_onset');
        overrideNextStep = rules.suddenOnsetNextStepKey;
      }
    } else if (inPrediabetes) {
      if (tier < rules.fastingElevatedMinTier) tier = rules.fastingElevatedMinTier;
      reasons.add('prediabetes_range');
    }

    // 7. Symptom escalation
    if (!randomHighSymptoms) {
      if (c >= 2) {
        if (tier < 2) tier = 2;
        reasons.add('classic_symptoms');
        if (input.suddenOnset == true && c >= rules.suddenOnsetMinClassic) {
          tier = rules.suddenOnsetTier;
          reasons.add('sudden_onset');
          overrideNextStep = rules.suddenOnsetNextStepKey;
        }
      } else if (c == 1 || k >= 2) {
        tier = (tier + 1).clamp(0, 3);
        reasons.add('symptoms');
      }
    }

    // 8. Confidence
    var labOk = false;
    if (input.labDate != null && (gMg != null || a1c10 != null)) {
      final todayUtc = DateTime.utc(today.year, today.month, today.day);
      final labUtc = DateTime.utc(input.labDate!.year, input.labDate!.month, input.labDate!.day);
      final days = todayUtc.difference(labUtc).inDays;
      final valueOk = a1c10 != null || (gMg != null && !uncertain);
      labOk = days >= 0 && days <= rules.labMaxAgeDays && valueOk;
    }

    final n = answered.length;
    final confidence = (labOk && n >= rules.highConfMinAnswered)
        ? 'High'
        : ((n >= rules.mediumConfMinAnswered || (labOk && n >= rules.mediumConfWithLabMinAnswered))
            ? 'Medium'
            : 'Low');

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
}
