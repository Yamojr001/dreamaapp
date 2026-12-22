import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/dreama_theme.dart';
import '../../data/models/api_models.dart';
import '../changes/my_changes_screen.dart';
import '../changes/share_with_doctor_screen.dart';
import '../ogtt/ogtt_history_screen.dart';
import '../screening/screening_result_screen.dart';
import '../shared/app_providers.dart';
import '../shared/dreama_widgets.dart';

class HistoryScreen extends ConsumerWidget {
  const HistoryScreen({
    super.key,
    required this.onStartScreening,
  });

  final VoidCallback onStartScreening;

  String _formatDate(DateTime dt) {
    final local = dt.toLocal();
    final y = local.year.toString().padLeft(4, '0');
    final m = local.month.toString().padLeft(2, '0');
    final d = local.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);
    final session = ref.watch(sessionProvider);
    final scoredRecords = session.screenings
        .where((r) => r.result.kind == 'result' && r.result.score != null)
        .toList()
        .reversed
        .toList();

    return RefreshIndicator(
      onRefresh: () => ref.read(sessionProvider.notifier).refreshScreenings(),
      child: ListView(
        padding: const EdgeInsets.all(DreamaSpacing.s2xl),
        children: [
          Text(
            s.historyTitle,
            style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w600, color: DreamaColors.ink),
          ),
          const SizedBox(height: DreamaSpacing.md),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton(
                key: const Key('history_ogtt_history_button'),
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(builder: (_) => const OgttHistoryScreen()),
                  );
                },
                child: Text(s.ogttHistoryTitle),
              ),
              OutlinedButton(
                key: const Key('history_my_changes_button'),
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(builder: (_) => const MyChangesScreen()),
                  );
                },
                child: Text(s.myChangesTitle),
              ),
              OutlinedButton(
                key: const Key('history_something_changed_button'),
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(builder: (_) => const MyChangesScreen(openLogFormOnStart: true)),
                  );
                },
                child: Text(s.somethingChangedCta),
              ),
              OutlinedButton(
                key: const Key('history_share_doctor_button'),
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(builder: (_) => const ShareWithDoctorScreen()),
                  );
                },
                child: Text(s.shareDoctorTitle),
              ),
            ],
          ),
          const SizedBox(height: DreamaSpacing.lg),
          if (session.historyError != null) ...[
            DreamaErrorBanner(
              message: session.historyError!,
              onRetry: () => ref.read(sessionProvider.notifier).refreshScreenings(),
              retryLabel: s.retryCta,
            ),
            const SizedBox(height: DreamaSpacing.lg),
          ],
          if (session.screenings.isEmpty) ...[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(DreamaSpacing.xl),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s.historyEmptyTitle,
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: DreamaColors.ink),
                    ),
                    const SizedBox(height: DreamaSpacing.sm),
                    Text(
                      s.historyEmptyBody,
                      style: const TextStyle(fontSize: 15, color: DreamaColors.mutedText, height: 1.5),
                    ),
                    const SizedBox(height: DreamaSpacing.lg),
                    FilledButton(
                      onPressed: onStartScreening,
                      child: Text(s.startScreeningCta),
                    ),
                  ],
                ),
              ),
            ),
          ] else ...[
            if (scoredRecords.isNotEmpty) ...[
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(DreamaSpacing.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        s.trendChartTitle,
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: DreamaColors.ink),
                      ),
                      const SizedBox(height: DreamaSpacing.md),
                      SizedBox(
                        height: 160,
                        width: double.infinity,
                        child: CustomPaint(
                          painter: _RiskTrendChartPainter(scoredRecords),
                        ),
                      ),
                      const SizedBox(height: DreamaSpacing.sm),
                      const Text(
                        'Score scale: 0 to 100 (Low 0–25 · Moderate 26–50 · High 51–75 · Very high 76–100)',
                        style: TextStyle(fontSize: 12, color: DreamaColors.mutedText),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: DreamaSpacing.xl),
            ],
            Card(
              child: Column(
                children: [
                  for (var i = 0; i < session.screenings.length; i++) ...[
                    if (i > 0) const Divider(height: 1),
                    _HistoryRow(
                      record: session.screenings[i],
                      dateLabel: _formatDate(session.screenings[i].createdAt),
                      confidenceLabel: s.confidenceLabel(session.screenings[i].result.confidence),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({
    required this.record,
    required this.dateLabel,
    required this.confidenceLabel,
  });

  final ScreeningRecord record;
  final String dateLabel;
  final String confidenceLabel;

  @override
  Widget build(BuildContext context) {
    final res = record.result;
    return InkWell(
      onTap: () {
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => ScreeningResultScreen(
              result: res,
              referenceId: record.referenceId,
              provisionalMismatch: record.provisionalMismatch,
              previousTier: record.previousTier,
            ),
          ),
        );
      },
      child: Padding(
        padding: const EdgeInsets.all(DreamaSpacing.lg),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (res.kind == 'result' && res.tierName != null)
                    DreamaRiskBadge(tierName: res.tierName!)
                  else
                    Text(
                      res.kind == 'referral'
                          ? 'Pregnancy clinic referral'
                          : (res.kind == 'monitoring' ? 'Monitoring mode' : 'Safety alert'),
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: DreamaColors.ink),
                    ),
                  const SizedBox(height: DreamaSpacing.xs),
                  Text(
                    res.score != null
                        ? '$dateLabel · Score ${res.score} of 100 · $confidenceLabel${record.pendingSync ? ' · Pending sync' : ''}'
                        : '$dateLabel · ${record.referenceId}${record.pendingSync ? ' · Pending sync' : ''}',
                    style: const TextStyle(fontSize: 13, color: DreamaColors.mutedText),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_sharp, color: DreamaColors.mutedText),
          ],
        ),
      ),
    );
  }
}

/// Flat clinical line chart for risk scores (0–100) with subtle horizontal tier guides.
class _RiskTrendChartPainter extends CustomPainter {
  _RiskTrendChartPainter(this.records);

  final List<ScreeningRecord> records;

  @override
  void paint(Canvas canvas, Size size) {
    const padLeft = 28.0;
    const padRight = 12.0;
    const padTop = 10.0;
    const padBottom = 16.0;
    final chartW = size.width - padLeft - padRight;
    final chartH = size.height - padTop - padBottom;
    if (chartW <= 0 || chartH <= 0) return;

    final gridPaint = Paint()
      ..color = DreamaColors.line
      ..strokeWidth = 1;

    // Horizontal threshold reference guides at 0, 25, 50, 75, 100
    for (final mark in const [0, 25, 50, 75, 100]) {
      final y = padTop + chartH * (1 - mark / 100);
      canvas.drawLine(Offset(padLeft, y), Offset(padLeft + chartW, y), gridPaint);
      final tp = TextPainter(
        text: TextSpan(
          text: '$mark',
          style: const TextStyle(fontSize: 10, color: DreamaColors.mutedText),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(0, y - tp.height / 2));
    }

    final points = <Offset>[];
    for (var i = 0; i < records.length; i++) {
      final score = (records[i].result.score ?? 0).clamp(0, 100);
      final x = records.length == 1
          ? padLeft + chartW / 2
          : padLeft + chartW * (i / (records.length - 1));
      final y = padTop + chartH * (1 - score / 100);
      points.add(Offset(x, y));
    }

    if (points.length >= 2) {
      final linePaint = Paint()
        ..color = DreamaColors.duskIndigo
        ..strokeWidth = 2.5
        ..style = PaintingStyle.stroke;
      final path = Path()..moveTo(points.first.dx, points.first.dy);
      for (var i = 1; i < points.length; i++) {
        path.lineTo(points[i].dx, points[i].dy);
      }
      canvas.drawPath(path, linePaint);
    }

    final dotFill = Paint()..color = DreamaColors.duskIndigo;
    final dotBorder = Paint()
      ..color = DreamaColors.surface
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;

    for (final pt in points) {
      canvas.drawCircle(pt, 5, dotFill);
      canvas.drawCircle(pt, 5, dotBorder);
    }
  }

  @override
  bool shouldRepaint(covariant _RiskTrendChartPainter oldDelegate) =>
      oldDelegate.records != records;
}
