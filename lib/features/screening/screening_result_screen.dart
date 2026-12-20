import 'package:flutter/material.dart';
import '../../core/theme/dreama_theme.dart';
import '../../domain/drid/screening_models.dart';

/// Mandatory icon + label risk badge (never color alone).
class DreamaRiskBadge extends StatelessWidget {
  const DreamaRiskBadge({super.key, required this.tierName});

  final String tierName;

  @override
  Widget build(BuildContext context) {
    final (bg, fg, icon, label) = switch (tierName) {
      'Low' => (DreamaColors.riskLow, DreamaColors.onRiskLow, Icons.check_circle_sharp, 'Low risk'),
      'Moderate' => (DreamaColors.riskModerate, DreamaColors.onRiskModerate, Icons.info_sharp, 'Moderate risk'),
      'High' => (DreamaColors.riskHigh, DreamaColors.onRiskHigh, Icons.warning_sharp, 'High risk'),
      'Very High' => (DreamaColors.riskVeryHigh, DreamaColors.onRiskVeryHigh, Icons.priority_high_sharp, 'Very high risk'),
      _ => (DreamaColors.emergencyAlert, DreamaColors.onEmergencyAlert, Icons.emergency_sharp, 'Emergency alert'),
    };

    return Semantics(
      label: label,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(DreamaRadius.standard),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 18, color: fg),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(color: fg, fontSize: 14, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }
}

/// Result / Alert / Pregnancy Referral display screen (built first per Build Guide Section 9).
/// Contains ZERO scoring logic — displays only a pre-computed [ScreeningResult].
class ScreeningResultScreen extends StatelessWidget {
  const ScreeningResultScreen({
    super.key,
    required this.result,
    this.onPrimaryAction,
    this.onSecondaryAction,
  });

  final ScreeningResult result;
  final VoidCallback? onPrimaryAction;
  final VoidCallback? onSecondaryAction;

  @override
  Widget build(BuildContext context) {
    if (result.kind == 'alert') {
      return _buildAlertScreen(context);
    }
    if (result.kind == 'referral' && result.referralType == 'pregnancy') {
      return _buildPregnancyReferral(context);
    }
    return _buildScoredResult(context);
  }

  Widget _buildAlertScreen(BuildContext context) {
    final (title, body, primaryLabel) = switch (result.alertType) {
      'hypoglycemia' => (
          'Take fast sugar now.',
          'Your blood sugar is too low. Take 3 to 4 glucose tablets, half a glass of sweet juice, or 1 tablespoon of honey, then recheck in 15 minutes.',
          'I took sugar — recheck in 15 min',
        ),
      'severe_hyperglycemia' => (
          'Get medical help today.',
          'Your blood sugar is dangerously high. Drink water if you can and go to the nearest clinic or hospital.',
          'Find the nearest hospital',
        ),
      _ => (
          'Get medical help now.',
          'Your answers can be signs of a serious problem. Go to the nearest hospital.',
          'Find the nearest hospital',
        ),
    };

    return Scaffold(
      backgroundColor: DreamaColors.emergencyAlert,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(DreamaSpacing.s2xl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Spacer(),
              const Icon(Icons.warning_sharp, size: 56, color: DreamaColors.onEmergencyAlert),
              const SizedBox(height: DreamaSpacing.s2xl),
              Text(
                title,
                style: const TextStyle(
                  color: DreamaColors.onEmergencyAlert,
                  fontSize: 32,
                  fontWeight: FontWeight.w600,
                  height: 1.2,
                ),
              ),
              const SizedBox(height: DreamaSpacing.md),
              Text(
                body,
                style: const TextStyle(
                  color: DreamaColors.onEmergencyAlert,
                  fontSize: 18,
                  height: 1.5,
                ),
              ),
              const Spacer(),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: DreamaColors.surface,
                  foregroundColor: DreamaColors.emergencyAlert,
                ),
                onPressed: onPrimaryAction ?? () {},
                child: Text(primaryLabel),
              ),
              const SizedBox(height: DreamaSpacing.md),
              TextButton(
                style: TextButton.styleFrom(
                  minimumSize: const Size(double.infinity, 48),
                  foregroundColor: DreamaColors.onEmergencyAlert,
                ),
                onPressed: onSecondaryAction ?? () {},
                child: const Text(
                  'Call emergency services (112)',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, decoration: TextDecoration.underline),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPregnancyReferral(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Pregnancy care')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(DreamaSpacing.s2xl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: DreamaColors.duskIndigoTint,
                  borderRadius: BorderRadius.circular(DreamaRadius.standard),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.medical_services_sharp, size: 18, color: DreamaColors.duskIndigo),
                    SizedBox(width: 6),
                    Text('Pregnancy care', style: TextStyle(color: DreamaColors.ink, fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
              const SizedBox(height: DreamaSpacing.lg),
              const Text(
                'Speak to a clinic about diabetes screening',
                style: TextStyle(fontSize: 28, fontWeight: FontWeight.w600, color: DreamaColors.ink, height: 1.25),
              ),
              const SizedBox(height: DreamaSpacing.md),
              const Text(
                'Standard diabetes risk scores are not designed for pregnancy. An antenatal nurse or doctor can arrange the right blood sugar check for you and your baby.',
                style: TextStyle(fontSize: 16, color: DreamaColors.ink, height: 1.5),
              ),
              const Spacer(),
              FilledButton(
                onPressed: onPrimaryAction ?? () {},
                child: const Text('Find an antenatal clinic'),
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

  Widget _buildScoredResult(BuildContext context) {
    final isProvisional = result.source == 'device';
    final tier = result.tierName ?? 'Low';
    final scoreLabel = result.score != null ? 'Score ${result.score!.round()} of 100' : 'Score unavailable';

    return Scaffold(
      appBar: AppBar(title: const Text('Your result')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(DreamaSpacing.s2xl),
          children: [
            if (isProvisional) ...[
              Container(
                padding: const EdgeInsets.all(DreamaSpacing.md),
                decoration: BoxDecoration(
                  color: DreamaColors.duskIndigoTint,
                  border: Border.all(color: DreamaColors.duskIndigo),
                  borderRadius: BorderRadius.circular(DreamaRadius.standard),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.cloud_off_sharp, size: 20, color: DreamaColors.duskIndigo),
                    SizedBox(width: DreamaSpacing.sm),
                    Expanded(
                      child: Text(
                        'Estimated, will be checked when you are online.',
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: DreamaColors.ink),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: DreamaSpacing.lg),
            ],
            Align(
              alignment: Alignment.centerLeft,
              child: DreamaRiskBadge(tierName: tier),
            ),
            const SizedBox(height: DreamaSpacing.lg),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(DreamaSpacing.lg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('What to do next', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: DreamaColors.ink)),
                    const SizedBox(height: DreamaSpacing.sm),
                    Text(
                      _nextStepCopy(result.nextStepKey),
                      style: const TextStyle(fontSize: 16, color: DreamaColors.ink, height: 1.5),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: DreamaSpacing.lg),
            Text(
              '$scoreLabel. Confidence: ${result.confidence ?? 'Low'}.',
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: DreamaColors.mutedText),
            ),
            const SizedBox(height: DreamaSpacing.s2xl),
            FilledButton(
              onPressed: onPrimaryAction ?? () {},
              child: const Text('Save result'),
            ),
            const SizedBox(height: DreamaSpacing.md),
            OutlinedButton(
              onPressed: onSecondaryAction ?? () {},
              child: const Text('Share with my doctor'),
            ),
            const SizedBox(height: DreamaSpacing.lg),
            const Text(
              'This is a screening aid and does not diagnose diabetes.',
              style: TextStyle(fontSize: 14, color: DreamaColors.mutedText),
            ),
          ],
        ),
      ),
    );
  }

  String _nextStepCopy(String? key) => switch (key) {
        'see_doctor_24_48h' => 'See a doctor within 24 to 48 hours for a fasting blood glucose or HbA1c test.',
        'see_doctor_1_2w' => 'See a doctor within 1 to 2 weeks for an HbA1c or fasting blood glucose test.',
        'clinic_check_next_visit' => 'Ask a nurse or doctor for a blood sugar check at your next visit, and repeat in 6 months.',
        _ => 'Screen again in 12 months, or sooner if you notice symptoms.',
      };
}
