import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/l10n/dreama_strings.dart';
import '../../core/theme/dreama_theme.dart';
import '../../data/local/checkup_schedule_store.dart';
import '../../domain/drid/screening_models.dart';
import '../reminders/checkup_schedule_sheet.dart';
import '../shared/app_providers.dart';
import '../shared/dreama_widgets.dart';

/// Mandatory icon + label risk badge (never color alone).
class DreamaRiskBadge extends ConsumerWidget {
  const DreamaRiskBadge({super.key, required this.tierName});

  final String tierName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);
    final (bg, fg, icon) = switch (tierName) {
      'Low' => (DreamaColors.riskLow, DreamaColors.onRiskLow, Icons.check_circle_sharp),
      'Moderate' => (DreamaColors.riskModerate, DreamaColors.onRiskModerate, Icons.info_sharp),
      'High' => (DreamaColors.riskHigh, DreamaColors.onRiskHigh, Icons.warning_sharp),
      'Very High' => (DreamaColors.riskVeryHigh, DreamaColors.onRiskVeryHigh, Icons.priority_high_sharp),
      _ => (DreamaColors.emergencyAlert, DreamaColors.onEmergencyAlert, Icons.emergency_sharp),
    };
    final label = s.tierLabel(tierName);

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

/// Flat 4-tier visual Risk Scale bar with explicit active marker and text labels.
class DreamaRiskScaleBar extends StatelessWidget {
  const DreamaRiskScaleBar({
    super.key,
    required this.activeTierName,
    required this.strings,
  });

  final String activeTierName;
  final DreamaStrings strings;

  static const _tiers = [
    ('Low', DreamaColors.riskLow, DreamaColors.riskLowTint),
    ('Moderate', DreamaColors.riskModerate, DreamaColors.riskModerateTint),
    ('High', DreamaColors.riskHigh, DreamaColors.riskHighTint),
    ('Very High', DreamaColors.riskVeryHigh, DreamaColors.riskVeryHighTint),
  ];

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 0; i < _tiers.length; i++) ...[
          if (i > 0) const SizedBox(width: 4),
          Expanded(
            child: _segment(
              tier: _tiers[i].$1,
              color: _tiers[i].$2,
              tint: _tiers[i].$3,
              active: _tiers[i].$1 == activeTierName,
            ),
          ),
        ],
      ],
    );
  }

  Widget _segment({
    required String tier,
    required Color color,
    required Color tint,
    required bool active,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          height: active ? 12 : 8,
          margin: EdgeInsets.only(top: active ? 0 : 2, bottom: active ? 0 : 2),
          decoration: BoxDecoration(
            color: active ? color : tint,
            border: Border.all(color: active ? DreamaColors.ink : DreamaColors.line, width: active ? 1.5 : 1),
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          strings.tierShortLabel(tier),
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 12,
            fontWeight: active ? FontWeight.w700 : FontWeight.w400,
            color: active ? DreamaColors.ink : DreamaColors.mutedText,
          ),
        ),
      ],
    );
  }
}

/// Result / Alert / Pregnancy Referral display screen.
/// Contains ZERO scoring logic — displays only a pre-computed [ScreeningResult].
class ScreeningResultScreen extends ConsumerWidget {
  const ScreeningResultScreen({
    super.key,
    required this.result,
    this.referenceId,
    this.provisionalMismatch = false,
    this.previousTier,
    this.onPrimaryAction,
    this.onSecondaryAction,
  });

  final ScreeningResult result;
  final String? referenceId;
  final bool provisionalMismatch;
  final String? previousTier;
  final VoidCallback? onPrimaryAction;
  final VoidCallback? onSecondaryAction;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);
    if (result.kind == 'alert') {
      return _buildAlertScreen(context, s);
    }
    if (result.kind == 'referral' && result.reason == 'pregnancy') {
      return _buildPregnancyReferral(context, s);
    }
    return _buildScoredResult(context, ref, s);
  }

  Widget _buildAlertScreen(BuildContext context, DreamaStrings s) {
    final (title, body, primaryLabel) = switch (result.alertType) {
      'severe_hypoglycemia' => (s.severeHypoTitle, s.severeHypoBody, s.findHospital),
      'hypoglycemia' => (s.hypoTitle, s.hypoBody, s.hypoConfirmCta),
      'severe_hyperglycemia' => (s.hyperTitle, s.hyperBody, s.findHospital),
      _ => (s.emergencyTitle, s.emergencyBody, s.findHospital),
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
                onPressed: onPrimaryAction ??
                    () {
                      if (Navigator.of(context).canPop()) {
                        Navigator.of(context).pop();
                      }
                    },
                child: Text(primaryLabel),
              ),
              const SizedBox(height: DreamaSpacing.md),
              TextButton(
                style: TextButton.styleFrom(
                  minimumSize: const Size(double.infinity, 48),
                  foregroundColor: DreamaColors.onEmergencyAlert,
                ),
                onPressed: onSecondaryAction ??
                    () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(s.callEmergency)),
                      );
                    },
                child: Text(
                  s.callEmergency,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    decoration: TextDecoration.underline,
                    decorationColor: DreamaColors.onEmergencyAlert,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPregnancyReferral(BuildContext context, DreamaStrings s) {
    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            const DreamaBrandLogo(size: 26, borderRadius: 6),
            const SizedBox(width: DreamaSpacing.sm),
            Expanded(child: Text(s.pregnancyTitle)),
          ],
        ),
      ),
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
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.medical_services_sharp, size: 18, color: DreamaColors.duskIndigo),
                    const SizedBox(width: 6),
                    Text(
                      s.pregnancyTitle,
                      style: const TextStyle(color: DreamaColors.ink, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: DreamaSpacing.lg),
              Text(
                s.pregnancyHeading,
                style: const TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w600,
                  color: DreamaColors.ink,
                  height: 1.25,
                ),
              ),
              const SizedBox(height: DreamaSpacing.md),
              Text(
                s.nextStepCopy('speak_to_clinic_pregnancy'),
                style: const TextStyle(fontSize: 16, color: DreamaColors.ink, height: 1.5),
              ),
              const Spacer(),
              FilledButton(
                onPressed: onPrimaryAction ??
                    () {
                      if (Navigator.of(context).canPop()) {
                        Navigator.of(context).pop();
                      }
                    },
                child: Text(s.findAntenatalCta),
              ),
              const SizedBox(height: DreamaSpacing.md),
              DreamaDisclaimerText(s.disclaimer),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildScoredResult(BuildContext context, WidgetRef ref, DreamaStrings s) {
    final isProvisional = result.source == 'device';
    final tier = result.tierName ?? 'Low';
    final scoreLabel = result.score != null ? 'Score ${result.score} of 100' : 'Score unavailable';

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            const DreamaBrandLogo(size: 26, borderRadius: 6),
            const SizedBox(width: DreamaSpacing.sm),
            const Expanded(child: Text('Your result')),
          ],
        ),
      ),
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
                child: Row(
                  children: [
                    const Icon(Icons.cloud_off_sharp, size: 20, color: DreamaColors.duskIndigo),
                    const SizedBox(width: DreamaSpacing.sm),
                    Expanded(
                      child: Text(
                        s.provisionalBanner,
                        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: DreamaColors.ink),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: DreamaSpacing.lg),
            ],
            if (provisionalMismatch) ...[
              Container(
                key: const Key('result_sync_mismatch_banner'),
                padding: const EdgeInsets.all(DreamaSpacing.md),
                decoration: BoxDecoration(
                  color: DreamaColors.riskModerateTint,
                  border: Border.all(color: DreamaColors.riskModerate),
                  borderRadius: BorderRadius.circular(DreamaRadius.standard),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.sync_problem_sharp, size: 20, color: DreamaColors.ink),
                    const SizedBox(width: DreamaSpacing.sm),
                    Expanded(
                      child: Text(
                        previousTier != null
                            ? '${s.syncChangedNotice} (${s.tierLabel(previousTier!)} → ${s.tierLabel(tier)})'
                            : s.syncChangedNotice,
                        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: DreamaColors.ink),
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
            DreamaRiskScaleBar(activeTierName: tier, strings: s),
            const SizedBox(height: DreamaSpacing.xl),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(DreamaSpacing.lg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s.whatToDoNext,
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: DreamaColors.ink),
                    ),
                    const SizedBox(height: DreamaSpacing.sm),
                    Text(
                      s.nextStepCopy(result.nextStepKey),
                      style: const TextStyle(fontSize: 16, color: DreamaColors.ink, height: 1.5),
                    ),
                  ],
                ),
              ),
            ),
            if (result.reasons.isNotEmpty) ...[
              const SizedBox(height: DreamaSpacing.lg),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(DreamaSpacing.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        s.whyThisResult,
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: DreamaColors.ink),
                      ),
                      const SizedBox(height: DreamaSpacing.md),
                      for (var i = 0; i < result.reasons.length; i++) ...[
                        if (i > 0) const Divider(height: 20),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Padding(
                              padding: EdgeInsets.only(top: 2),
                              child: Icon(Icons.chevron_right_sharp, size: 18, color: DreamaColors.duskIndigo),
                            ),
                            const SizedBox(width: DreamaSpacing.xs),
                            Expanded(
                              child: Text(
                                s.reasonLabel(result.reasons[i]),
                                style: const TextStyle(fontSize: 15, color: DreamaColors.ink, height: 1.4),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: DreamaSpacing.lg),
            Text(
              '$scoreLabel · ${s.confidenceLabel(result.confidence)}',
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: DreamaColors.mutedText),
            ),
            if (referenceId != null) ...[
              const SizedBox(height: DreamaSpacing.xs),
              Text(
                'Reference: $referenceId · ${result.engineVersion}',
                style: const TextStyle(fontSize: 12, color: DreamaColors.mutedText),
              ),
            ],
            const SizedBox(height: DreamaSpacing.s2xl),
            FilledButton(
              onPressed: onPrimaryAction ??
                  () {
                    if (Navigator.of(context).canPop()) {
                      Navigator.of(context).pop();
                    }
                  },
              child: Text(s.saveResultCta),
            ),
            const SizedBox(height: DreamaSpacing.md),
            OutlinedButton(
              onPressed: onSecondaryAction ?? () => _showDoctorSummarySheet(context, s),
              child: Text(s.shareWithDoctorCta),
            ),
            const SizedBox(height: DreamaSpacing.sm),
            OutlinedButton(
              key: const Key('result_schedule_checkup_button'),
              onPressed: () {
                final preset = tier == 'High' || tier == 'Very High'
                    ? CheckupSchedule.fromPreset(
                        CheckupPreset.custom,
                        customValue: 2,
                        customUnit: CheckupUnit.weeks,
                        now: ref.read(clockProvider)(),
                      )
                    : CheckupSchedule.fromPreset(
                        CheckupPreset.monthly,
                        now: ref.read(clockProvider)(),
                      );
                showCheckupScheduleSheet(context, ref, initialOverride: preset);
              },
              child: Text(s.scheduleSetCta),
            ),
            const SizedBox(height: DreamaSpacing.lg),
            DreamaDisclaimerText('${s.disclaimer} ${s.adaCutoffNotice}'),
          ],
        ),
      ),
    );
  }

  void _showDoctorSummarySheet(BuildContext context, DreamaStrings s) {
    final tier = result.tierName ?? 'Low';
    final lines = <String>[
      'Dreama diabetes risk screening summary',
      if (referenceId != null) 'Reference: $referenceId',
      'Risk tier: ${s.tierLabel(tier)}',
      if (result.score != null) 'Score: ${result.score} of 100',
      'Confidence: ${s.confidenceLabel(result.confidence)}',
      if (result.reasons.isNotEmpty)
        'Key factors: ${result.reasons.map(s.reasonLabel).join('; ')}',
      'Recommended next step: ${s.nextStepCopy(result.nextStepKey)}',
      'Engine version: ${result.engineVersion}',
      s.disclaimer,
    ];
    final summaryText = lines.join('\n');

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetCtx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(DreamaSpacing.s2xl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s.shareWithDoctorCta,
                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: DreamaColors.ink),
                ),
                const SizedBox(height: DreamaSpacing.md),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(DreamaSpacing.lg),
                  decoration: BoxDecoration(
                    color: DreamaColors.paper,
                    border: Border.all(color: DreamaColors.line),
                    borderRadius: BorderRadius.circular(DreamaRadius.standard),
                  ),
                  child: SelectableText(
                    summaryText,
                    style: const TextStyle(fontSize: 14, color: DreamaColors.ink, height: 1.5),
                  ),
                ),
                const SizedBox(height: DreamaSpacing.lg),
                FilledButton(
                  onPressed: () {
                    final messenger = ScaffoldMessenger.of(context);
                    Clipboard.setData(ClipboardData(text: summaryText));
                    Navigator.of(sheetCtx).pop();
                    messenger.showSnackBar(
                      const SnackBar(content: Text('Screening summary copied.')),
                    );
                  },
                  child: const Text('Copy summary'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
