import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/dreama_theme.dart';
import '../shared/app_providers.dart';
import '../shared/dreama_widgets.dart';
import 'log_blood_sugar_screen.dart';

class MonitoringHomeScreen extends ConsumerWidget {
  const MonitoringHomeScreen({super.key});

  String _formatDateTime(DateTime dt) {
    final local = dt.toLocal();
    final y = local.year.toString().padLeft(4, '0');
    final m = local.month.toString().padLeft(2, '0');
    final d = local.day.toString().padLeft(2, '0');
    final hh = local.hour.toString().padLeft(2, '0');
    final mm = local.minute.toString().padLeft(2, '0');
    return '$y-$m-$d · $hh:$mm';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);
    final session = ref.watch(sessionProvider);
    final latest = session.latestGlucoseLog;

    return RefreshIndicator(
      onRefresh: () => ref.read(sessionProvider.notifier).refreshGlucoseLogs(),
      child: ListView(
        padding: const EdgeInsets.all(DreamaSpacing.s2xl),
        children: [
          Text(
            s.monitoringTitle,
            style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w600, color: DreamaColors.ink),
          ),
          const SizedBox(height: DreamaSpacing.lg),
          if (session.logsError != null) ...[
            DreamaErrorBanner(
              message: session.logsError!,
              onRetry: () => ref.read(sessionProvider.notifier).refreshGlucoseLogs(),
              retryLabel: s.retryCta,
            ),
            const SizedBox(height: DreamaSpacing.lg),
          ],
          Card(
            child: Padding(
              padding: const EdgeInsets.all(DreamaSpacing.lg),
              child: latest == null
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'No blood sugar readings yet',
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: DreamaColors.ink),
                        ),
                        const SizedBox(height: DreamaSpacing.xs),
                        const Text(
                          'Logging your readings helps you and your clinician spot low or high trends early.',
                          style: TextStyle(fontSize: 14, color: DreamaColors.mutedText, height: 1.45),
                        ),
                        const SizedBox(height: DreamaSpacing.lg),
                        FilledButton(
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(builder: (_) => const LogBloodSugarScreen()),
                          ),
                          child: Text(s.logBloodSugarCta),
                        ),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              s.glucoseContextLabel(latest.context),
                              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: DreamaColors.mutedText),
                            ),
                            DreamaGlucoseStatusBadge(flagged: latest.flagged, strings: s),
                          ],
                        ),
                        const SizedBox(height: DreamaSpacing.md),
                        Text(
                          '${latest.mmolDisplay} mmol/L',
                          style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w600, color: DreamaColors.ink),
                        ),
                        Text(
                          '${latest.mgdlDisplay} mg/dL · ${_formatDateTime(latest.loggedAt)}',
                          style: const TextStyle(fontSize: 14, color: DreamaColors.mutedText),
                        ),
                        const SizedBox(height: DreamaSpacing.lg),
                        FilledButton(
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(builder: (_) => const LogBloodSugarScreen()),
                          ),
                          child: Text(s.logBloodSugarCta),
                        ),
                      ],
                    ),
            ),
          ),
          if (session.glucoseLogs.isNotEmpty) ...[
            const SizedBox(height: DreamaSpacing.s2xl),
            Text(
              s.recentReadingsTitle,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: DreamaColors.ink),
            ),
            const SizedBox(height: DreamaSpacing.md),
            Card(
              child: Column(
                children: [
                  for (var i = 0; i < session.glucoseLogs.length; i++) ...[
                    if (i > 0) const Divider(height: 1),
                    Padding(
                      padding: const EdgeInsets.all(DreamaSpacing.lg),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${session.glucoseLogs[i].mmolDisplay} mmol/L (${session.glucoseLogs[i].mgdlDisplay} mg/dL)',
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                    color: DreamaColors.ink,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${s.glucoseContextLabel(session.glucoseLogs[i].context)} · ${_formatDateTime(session.glucoseLogs[i].loggedAt)}',
                                  style: const TextStyle(fontSize: 13, color: DreamaColors.mutedText),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: DreamaSpacing.sm),
                          DreamaGlucoseStatusBadge(
                            flagged: session.glucoseLogs[i].flagged,
                            strings: s,
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
          const SizedBox(height: DreamaSpacing.xl),
          OutlinedButton(
            onPressed: () => ref.read(sessionProvider.notifier).setMonitoringMode(false),
            child: Text(s.switchToScreening),
          ),
          const SizedBox(height: DreamaSpacing.lg),
          DreamaDisclaimerText(s.disclaimer),
        ],
      ),
    );
  }
}
