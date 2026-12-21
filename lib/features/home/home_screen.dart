import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/dreama_theme.dart';
import '../monitoring/monitoring_home_screen.dart';
import '../screening/screening_result_screen.dart';
import '../shared/app_providers.dart';
import '../shared/dreama_widgets.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({
    super.key,
    required this.onStartScreening,
  });

  final VoidCallback onStartScreening;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    if (session.monitoringMode) {
      return const MonitoringHomeScreen();
    }

    final s = ref.watch(stringsProvider);
    final latest = session.latestScreening;

    return RefreshIndicator(
      onRefresh: () => ref.read(sessionProvider.notifier).refreshScreenings(),
      child: ListView(
        padding: const EdgeInsets.all(DreamaSpacing.s2xl),
        children: [
          Text(
            s.homeGreeting,
            style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w600, color: DreamaColors.ink),
          ),
          const SizedBox(height: DreamaSpacing.lg),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(DreamaSpacing.lg),
              child: latest == null
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          s.historyEmptyTitle,
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: DreamaColors.ink),
                        ),
                        const SizedBox(height: DreamaSpacing.xs),
                        Text(
                          s.historyEmptyBody,
                          style: const TextStyle(fontSize: 15, color: DreamaColors.mutedText, height: 1.45),
                        ),
                        const SizedBox(height: DreamaSpacing.lg),
                        FilledButton(
                          onPressed: onStartScreening,
                          child: Text(s.startScreeningCta),
                        ),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (latest.result.kind == 'result' && latest.result.tierName != null) ...[
                          DreamaRiskBadge(tierName: latest.result.tierName!),
                          const SizedBox(height: DreamaSpacing.md),
                          if (latest.result.score != null)
                            Text(
                              'Score ${latest.result.score} of 100 · ${s.confidenceLabel(latest.result.confidence)}',
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: DreamaColors.mutedText,
                              ),
                            ),
                          const SizedBox(height: DreamaSpacing.sm),
                          Text(
                            s.nextStepCopy(latest.result.nextStepKey),
                            style: const TextStyle(fontSize: 15, color: DreamaColors.ink, height: 1.45),
                          ),
                        ] else if (latest.result.kind == 'referral') ...[
                          Text(
                            s.pregnancyHeading,
                            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: DreamaColors.ink),
                          ),
                          const SizedBox(height: DreamaSpacing.xs),
                          Text(
                            s.nextStepCopy('speak_to_clinic_pregnancy'),
                            style: const TextStyle(fontSize: 15, color: DreamaColors.mutedText, height: 1.45),
                          ),
                        ] else ...[
                          Text(
                            'Latest record: ${latest.result.kind}',
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: DreamaColors.ink),
                          ),
                        ],
                        const SizedBox(height: DreamaSpacing.lg),
                        FilledButton(
                          onPressed: onStartScreening,
                          child: Text(s.repeatScreeningCta),
                        ),
                        const SizedBox(height: DreamaSpacing.sm),
                        OutlinedButton(
                          onPressed: () {
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => ScreeningResultScreen(
                                  result: latest.result,
                                  referenceId: latest.referenceId,
                                ),
                              ),
                            );
                          },
                          child: const Text('View full result'),
                        ),
                      ],
                    ),
            ),
          ),
          const SizedBox(height: DreamaSpacing.lg),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(DreamaSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.timer_sharp, size: 20, color: DreamaColors.duskIndigo),
                      const SizedBox(width: DreamaSpacing.sm),
                      Expanded(
                        child: Text(
                          s.ogttCardTitle,
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: DreamaColors.ink),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: DreamaSpacing.xs),
                  Text(
                    s.ogttCardBody,
                    style: const TextStyle(fontSize: 14, color: DreamaColors.mutedText, height: 1.45),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: DreamaSpacing.lg),
          OutlinedButton(
            onPressed: () => ref.read(sessionProvider.notifier).setMonitoringMode(true),
            child: Text(s.switchToMonitoring),
          ),
          const SizedBox(height: DreamaSpacing.lg),
          DreamaDisclaimerText(s.disclaimer),
        ],
      ),
    );
  }
}
