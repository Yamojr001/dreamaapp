import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/dreama_theme.dart';
import '../changes/change_survey_screen.dart';
import '../changes/my_changes_screen.dart';
import '../changes/share_with_doctor_screen.dart';
import '../monitoring/monitoring_home_screen.dart';
import '../ogtt/ogtt_history_screen.dart';
import '../reminders/checkup_schedule_sheet.dart';
import '../screening/screening_result_screen.dart';
import '../shared/app_providers.dart';
import '../shared/dreama_widgets.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({
    super.key,
    required this.onStartScreening,
    required this.onOpenOgtt,
    this.onOpenOgttHistory,
  });

  final VoidCallback onStartScreening;
  final VoidCallback onOpenOgtt;
  final VoidCallback? onOpenOgttHistory;

  String _formatWallTime(DateTime dt) {
    final local = dt.toLocal();
    return '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    if (session.monitoringMode) {
      return const MonitoringHomeScreen();
    }

    final s = ref.watch(stringsProvider);
    final latest = session.latestScreening;
    final activeOgtt = session.activeOgtt;

    return RefreshIndicator(
      onRefresh: () => ref.read(sessionProvider.notifier).syncPendingAndRefresh(),
      child: ListView(
        padding: const EdgeInsets.all(DreamaSpacing.s2xl),
        children: [
          if (session.user != null && session.user!.displayName.isNotEmpty) ...[
            Text(
              s.pinWelcomeBack(session.user!.displayName),
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: DreamaColors.duskIndigo),
            ),
            const SizedBox(height: 2),
          ],
          Text(
            s.homeGreeting,
            style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w600, color: DreamaColors.ink),
          ),
          const SizedBox(height: DreamaSpacing.lg),
          if (session.pendingChangeEvent != null) ...[
            Container(
              key: const Key('home_pending_change_banner'),
              padding: const EdgeInsets.all(DreamaSpacing.md),
              decoration: BoxDecoration(
                color: DreamaColors.duskIndigoTint,
                border: Border.all(color: DreamaColors.duskIndigo),
                borderRadius: BorderRadius.circular(DreamaRadius.standard),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    s.pendingCheckinTitle,
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: DreamaColors.ink),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    s.pendingCheckinBody,
                    style: const TextStyle(fontSize: 13, color: DreamaColors.mutedText),
                  ),
                  const SizedBox(height: DreamaSpacing.sm),
                  FilledButton(
                    key: const Key('home_open_change_survey_button'),
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => ChangeSurveyScreen(event: session.pendingChangeEvent!),
                        ),
                      );
                    },
                    child: Text(s.popupFillSurveyCta),
                  ),
                ],
              ),
            ),
            const SizedBox(height: DreamaSpacing.md),
          ],
          if (session.isRulesStale) ...[
            DreamaInfoNotice(message: s.staleRulesWarning, icon: Icons.update_sharp),
            const SizedBox(height: DreamaSpacing.md),
          ],
          if (session.pendingSyncCount > 0) ...[
            Container(
              key: const Key('home_pending_sync_banner'),
              padding: const EdgeInsets.all(DreamaSpacing.md),
              decoration: BoxDecoration(
                color: DreamaColors.duskIndigoTint,
                border: Border.all(color: DreamaColors.duskIndigo),
                borderRadius: BorderRadius.circular(DreamaRadius.standard),
              ),
              child: Row(
                children: [
                  const Icon(Icons.cloud_upload_sharp, size: 20, color: DreamaColors.duskIndigo),
                  const SizedBox(width: DreamaSpacing.sm),
                  Expanded(
                    child: Text(
                      s.pendingSyncBanner(session.pendingSyncCount),
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: DreamaColors.ink),
                    ),
                  ),
                  TextButton(
                    key: const Key('home_sync_now_button'),
                    onPressed: session.syncing
                        ? null
                        : () => ref.read(sessionProvider.notifier).syncPendingAndRefresh(),
                    child: Text(session.syncing ? s.syncingLabel : s.syncNowCta),
                  ),
                ],
              ),
            ),
            const SizedBox(height: DreamaSpacing.md),
          ],
          for (final mismatch in session.activeMismatches) ...[
            Container(
              key: Key('home_mismatch_banner_${mismatch.clientUuid}'),
              padding: const EdgeInsets.all(DreamaSpacing.md),
              decoration: BoxDecoration(
                color: DreamaColors.riskModerateTint,
                border: Border.all(color: DreamaColors.riskModerate),
                borderRadius: BorderRadius.circular(DreamaRadius.standard),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    mismatch.previousTier != null && mismatch.result.tierName != null
                        ? '${s.syncChangedNotice} (${s.tierLabel(mismatch.previousTier!)} → ${s.tierLabel(mismatch.result.tierName!)})'
                        : s.syncChangedNotice,
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: DreamaColors.ink),
                  ),
                  const SizedBox(height: DreamaSpacing.xs),
                  TextButton(
                    onPressed: () {
                      if (mismatch.clientUuid != null) {
                        ref.read(sessionProvider.notifier).dismissMismatch(mismatch.clientUuid!);
                      }
                    },
                    child: Text(s.dismissCta),
                  ),
                ],
              ),
            ),
            const SizedBox(height: DreamaSpacing.md),
          ],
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
                          if (latest.result.source == 'device') ...[
                            const SizedBox(height: DreamaSpacing.xs),
                            Text(
                              s.provisionalBanner,
                              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: DreamaColors.duskIndigo),
                            ),
                          ],
                          const SizedBox(height: DreamaSpacing.md),
                          if (latest.result.score != null)
                            Text(
                              '${s.scoreOf100(latest.result.score!)} · ${s.confidenceLabel(latest.result.confidence)}',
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
                                  provisionalMismatch: latest.provisionalMismatch,
                                  previousTier: latest.previousTier,
                                ),
                              ),
                            );
                          },
                          child: Text(s.viewFullResultCta),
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
                    activeOgtt != null && activeOgtt.dueAt != null
                        ? s.activeOgttDue(_formatWallTime(activeOgtt.dueAt!))
                        : s.ogttCardBody,
                    style: const TextStyle(fontSize: 14, color: DreamaColors.mutedText, height: 1.45),
                  ),
                  const SizedBox(height: DreamaSpacing.md),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          key: const Key('home_open_ogtt_button'),
                          onPressed: onOpenOgtt,
                          child: Text(activeOgtt != null ? s.resumeOgttCta : s.startOgttCta),
                        ),
                      ),
                      const SizedBox(width: DreamaSpacing.sm),
                      Expanded(
                        child: OutlinedButton(
                          key: const Key('home_ogtt_history_button'),
                          onPressed: onOpenOgttHistory ??
                              () {
                                Navigator.of(context).push(
                                  MaterialPageRoute<void>(builder: (_) => const OgttHistoryScreen()),
                                );
                              },
                          child: Text(s.ogttHistoryTitle),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: DreamaSpacing.lg),
          // Checkup schedule card (Daily, Weekly, Monthly, or Custom 1..30 Days/Weeks/Months)
          Card(
            key: const Key('home_checkup_schedule_card'),
            child: Padding(
              padding: const EdgeInsets.all(DreamaSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.event_repeat_sharp, size: 20, color: DreamaColors.duskIndigo),
                      const SizedBox(width: DreamaSpacing.sm),
                      Expanded(
                        child: Text(
                          s.scheduleTitle,
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: DreamaColors.ink),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: DreamaSpacing.xs),
                  Text(
                    session.checkupSchedule.enabled && session.checkupSchedule.nextDueAt != null
                        ? '${s.scheduleSummaryLabel(session.checkupSchedule.intervalValue, session.checkupSchedule.intervalUnit.name)} · ${formatShortDateTime(session.checkupSchedule.nextDueAt!)}'
                        : s.scheduleOffLabel,
                    key: const Key('home_checkup_schedule_summary'),
                    style: const TextStyle(fontSize: 14, color: DreamaColors.mutedText, height: 1.45),
                  ),
                  const SizedBox(height: DreamaSpacing.md),
                  OutlinedButton(
                    key: const Key('home_edit_schedule_button'),
                    onPressed: () => showCheckupScheduleSheet(context, ref),
                    child: Text(session.checkupSchedule.enabled ? s.scheduleEditCta : s.scheduleSetCta),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: DreamaSpacing.lg),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  key: const Key('home_something_changed_button'),
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const MyChangesScreen(openLogFormOnStart: true),
                      ),
                    );
                  },
                  child: Text(s.somethingChangedCta),
                ),
              ),
              const SizedBox(width: DreamaSpacing.sm),
              Expanded(
                child: OutlinedButton(
                  key: const Key('home_share_doctor_button'),
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const ShareWithDoctorScreen(),
                      ),
                    );
                  },
                  child: Text(s.shareDoctorTitle),
                ),
              ),
            ],
          ),
          const SizedBox(height: DreamaSpacing.sm),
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
