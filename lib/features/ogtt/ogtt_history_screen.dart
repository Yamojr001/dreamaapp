import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/dreama_theme.dart';
import '../../data/models/api_models.dart';
import '../shared/app_providers.dart';
import '../shared/dreama_widgets.dart';
import 'ogtt_flow_screen.dart';

/// Dedicated OGTT History screen displaying all completed, stopped, abandoned,
/// and active 2-hour Oral Glucose Tolerance Tests (offline-first + server sync).
class OgttHistoryScreen extends ConsumerStatefulWidget {
  const OgttHistoryScreen({super.key});

  @override
  ConsumerState<OgttHistoryScreen> createState() => _OgttHistoryScreenState();
}

class _OgttHistoryScreenState extends ConsumerState<OgttHistoryScreen> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() => ref.read(sessionProvider.notifier).refreshOgttState(syncServer: true));
  }

  String _formatDate(DateTime dt) {
    final l = dt.toLocal();
    return '${l.year}-${l.month.toString().padLeft(2, '0')}-${l.day.toString().padLeft(2, '0')}';
  }

  String _formatTime(DateTime dt) {
    final l = dt.toLocal();
    return '${l.hour.toString().padLeft(2, '0')}:${l.minute.toString().padLeft(2, '0')}';
  }

  void _openOgttFlow() {
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const OgttFlowScreen()))
        .then((_) {
      if (mounted) {
        ref.read(sessionProvider.notifier).refreshOgttState(syncServer: true);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(stringsProvider);
    final session = ref.watch(sessionProvider);
    final tests = session.ogttTests;
    final active = session.activeOgtt;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            const DreamaBrandLogo(size: 26, borderRadius: 6),
            const SizedBox(width: DreamaSpacing.sm),
            Expanded(child: Text(s.ogttHistoryTitle)),
          ],
        ),
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () => ref.read(sessionProvider.notifier).refreshOgttState(syncServer: true),
          child: ListView(
            padding: const EdgeInsets.all(DreamaSpacing.s2xl),
            children: [
              Text(
                s.ogttHistorySubtitle,
                style: const TextStyle(fontSize: 14, color: DreamaColors.mutedText, height: 1.45),
              ),
              const SizedBox(height: DreamaSpacing.md),
              if (active != null) ...[
                Container(
                  key: const Key('ogtt_history_active_banner'),
                  padding: const EdgeInsets.all(DreamaSpacing.lg),
                  decoration: BoxDecoration(
                    color: DreamaColors.duskIndigoTint,
                    border: Border.all(color: DreamaColors.duskIndigo),
                    borderRadius: BorderRadius.circular(DreamaRadius.standard),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        s.ogttHistoryActiveTitle,
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: DreamaColors.ink),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        active.dueAt != null
                            ? s.activeOgttDue(_formatTime(active.dueAt!))
                            : s.ogttCardBody,
                        style: const TextStyle(fontSize: 14, color: DreamaColors.ink),
                      ),
                      const SizedBox(height: DreamaSpacing.md),
                      FilledButton(
                        key: const Key('ogtt_history_resume_button'),
                        onPressed: _openOgttFlow,
                        child: Text(s.resumeOgttCta),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: DreamaSpacing.lg),
              ] else ...[
                FilledButton(
                  key: const Key('ogtt_history_start_button'),
                  onPressed: _openOgttFlow,
                  child: Text(s.startOgttCta),
                ),
                const SizedBox(height: DreamaSpacing.lg),
              ],
              if (tests.isEmpty)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(DreamaSpacing.xl),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          s.ogttHistoryEmptyTitle,
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: DreamaColors.ink),
                        ),
                        const SizedBox(height: DreamaSpacing.sm),
                        Text(
                          s.ogttHistoryEmptyBody,
                          style: const TextStyle(fontSize: 14, color: DreamaColors.mutedText, height: 1.45),
                        ),
                      ],
                    ),
                  ),
                )
              else
                for (final rec in tests) ...[
                  _OgttHistoryCard(
                    record: rec,
                    dateLabel: _formatDate(rec.createdAt),
                  ),
                  const SizedBox(height: DreamaSpacing.md),
                ],
              const SizedBox(height: DreamaSpacing.md),
              DreamaDisclaimerText('${s.ogttDisclaimer} ${s.adaCutoffNotice}'),
            ],
          ),
        ),
      ),
    );
  }
}

class _OgttHistoryCard extends ConsumerWidget {
  const _OgttHistoryCard({
    required this.record,
    required this.dateLabel,
  });

  final OgttRecord record;
  final String dateLabel;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);
    final (badgeBg, badgeFg) = switch (record.overallCategory) {
      'diabetes' => (DreamaColors.riskHighTint, DreamaColors.riskHigh),
      'prediabetes' => (DreamaColors.riskModerateTint, DreamaColors.ink),
      'normal' => (DreamaColors.riskLowTint, DreamaColors.riskLow),
      _ => (DreamaColors.surfaceSubtle, DreamaColors.mutedText),
    };

    final overallText = record.overallCategory != null
        ? s.ogttCategoryLabel(record.overallCategory)
        : s.ogttStatusLabel(record.status);

    return Card(
      key: Key('ogtt_history_card_${record.referenceId}'),
      child: Padding(
        padding: const EdgeInsets.all(DreamaSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: badgeBg,
                    border: Border.all(color: badgeFg),
                    borderRadius: BorderRadius.circular(DreamaRadius.standard),
                  ),
                  child: Text(
                    overallText,
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: badgeFg),
                  ),
                ),
                const Spacer(),
                Text(
                  dateLabel,
                  style: const TextStyle(fontSize: 13, color: DreamaColors.mutedText),
                ),
              ],
            ),
            const SizedBox(height: DreamaSpacing.sm),
            Text(
              '${record.referenceId} · ${s.ogttStatusLabel(record.status)}${record.pendingSync ? ' · Pending sync' : ''}',
              style: const TextStyle(fontSize: 12, color: DreamaColors.mutedText),
            ),
            const SizedBox(height: DreamaSpacing.md),
            if (record.baselineMgdl != null)
              _readingRow(
                label: s.ogttFastingRow,
                value: '${record.baselineMgdl} mg/dL',
                category: record.baselineCategory != null ? s.ogttCategoryLabel(record.baselineCategory) : null,
              ),
            if (record.secondMgdl != null) ...[
              const SizedBox(height: 6),
              _readingRow(
                label: s.ogttTwoHourRow,
                value: '${record.secondMgdl} mg/dL',
                category: record.secondCategory != null ? s.ogttCategoryLabel(record.secondCategory) : null,
              ),
            ],
            if (record.stopAlertType != null) ...[
              const SizedBox(height: DreamaSpacing.sm),
              DreamaErrorBanner(message: 'Stopped safely before glucose drink (${record.stopAlertType}).'),
            ],
            if (record.late) ...[
              const SizedBox(height: DreamaSpacing.sm),
              DreamaInfoNotice(message: s.ogttLateNote, icon: Icons.schedule_sharp),
            ],
            if (record.meterSourced) ...[
              const SizedBox(height: DreamaSpacing.sm),
              DreamaInfoNotice(message: s.indicativeOnly, icon: Icons.science_sharp),
            ],
          ],
        ),
      ),
    );
  }

  Widget _readingRow({required String label, required String value, String? category}) {
    return Row(
      children: [
        Expanded(
          child: Text(label, style: const TextStyle(fontSize: 14, color: DreamaColors.ink)),
        ),
        Text(
          value,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: DreamaColors.ink),
        ),
        if (category != null) ...[
          const SizedBox(width: 8),
          Text(
            '($category)',
            style: const TextStyle(fontSize: 13, color: DreamaColors.mutedText),
          ),
        ],
      ],
    );
  }
}
