import 'dart:convert';
import 'dart:io';

import 'package:dreama_app/domain/drid/glucose_unit.dart';
import 'package:dreama_app/domain/drid/ogtt_interpreter.dart';
import 'package:dreama_app/domain/drid/rule_set.dart';
import 'package:dreama_app/domain/drid/scoring_engine.dart';
import 'package:dreama_app/domain/drid/screening_models.dart';
import 'package:flutter_test/flutter_test.dart';

String _contractsPath(String relative) {
  final envRoot = Platform.environment['DREAMA_CONTRACTS_DIR'];
  final root = envRoot ?? '../dreama-contracts';
  return '$root/$relative';
}

Map<String, dynamic> _loadJson(String relative) {
  final file = File(_contractsPath(relative));
  if (!file.existsSync()) {
    throw StateError('Missing dreama-contracts file: ${file.absolute.path}');
  }
  return jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
}

void main() {
  late RuleSet rules;
  late ScoringEngine engine;
  late OgttInterpreter ogtt;

  setUpAll(() {
    rules = RuleSet.fromJson(_loadJson('rules/drid-2.0.0.json'));
    engine = ScoringEngine(rules);
    ogtt = rules.ogttInterpreter;
  });

  group('Golden: GlucoseUnit', () {
    final suite = _loadJson('fixtures/units/glucose_units.json');
    for (final raw in suite['cases'] as List) {
      final c = raw as Map<String, dynamic>;
      test(c['name'] as String, () {
        final val = (c['value'] as num).toDouble();
        final detected = GlucoseUnit.detect(val).name;
        expect(detected, equals(c['expect_detect']));

        final unit = GlucoseUnit.parseUnit(c['unit'] as String)!;
        final mgdl = GlucoseUnit.toMgdl(val, unit);
        expect(mgdl, closeTo((c['expect_mgdl'] as num).toDouble(), 0.0001));
        expect(GlucoseUnit.plausible(mgdl), equals(c['expect_plausible']));
      });
    }
  });

  group('Golden: OgttInterpreter', () {
    final suite = _loadJson('fixtures/ogtt/ogtt_cases.json');
    for (final raw in suite['cases'] as List) {
      final c = raw as Map<String, dynamic>;
      final exp = c['expect'] as Map<String, dynamic>;
      test(c['name'] as String, () {
        final res = ogtt.evaluate(
          fastingMgdl: (c['fasting_mgdl'] as num).toDouble(),
          twoHourMgdl: (c['two_hour_mgdl'] as num?)?.toDouble(),
          elapsedMinutes: (c['elapsed_minutes'] as num?)?.toInt(),
          baselineSource: c['baseline_source'] as String?,
          secondSource: c['second_source'] as String?,
        );
        expect(res.fasting.wireValue, equals(exp['fasting']));
        expect(res.twoHour?.wireValue, equals(exp['two_hour']));
        expect(res.overall?.wireValue, equals(exp['overall']));
        expect(res.late, equals(exp['late']));
        expect(res.indicativeOnly, equals(exp['indicative_only']));
        expect(res.baselineStopAlert, equals(exp['baseline_stop']));
      });
    }
  });

  for (final fixturePath in [
    'fixtures/screening/gates_and_alerts.json',
    'fixtures/screening/overrides_and_symptoms.json',
  ]) {
    group('Golden: $fixturePath', () {
      final suite = _loadJson(fixturePath);
      final today = DateTime.parse(suite['today'] as String);
      for (final raw in suite['cases'] as List) {
        final c = raw as Map<String, dynamic>;
        final exp = c['expect'] as Map<String, dynamic>;
        test(c['name'] as String, () {
          final input = ScreeningInput.fromJson(c['input'] as Map<String, dynamic>);
          final res = engine.evaluate(input, today);

          expect(res.kind, equals(exp['kind']));
          if (exp.containsKey('alert_type')) expect(res.alertType, equals(exp['alert_type']));
          if (exp.containsKey('referral_type')) expect(res.referralType, equals(exp['referral_type']));
          if (exp.containsKey('tier')) expect(res.tierName, equals(exp['tier']));
          if (exp.containsKey('score')) {
            if (exp['score'] == null) {
              expect(res.score, isNull);
            } else {
              expect(res.score, closeTo((exp['score'] as num).toDouble(), 0.0001));
            }
          }
          if (exp.containsKey('confidence')) expect(res.confidence, equals(exp['confidence']));
          if (exp.containsKey('next_step_key')) expect(res.nextStepKey, equals(exp['next_step_key']));
          for (final r in ((exp['reasons_include'] as List?) ?? const []).cast<String>()) {
            expect(res.reasons, contains(r));
          }
          for (final r in ((exp['reasons_exclude'] as List?) ?? const []).cast<String>()) {
            expect(res.reasons, isNot(contains(r)));
          }
        });
      }
    });
  }
}
