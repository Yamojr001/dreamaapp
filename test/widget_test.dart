import 'package:dreama_app/domain/drid/screening_models.dart';
import 'package:dreama_app/features/screening/screening_result_screen.dart';
import 'package:dreama_app/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('DreamaApp renders Welcome screen with EN/HA and disclaimer', (tester) async {
    await tester.pumpWidget(const DreamaApp());
    expect(find.text('Dreama'), findsOneWidget);
    expect(find.text('Know your diabetes risk in five minutes.'), findsOneWidget);
    expect(find.text('English'), findsOneWidget);
    expect(find.text('Hausa (ɓ, ɗ, ƙ, ƴ)'), findsOneWidget);
    expect(find.text('This is a screening aid and does not diagnose diabetes.'), findsOneWidget);
  });

  testWidgets('ScreeningResultScreen shows provisional banner for offline device results', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: ScreeningResultScreen(
          result: ScreeningResult(
            kind: 'result',
            score: 62.0,
            tierIndex: 2,
            tierName: 'High',
            confidence: 'Medium',
            nextStepKey: 'see_doctor_1_2w',
            engineVersion: 'drid-2.0.0',
            source: 'device',
          ),
        ),
      ),
    );
    expect(find.text('Estimated, will be checked when you are online.'), findsOneWidget);
    expect(find.text('High risk'), findsOneWidget);
    expect(find.byIcon(Icons.warning_sharp), findsOneWidget);
  });

  testWidgets('ScreeningResultScreen renders Emergency alert with 112 call CTA', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: ScreeningResultScreen(
          result: ScreeningResult.alert('emergency', 'drid-2.0.0'),
        ),
      ),
    );
    expect(find.text('Get medical help now.'), findsOneWidget);
    expect(find.text('Call emergency services (112)'), findsOneWidget);
  });

  testWidgets('ScreeningResultScreen renders Pregnancy referral with no score', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: ScreeningResultScreen(
          result: ScreeningResult.referral('pregnancy', 'speak_to_clinic_pregnancy', 'drid-2.0.0'),
        ),
      ),
    );
    expect(find.text('Speak to a clinic about diabetes screening'), findsOneWidget);
    expect(find.textContaining('Score'), findsNothing);
  });
}
