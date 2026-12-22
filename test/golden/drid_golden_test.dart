import 'dart:convert';
import 'dart:io';

import 'package:dreama_app/domain/drid/decimal_math.dart';
import 'package:dreama_app/domain/drid/glucose_unit.dart';
import 'package:dreama_app/domain/drid/ogtt_interpreter.dart';
import 'package:dreama_app/domain/drid/rule_set.dart';
import 'package:dreama_app/domain/drid/scoring_engine.dart';
import 'package:dreama_app/domain/drid/screening_models.dart';
import 'package:flutter_test/flutter_test.dart';

const _lockedReasons = {
  'diagnostic_range',
  'prediabetes_range',
  'random_high_with_symptoms',
  'classic_symptoms',
  'sudden_onset',
  'symptoms',
};

Map<String, dynamic> _loadJson(String relative) {
  final root = Platform.environment['DREAMA_CONTRACTS_DIR'] ?? '../dreama-contracts';
  final file = File('$root/$relative');
  if (!file.existsSync()) {
    throw StateError('Missing dreama-contracts file: ${file.absolute.path}');
  }
  return jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
}

DateTime _parseIsoDate(String raw) {
  final p = raw.split('-').map(int.parse).toList();
  return DateTime.utc(p[0], p[1], p[2]);
}

void main() {
  final rules = RuleSet.fromJson(_loadJson('rules/drid-2.0.0.json'));
  final engine = ScoringEngine(rules);
  final OgttInterpreter ogtt = rules.ogttInterpreter;
  final fixtures = _loadJson('fixtures/drid-golden-fixtures.json');

  group('Golden: screening_cases (117)', () {
    for (final raw in fixtures['screening_cases'] as List) {
      final c = raw as Map<String, dynamic>;
      final exp = c['expect'] as Map<String, dynamic>;
      test(c['name'] as String, () {
        final input = ScreeningInput.fromJson(c['input'] as Map<String, dynamic>);
        final res = engine.evaluate(input, _parseIsoDate(c['today'] as String));

        expect(res.kind, equals(exp['kind']));
        if (exp['kind'] == 'alert') {
          expect(res.alertType, equals(exp['alert_type']));
        } else if (exp['kind'] == 'referral') {
          expect(res.reason, equals(exp['reason']));
        } else if (exp['kind'] == 'result') {
          expect(res.score, equals((exp['score'] as num).toInt()));
          expect(res.tierName, equals(exp['tier']));
          expect(res.confidence, equals(exp['confidence']));
          final filtered = res.reasons.where(_lockedReasons.contains).toList();
          expect(filtered, equals((exp['reasons'] as List).cast<String>()));
        }
      });
    }
  });

  group('Golden: ogtt_cases (22)', () {
    for (final raw in fixtures['ogtt_cases'] as List) {
      final c = raw as Map<String, dynamic>;
      final inp = c['input'] as Map<String, dynamic>;
      final exp = c['expect'] as Map<String, dynamic>;
      test(c['name'] as String, () {
        final res = ogtt.evaluateValues(
          baselineValue: inp['baseline_value'] as Object,
          baselineUnit: GlucoseUnit.parseUnit(inp['baseline_unit'] as String)!,
          secondValue: inp['second_value'] as Object?,
          secondUnit: GlucoseUnit.parseUnit(inp['second_unit'] as String?),
          minutesAfterDrink: (inp['minutes_after_drink'] as num?)?.toInt(),
        );
        expect(res.stop, equals(exp['stop']));
        if (exp['stop'] == null) {
          expect(res.fasting?.wireValue, equals(exp['fasting_category']));
          expect(res.twoHour?.wireValue, equals(exp['two_hour_category']));
          expect(res.overall?.wireValue, equals(exp['overall']));
          expect(res.late, equals(exp['late']));
        }
      });
    }
  });

  group('Golden: unit_detect, convert, plausible, bmi (45)', () {
    test('unit_detect_cases (12)', () {
      for (final raw in fixtures['unit_detect_cases'] as List) {
        final c = raw as Map<String, dynamic>;
        expect(GlucoseUnit.detect(c['value'] as num).name, equals(c['expect']));
      }
    });

    test('convert_cases (19)', () {
      for (final raw in fixtures['convert_cases'] as List) {
        final c = raw as Map<String, dynamic>;
        final unit = GlucoseUnit.parseUnit(c['unit'] as String)!;
        expect(GlucoseUnit.toMgdl(c['value'] as Object, unit), equals((c['expect_mgdl'] as num).toInt()));
      }
    });

    test('plausible_cases (4)', () {
      for (final raw in fixtures['plausible_cases'] as List) {
        final c = raw as Map<String, dynamic>;
        expect(GlucoseUnit.plausible((c['mgdl'] as num).toInt()), equals(c['expect']));
      }
    });

    test('bmi_cases (10)', () {
      for (final raw in fixtures['bmi_cases'] as List) {
        final c = raw as Map<String, dynamic>;
        expect(
          DecimalMath.bmiTenths(c['weight_kg'] as Object, (c['height_cm'] as num).toInt()),
          equals((c['expect_bmi_tenths'] as num).toInt()),
        );
      }
    });
  });
}
