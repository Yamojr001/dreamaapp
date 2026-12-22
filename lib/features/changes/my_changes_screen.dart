import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/dreama_theme.dart';
import '../../data/models/api_models.dart';
import '../shared/app_providers.dart';
import '../shared/dreama_widgets.dart';
import 'change_survey_screen.dart';
import 'share_with_doctor_screen.dart';

/// Implements Stitch #47 ("My changes") + #49 ("Change patterns") + self-started "Something changed?".
class MyChangesScreen extends ConsumerStatefulWidget {
  const MyChangesScreen({
    super.key,
    this.openLogFormOnStart = false,
    this.openPatternsTab = false,
  });

  final bool openLogFormOnStart;
  final bool openPatternsTab;

  @override
  ConsumerState<MyChangesScreen> createState() => _MyChangesScreenState();
}

class _MyChangesScreenState extends ConsumerState<MyChangesScreen> {
  static const _categories = <String, List<String>>{
    'food_drink': ['fasting_ramadan', 'fasting_other', 'new_diet_plan', 'changed_meal_times', 'less_sugar', 'more_sugary_drinks'],
    'medication': ['started_new', 'stopped', 'changed_dose', 'missed_doses', 'steroids', 'herbal_or_traditional'],
    'activity': ['more_exercise', 'less_exercise', 'routine_or_job_change'],
    'health_stress': ['recent_illness_or_infection', 'poor_sleep', 'high_stress_or_loss', 'injury_or_surgery', 'hospital_stay', 'new_pregnancy'],
    'environment': ['moved_home_or_city', 'travelled', 'very_hot_weather', 'harmattan_or_cold_dry_weather', 'new_work_schedule'],
    'measurement': ['new_device', 'different_lab_or_clinic'],
    'habits': ['started_smoking', 'quit_smoking', 'other_habit_changed'],
  };

  PatientInsightsData? _insights;
  ChangeEventRecord? _pendingEvent;
  bool _loading = true;
  String? _error;

  late bool _showPatterns;
  late bool _showLogForm;
  String _metric = 'glucose';
  String _category = 'food_drink';
  String _eventKey = 'fasting_ramadan';
  final _noteCtrl = TextEditingController();
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _showPatterns = widget.openPatternsTab;
    _showLogForm = widget.openLogFormOnStart;
    _load();
  }

  @override
  void dispose() {
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final token = ref.read(sessionProvider).token;
    if (token == null) {
      setState(() => _loading = false);
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final api = ref.read(dreamaApiProvider);
      final insights = await api.getInsights(token);
      final pending = await api.getPendingChangeEvent(token);
      if (!mounted) return;
      setState(() {
        _insights = insights;
        _pendingEvent = pending;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _acceptConsent() async {
    setState(() => _saving = true);
    try {
      await ref.read(sessionProvider.notifier).recordContextConsent(accepted: true);
      await _load();
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _saveLifeEvent() async {
    final token = ref.read(sessionProvider).token;
    if (token == null) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref.read(dreamaApiProvider).createLifeEvent(
            token,
            category: _category,
            key: _eventKey,
            startedOn: DateTime.now().toIso8601String().substring(0, 10),
            note: _noteCtrl.text.trim(),
          );
      _noteCtrl.clear();
      setState(() => _showLogForm = false);
      await _load();
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Color _labelColor(String label) => switch (label) {
        'improved' => DreamaColors.riskLow,
        'needs_attention' => DreamaColors.riskHigh,
        _ => DreamaColors.mutedText,
      };

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(stringsProvider);
    final session = ref.watch(sessionProvider);
    final isMale = session.user?.gender == 'male';
    final hasConsent = (_insights?.contextSurveyConsented ?? false) || (session.user?.contextSurveyConsented ?? false);

    final options = (_categories[_category] ?? const <String>[])
        .where((k) => !(isMale && k == 'new_pregnancy'))
        .toList();
    if (options.isNotEmpty && !options.contains(_eventKey)) {
      _eventKey = options.first;
    }

    final series = switch (_metric) {
      'weight' => _insights?.weightSeries ?? const <TimelinePoint>[],
      'bp' => _insights?.bpSeries ?? const <TimelinePoint>[],
      _ => _insights?.glucoseSeries ?? const <TimelinePoint>[],
    };

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            const DreamaBrandLogo(size: 26, borderRadius: 6),
            const SizedBox(width: DreamaSpacing.sm),
            Expanded(child: Text(_showPatterns ? s.patternsTitle : s.myChangesTitle)),
          ],
        ),
        actions: [
          TextButton(
            key: const Key('changes_toggle_patterns_button'),
            onPressed: () => setState(() => _showPatterns = !_showPatterns),
            child: Text(_showPatterns ? s.myChangesTitle : s.patternsTitle),
          ),
        ],
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _load,
          child: ListView(
            padding: const EdgeInsets.all(DreamaSpacing.s2xl),
            children: [
              if (_error != null) ...[
                DreamaErrorBanner(message: _error!),
                const SizedBox(height: DreamaSpacing.md),
              ],
              if (_pendingEvent != null) ...[
                Card(
                  color: DreamaColors.duskIndigoTint,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(DreamaRadius.standard),
                    side: const BorderSide(color: DreamaColors.duskIndigo),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(DreamaSpacing.lg),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(s.pendingCheckinTitle, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: DreamaColors.ink)),
                        const SizedBox(height: DreamaSpacing.xs),
                        Text(s.pendingCheckinBody, style: const TextStyle(fontSize: 14, color: DreamaColors.mutedText)),
                        const SizedBox(height: DreamaSpacing.md),
                        FilledButton(
                          key: const Key('open_change_survey_button'),
                          onPressed: () async {
                            await Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => ChangeSurveyScreen(event: _pendingEvent!),
                              ),
                            );
                            await _load();
                          },
                          child: Text(s.pendingYesCta),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: DreamaSpacing.lg),
              ],
              Row(
                children: [
                  Expanded(
                    child: FilledButton(
                      key: const Key('something_changed_button'),
                      onPressed: () => setState(() => _showLogForm = !_showLogForm),
                      child: Text(s.somethingChangedCta),
                    ),
                  ),
                  const SizedBox(width: DreamaSpacing.sm),
                  Expanded(
                    child: OutlinedButton(
                      key: const Key('changes_share_doctor_button'),
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(builder: (_) => const ShareWithDoctorScreen()),
                        );
                      },
                      child: Text(s.shareDoctorTitle),
                    ),
                  ),
                ],
              ),
              if (_showLogForm) ...[
                const SizedBox(height: DreamaSpacing.lg),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(DreamaSpacing.lg),
                    child: !hasConsent
                        ? Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(s.contextConsentTitle, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: DreamaColors.ink)),
                              const SizedBox(height: DreamaSpacing.xs),
                              Text(s.contextConsentBody, style: const TextStyle(fontSize: 14, color: DreamaColors.mutedText)),
                              const SizedBox(height: DreamaSpacing.md),
                              FilledButton(
                                key: const Key('accept_context_consent_button'),
                                onPressed: _saving ? null : _acceptConsent,
                                child: Text(s.contextConsentAccept),
                              ),
                            ],
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(s.somethingChangedCta, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: DreamaColors.ink)),
                              const SizedBox(height: DreamaSpacing.md),
                              DropdownButtonFormField<String>(
                                initialValue: _category,
                                items: _categories.keys
                                    .map((c) => DropdownMenuItem(value: c, child: Text(c.replaceAll('_', ' '))))
                                    .toList(),
                                onChanged: (v) {
                                  if (v == null) return;
                                  setState(() {
                                    _category = v;
                                    final nextOpts = (_categories[v] ?? const <String>[])
                                        .where((k) => !(isMale && k == 'new_pregnancy'))
                                        .toList();
                                    _eventKey = nextOpts.isNotEmpty ? nextOpts.first : 'other_habit_changed';
                                  });
                                },
                              ),
                              const SizedBox(height: DreamaSpacing.sm),
                              DropdownButtonFormField<String>(
                                initialValue: options.contains(_eventKey) ? _eventKey : null,
                                items: options
                                    .map((k) => DropdownMenuItem(value: k, child: Text(s.surveyOptionLabel(k))))
                                    .toList(),
                                onChanged: (v) {
                                  if (v != null) setState(() => _eventKey = v);
                                },
                              ),
                              const SizedBox(height: DreamaSpacing.sm),
                              TextField(
                                controller: _noteCtrl,
                                maxLength: 200,
                                decoration: const InputDecoration(hintText: 'Optional note (up to 200 characters)'),
                              ),
                              const SizedBox(height: DreamaSpacing.md),
                              FilledButton(
                                key: const Key('save_life_event_button'),
                                onPressed: _saving ? null : _saveLifeEvent,
                                child: Text(s.saveReadingCta),
                              ),
                            ],
                          ),
                  ),
                ),
              ],
              const SizedBox(height: DreamaSpacing.lg),
              if (_loading)
                const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator()))
              else if (_showPatterns) ...[
                // Stitch #49: Patterns view
                Text(s.patternsHeading, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: DreamaColors.ink)),
                const SizedBox(height: DreamaSpacing.md),
                if ((_insights?.patterns ?? const []).isEmpty)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(DreamaSpacing.lg),
                      child: Text(s.patternsEmpty, style: const TextStyle(fontSize: 14, color: DreamaColors.mutedText)),
                    ),
                  )
                else
                  for (final p in _insights!.patterns) ...[
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(DreamaSpacing.lg),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    s.surveyOptionLabel(p.factor),
                                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: DreamaColors.ink),
                                  ),
                                ),
                                Text(
                                  '${p.countWithFactor} of ${p.totalEvents} ${p.direction}s',
                                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: DreamaColors.duskIndigo),
                                ),
                              ],
                            ),
                            const SizedBox(height: DreamaSpacing.sm),
                            LinearProgressIndicator(
                              value: p.totalEvents > 0 ? p.countWithFactor / p.totalEvents : 0,
                              minHeight: 8,
                              backgroundColor: DreamaColors.paper,
                              color: DreamaColors.duskIndigo,
                            ),
                            const SizedBox(height: DreamaSpacing.sm),
                            Text(
                              'In ${p.countWithFactor} of your ${p.totalEvents} ${p.signal.replaceAll('_', ' ')} ${p.direction}s, you also noted ${s.surveyOptionLabel(p.factor).toLowerCase()}.',
                              style: const TextStyle(fontSize: 13, color: DreamaColors.mutedText),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: DreamaSpacing.sm),
                  ],
                const SizedBox(height: DreamaSpacing.md),
                Container(
                  key: const Key('patterns_disclaimer_box'),
                  padding: const EdgeInsets.all(DreamaSpacing.md),
                  decoration: BoxDecoration(
                    color: DreamaColors.paper,
                    border: Border.all(color: DreamaColors.line),
                    borderRadius: BorderRadius.circular(DreamaRadius.standard),
                  ),
                  child: Text(s.patternsDisclaimer, style: const TextStyle(fontSize: 13, color: DreamaColors.ink)),
                ),
                const SizedBox(height: DreamaSpacing.lg),
                FilledButton(
                  onPressed: () {
                    final summary = 'Dreama Report: ${_insights?.changeCards.length ?? 0} changes, ${_insights?.patterns.length ?? 0} observed patterns. ${s.patternsDisclaimer}';
                    Clipboard.setData(ClipboardData(text: summary));
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('${s.saveMyReportCta} copied')),
                    );
                  },
                  child: Text(s.saveMyReportCta),
                ),
              ] else ...[
                // Stitch #47: Timeline + filter chips + change cards
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(DreamaSpacing.lg),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(s.myChangesSub, style: const TextStyle(fontSize: 14, color: DreamaColors.mutedText)),
                        const SizedBox(height: DreamaSpacing.sm),
                        Wrap(
                          spacing: 8,
                          children: [
                            for (final m in const [('glucose', 'Glucose'), ('weight', 'Weight'), ('bp', 'Blood pressure')])
                              ChoiceChip(
                                label: Text(m.$2),
                                selected: _metric == m.$1,
                                onSelected: (_) => setState(() => _metric = m.$1),
                              ),
                          ],
                        ),
                        const SizedBox(height: DreamaSpacing.md),
                        SizedBox(
                          height: 150,
                          width: double.infinity,
                          child: series.isEmpty
                              ? Center(child: Text(s.myChangesSub, style: const TextStyle(fontSize: 13, color: DreamaColors.mutedText)))
                              : CustomPaint(painter: _TimelinePainter(series, _insights?.markers ?? const [])),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: DreamaSpacing.lg),
                for (final card in _insights?.changeCards ?? const <ChangeEventRecord>[]) ...[
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(DreamaSpacing.lg),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  border: Border.all(color: _labelColor(card.label)),
                                  borderRadius: BorderRadius.circular(DreamaRadius.standard),
                                ),
                                child: Text(
                                  s.changeLabelText(card.label),
                                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: _labelColor(card.label)),
                                ),
                              ),
                              Text(
                                card.createdAt.length >= 10 ? card.createdAt.substring(0, 10) : card.createdAt,
                                style: const TextStyle(fontSize: 12, color: DreamaColors.mutedText),
                              ),
                            ],
                          ),
                          const SizedBox(height: DreamaSpacing.sm),
                          if (card.signals.isNotEmpty)
                            Text(
                              '${card.signals.first.name.replaceAll('_', ' ')}: ${card.signals.first.fromValue.round()} → ${card.signals.first.toValue.round()} ${card.signals.first.unit ?? ''}',
                              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: DreamaColors.ink),
                            ),
                          if (card.reportedFactors.isNotEmpty) ...[
                            const SizedBox(height: DreamaSpacing.sm),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: card.reportedFactors.take(3).map((fk) {
                                return Chip(
                                  label: Text(s.surveyOptionLabel(fk), style: const TextStyle(fontSize: 12)),
                                  visualDensity: VisualDensity.compact,
                                );
                              }).toList(),
                            ),
                          ],
                          const SizedBox(height: DreamaSpacing.xs),
                          TextButton(
                            onPressed: () {
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(builder: (_) => const ShareWithDoctorScreen()),
                              );
                            },
                            child: Text(s.shareDoctorTitle),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: DreamaSpacing.sm),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _TimelinePainter extends CustomPainter {
  _TimelinePainter(this.points, this.markers);

  final List<TimelinePoint> points;
  final List<TimelineMarker> markers;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;
    final vals = points.map((p) => p.value).toList();
    final minV = vals.reduce((a, b) => a < b ? a : b) - 10;
    final maxV = vals.reduce((a, b) => a > b ? a : b) + 10;
    final span = (maxV - minV).abs() < 1 ? 1.0 : (maxV - minV);

    final gridPaint = Paint()
      ..color = DreamaColors.line
      ..strokeWidth = 1;
    canvas.drawLine(Offset(0, size.height - 16), Offset(size.width, size.height - 16), gridPaint);

    final coords = <Offset>[];
    for (var i = 0; i < points.length; i++) {
      final x = points.length == 1 ? size.width / 2 : (size.width - 16) * (i / (points.length - 1)) + 8;
      final y = (size.height - 24) * (1 - ((points[i].value - minV) / span)) + 8;
      coords.add(Offset(x, y));
    }

    if (coords.length >= 2) {
      final linePaint = Paint()
        ..color = DreamaColors.duskIndigo
        ..strokeWidth = 2.2
        ..style = PaintingStyle.stroke;
      final path = Path()..moveTo(coords.first.dx, coords.first.dy);
      for (var i = 1; i < coords.length; i++) {
        path.lineTo(coords[i].dx, coords[i].dy);
      }
      canvas.drawPath(path, linePaint);
    }

    final dotPaint = Paint()..color = DreamaColors.duskIndigo;
    for (final c in coords) {
      canvas.drawCircle(c, 4.5, dotPaint);
    }

    // Event markers as subtle vertical lines
    final markerPaint = Paint()
      ..color = DreamaColors.mutedText
      ..strokeWidth = 1;
    for (var i = 0; i < markers.length && i < 3; i++) {
      final mx = size.width * ((i + 1) / (markers.length.clamp(1, 3) + 1));
      canvas.drawLine(Offset(mx, 4), Offset(mx, size.height - 16), markerPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _TimelinePainter oldDelegate) =>
      oldDelegate.points != points || oldDelegate.markers != markers;
}
