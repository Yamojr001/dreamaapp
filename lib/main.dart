import 'package:flutter/material.dart';
import 'core/theme/dreama_theme.dart';
import 'domain/drid/screening_models.dart';
import 'features/screening/screening_result_screen.dart';

void main() {
  runApp(const DreamaApp());
}

class DreamaApp extends StatelessWidget {
  const DreamaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Dreama',
      debugShowCheckedModeBanner: false,
      theme: DreamaTheme.light(),
      home: const DreamaWelcomeScreen(),
    );
  }
}

class DreamaWelcomeScreen extends StatefulWidget {
  const DreamaWelcomeScreen({super.key});

  @override
  State<DreamaWelcomeScreen> createState() => _DreamaWelcomeScreenState();
}

class _DreamaWelcomeScreenState extends State<DreamaWelcomeScreen> {
  String _language = 'en';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(DreamaSpacing.s2xl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.local_hospital_sharp, color: DreamaColors.duskIndigo, size: 28),
                  SizedBox(width: DreamaSpacing.sm),
                  Text('Dreama', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: DreamaColors.ink)),
                ],
              ),
              const SizedBox(height: DreamaSpacing.s3xl),
              const Text(
                'Know your diabetes risk in five minutes.',
                style: TextStyle(fontSize: 32, fontWeight: FontWeight.w600, color: DreamaColors.ink, height: 1.2),
              ),
              const SizedBox(height: DreamaSpacing.s2xl),
              const Text('Choose your language', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: DreamaColors.ink)),
              const SizedBox(height: DreamaSpacing.md),
              _languageOption('en', 'English'),
              const SizedBox(height: DreamaSpacing.sm),
              _languageOption('ha', 'Hausa (ɓ, ɗ, ƙ, ƴ)'),
              const Spacer(),
              FilledButton(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const ScreeningResultScreen(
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
                },
                child: const Text('Start screening'),
              ),
              const SizedBox(height: DreamaSpacing.md),
              const Text(
                'This is a screening aid and does not diagnose diabetes.',
                style: TextStyle(fontSize: 14, color: DreamaColors.mutedText),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _languageOption(String code, String label) {
    final selected = _language == code;
    return InkWell(
      onTap: () => setState(() => _language = code),
      borderRadius: BorderRadius.circular(DreamaRadius.standard),
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: selected ? DreamaColors.duskIndigoTint : DreamaColors.surface,
          border: Border.all(
            color: selected ? DreamaColors.duskIndigo : DreamaColors.borderControl,
            width: selected ? 2 : 1,
          ),
          borderRadius: BorderRadius.circular(DreamaRadius.standard),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: DreamaColors.ink)),
            Icon(
              selected ? Icons.radio_button_checked_sharp : Icons.radio_button_unchecked_sharp,
              color: selected ? DreamaColors.duskIndigo : DreamaColors.mutedText,
            ),
          ],
        ),
      ),
    );
  }
}
