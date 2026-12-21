import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/l10n/dreama_strings.dart';
import '../../core/theme/dreama_theme.dart';
import '../../data/models/api_models.dart';
import '../../domain/drid/glucose_unit.dart';
import '../../domain/drid/screening_models.dart';
import '../screening/screening_result_screen.dart';
import '../screening/screening_wizard_screen.dart';
import '../shared/app_providers.dart';
import '../shared/dreama_widgets.dart';

/// Complete 2-hour Oral Glucose Tolerance Test (OGTT) flow (Build Guide Sections 3.5, 4.3, 7.4).
/// - Persists [drinkStartedAt] in Drift SQLite so closing the app or restarting the phone never loses the countdown.
/// - Always displays the exact wall-clock due time onscreen in case notifications are blocked.
/// - Handles baseline stop (<70 / >250 mg/dL), late Reading 2 (>130 min), meter indicative-only note, and abandon reasons.
class OgttFlowScreen extends ConsumerStatefulWidget {
  const OgttFlowScreen({super.key});

  @override
  ConsumerState<OgttFlowScreen> createState() => _OgttFlowScreenState();
}

class _OgttFlowScreenState extends ConsumerState<OgttFlowScreen> {
  OgttRecord? _record;
  bool _loading = true;
  bool _busy = false;
  String? _error;

  // O1 eligibility (any Yes blocks OGTT)
  bool? _pregnant;
  bool? _diagnosed;
  bool? _unwellToday;

  // O2 preparation checklist
  bool _fasted8To14 = false;
  bool _drinkReady = false;
  bool _canRest2h = false;

  // O3 Reading 1 (baseline)
  final _baselineCtrl = TextEditingController();
  GlucoseUnitDetection? _baselineDetected;
  GlucoseUnitType? _baselineUnit;
  String _baselineSource = 'laboratory';

  // O4 Timer tick
  Timer? _countdownTicker;
  bool _enterSecondReading = false;

  // O5 Reading 2 (2-hour)
  final _secondCtrl = TextEditingController();
  GlucoseUnitDetection? _secondDetected;
  GlucoseUnitType? _secondUnit;
  String _secondSource = 'laboratory';

  @override
  void initState() {
    super.initState();
    _hydrateActiveOgtt();
  }

  @override
  void dispose() {
    _countdownTicker?.cancel();
    _baselineCtrl.dispose();
    _secondCtrl.dispose();
    super.dispose();
  }

  Future<void> _hydrateActiveOgtt() async {
    try {
      final active = await ref.read(ogttRepositoryProvider).loadActiveOgtt();
      if (!mounted) return;
      setState(() {
        _record = active;
        _loading = false;
      });
      if (active != null && active.status == 'waiting') {
        _startCountdownTicker();
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.toString();
      });
    }
  }

  void _startCountdownTicker() {
    _countdownTicker?.cancel();
    _countdownTicker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  String _formatWallTime(DateTime dt) {
    final local = dt.toLocal();
    final hh = local.hour.toString().padLeft(2, '0');
    final mm = local.minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }

  String _formatDuration(Duration d) {
    final totalSec = d.inSeconds < 0 ? 0 : d.inSeconds;
    final h = totalSec ~/ 3600;
    final m = (totalSec % 3600) ~/ 60;
    final s = totalSec % 60;
    return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  void _onGlucoseChanged(String raw, {required bool isBaseline}) {
    final trimmed = raw.trim();
    final parsed = double.tryParse(trimmed);
    setState(() {
      _error = null;
      if (trimmed.isEmpty || parsed == null || parsed <= 0) {
        if (isBaseline) {
          _baselineDetected = null;
          _baselineUnit = null;
        } else {
          _secondDetected = null;
          _secondUnit = null;
        }
        return;
      }
      final det = GlucoseUnit.detect(parsed);
      final unit = det == GlucoseUnitDetection.mmol
          ? GlucoseUnitType.mmol
          : (det == GlucoseUnitDetection.mgdl ? GlucoseUnitType.mgdl : null);
      if (isBaseline) {
        _baselineDetected = det;
        _baselineUnit = unit;
      } else {
        _secondDetected = det;
        _secondUnit = unit;
      }
    });
  }

  Future<void> _startEligibility() async {
    if (_pregnant == null || _diagnosed == null || _unwellToday == null) {
      setState(() => _error = 'Answer all three eligibility questions before starting.');
      return;
    }
    if (_pregnant! || _diagnosed! || _unwellToday!) {
      setState(
        () => _error = 'OGTT cannot be started right now. Speak with a nurse or doctor first.',
      );
      return;
    }
    if (!_fasted8To14 || !_drinkReady || !_canRest2h) {
      setState(
        () => _error =
            'Confirm all three preparation steps (8 to 14 hours fasting, glucose drink ready, and 2 hours rest).',
      );
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      // Request notification + exact alarm permissions upfront with user awareness
      await ref.read(ogttNotificationServiceProvider).requestPermissions();
      final token = ref.read(sessionProvider).token;
      final created = await ref.read(ogttRepositoryProvider).startOgtt(
            token: token,
            pregnant: false,
            diagnosed: false,
            unwellToday: false,
            prepConfirmed: true,
          );
      await ref.read(sessionProvider.notifier).refreshOgttState();
      if (!mounted) return;
      setState(() => _record = created);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _submitBaseline() async {
    final rec = _record;
    if (rec == null) return;
    final raw = _baselineCtrl.text.trim();
    final val = double.tryParse(raw);
    if (val == null || val < 1) {
      setState(() => _error = 'Enter your fasting blood sugar reading before the glucose drink.');
      return;
    }
    if (_baselineUnit == null) {
      setState(() => _error = 'Select whether $raw is in mg/dL or mmol/L.');
      return;
    }
    final mgdl = GlucoseUnit.toMgdl(raw, _baselineUnit!);
    if (!GlucoseUnit.plausible(mgdl)) {
      setState(
        () => _error = 'Check your reading: it must convert to between 20 and 600 mg/dL (1.2 to 33.3 mmol/L).',
      );
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      final clock = ref.read(clockProvider);
      final updated = await ref.read(ogttRepositoryProvider).recordBaseline(
            token: ref.read(sessionProvider).token,
            current: rec,
            value: val,
            unit: _baselineUnit == GlucoseUnitType.mmol ? 'mmol' : 'mgdl',
            source: _baselineSource,
            time: clock().toUtc(),
          );
      await ref.read(sessionProvider.notifier).refreshOgttState();
      if (!mounted) return;

      if (updated.status == 'stopped' && updated.stopAlertType != null) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute<void>(
            builder: (_) => ScreeningResultScreen(
              result: ScreeningResult.alert(
                updated.stopAlertType!,
                updated.engineVersion,
                source: updated.pendingSync ? 'device' : 'server',
              ),
            ),
          ),
        );
        return;
      }

      setState(() => _record = updated);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _startTwoHourTimer() async {
    final rec = _record;
    if (rec == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final updated = await ref.read(ogttRepositoryProvider).markDrinkStarted(
            token: ref.read(sessionProvider).token,
            current: rec,
          );
      await ref.read(sessionProvider.notifier).refreshOgttState();
      if (!mounted) return;
      setState(() => _record = updated);
      _startCountdownTicker();
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _submitSecondReading() async {
    final rec = _record;
    if (rec == null) return;
    final raw = _secondCtrl.text.trim();
    final val = double.tryParse(raw);
    if (val == null || val < 1) {
      setState(() => _error = 'Enter your 2-hour blood sugar reading.');
      return;
    }
    if (_secondUnit == null) {
      setState(() => _error = 'Select whether $raw is in mg/dL or mmol/L.');
      return;
    }
    final mgdl = GlucoseUnit.toMgdl(raw, _secondUnit!);
    if (!GlucoseUnit.plausible(mgdl)) {
      setState(
        () => _error = 'Check your reading: it must convert to between 20 and 600 mg/dL (1.2 to 33.3 mmol/L).',
      );
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      final clock = ref.read(clockProvider);
      final completed = await ref.read(ogttRepositoryProvider).recordSecondReading(
            token: ref.read(sessionProvider).token,
            current: rec,
            value: val,
            unit: _secondUnit == GlucoseUnitType.mmol ? 'mmol' : 'mgdl',
            source: _secondSource,
            time: clock().toUtc(),
          );
      _countdownTicker?.cancel();
      await ref.read(sessionProvider.notifier).refreshOgttState();
      if (!mounted) return;
      setState(() {
        _record = completed;
        _enterSecondReading = false;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _showAbandonSheet() async {
    final rec = _record;
    if (rec == null) return;
    const reasons = [
      ('ate_or_drank', 'Ate food or drank something other than water'),
      ('vomited', 'Vomited after the glucose drink'),
      ('unwell', 'Felt unwell during the wait'),
      ('ran_out_of_time', 'Ran out of time for the 2-hour reading'),
      ('other', 'Other reason'),
    ];

    final chosen = await showModalBottomSheet<String>(
      context: context,
      builder: (sheetCtx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(DreamaSpacing.s2xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Why are you stopping this OGTT?',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: DreamaColors.ink),
              ),
              const SizedBox(height: DreamaSpacing.md),
              for (final (code, label) in reasons) ...[
                DreamaOptionTile(
                  key: Key('abandon_$code'),
                  label: label,
                  selected: false,
                  onTap: () => Navigator.of(sheetCtx).pop(code),
                ),
                const SizedBox(height: DreamaSpacing.sm),
              ],
            ],
          ),
        ),
      ),
    );

    if (chosen == null || !mounted) return;
    setState(() => _busy = true);
    try {
      final updated = await ref.read(ogttRepositoryProvider).abandon(
            token: ref.read(sessionProvider).token,
            current: rec,
            reason: chosen,
          );
      _countdownTicker?.cancel();
      await ref.read(sessionProvider.notifier).refreshOgttState();
      if (mounted) setState(() => _record = updated);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(stringsProvider);

    return Scaffold(
      appBar: AppBar(title: Text(s.ogttCardTitle)),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.all(DreamaSpacing.s2xl),
                children: [
                  _buildBody(s),
                  if (_error != null) ...[
                    const SizedBox(height: DreamaSpacing.lg),
                    DreamaErrorBanner(message: _error!),
                  ],
                  const SizedBox(height: DreamaSpacing.xl),
                  DreamaDisclaimerText(s.ogttDisclaimer),
                ],
              ),
      ),
    );
  }

  Widget _buildBody(DreamaStrings s) {
    final rec = _record;
    if (rec == null) return _buildEligibilityStep(s);
    if (rec.status == 'eligible') return _buildBaselineStep(s);
    if (rec.status == 'baseline_logged') return _buildDrinkStartStep(s, rec);
    if (rec.status == 'waiting') {
      return _enterSecondReading ? _buildSecondReadingStep(s, rec) : _buildTimerStep(s, rec);
    }
    if (rec.status == 'completed') return _buildCompletedStep(s, rec);
    return _buildAbandonedStep(rec);
  }

  Widget _buildEligibilityStep(DreamaStrings s) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Before you begin (O1 & O2)',
          style: TextStyle(fontSize: 24, fontWeight: FontWeight.w600, color: DreamaColors.ink),
        ),
        const SizedBox(height: DreamaSpacing.sm),
        DreamaInfoNotice(
          message:
              'When you start the 2-hour timer, Dreama asks permission for notifications and exact alarms so we can alert you when your second reading is due.',
        ),
        const SizedBox(height: DreamaSpacing.xl),
        const DreamaFieldLabel('Are you pregnant now?'),
        _yesNoRow('ogtt_preg', _pregnant, (v) => setState(() => _pregnant = v), s),
        const SizedBox(height: DreamaSpacing.lg),
        const DreamaFieldLabel('Has a doctor already told you that you have diabetes?'),
        _yesNoRow('ogtt_diag', _diagnosed, (v) => setState(() => _diagnosed = v), s),
        const SizedBox(height: DreamaSpacing.lg),
        const DreamaFieldLabel('Are you feeling unwell today (fever, vomiting, or acute illness)?'),
        _yesNoRow('ogtt_unwell', _unwellToday, (v) => setState(() => _unwellToday = v), s),
        const SizedBox(height: DreamaSpacing.s2xl),
        const DreamaFieldLabel('Preparation checklist'),
        DreamaOptionTile(
          key: const Key('ogtt_prep_fasted'),
          label: s.ogttFastingPrep,
          selected: _fasted8To14,
          multiSelect: true,
          onTap: () => setState(() => _fasted8To14 = !_fasted8To14),
        ),
        const SizedBox(height: DreamaSpacing.sm),
        DreamaOptionTile(
          key: const Key('ogtt_prep_drink'),
          label: '75 g glucose drink is ready',
          selected: _drinkReady,
          multiSelect: true,
          onTap: () => setState(() => _drinkReady = !_drinkReady),
        ),
        const SizedBox(height: DreamaSpacing.sm),
        DreamaOptionTile(
          key: const Key('ogtt_prep_rest'),
          label: 'I can rest quietly for 2 hours without eating or smoking',
          selected: _canRest2h,
          multiSelect: true,
          onTap: () => setState(() => _canRest2h = !_canRest2h),
        ),
        const SizedBox(height: DreamaSpacing.s2xl),
        FilledButton(
          key: const Key('ogtt_start_button'),
          onPressed: _busy ? null : _startEligibility,
          child: const Text('Start OGTT'),
        ),
      ],
    );
  }

  Widget _buildBaselineStep(DreamaStrings s) {
    final raw = _baselineCtrl.text.trim();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Reading 1: Fasting blood sugar (0 min)',
          style: TextStyle(fontSize: 24, fontWeight: FontWeight.w600, color: DreamaColors.ink),
        ),
        const SizedBox(height: DreamaSpacing.sm),
        const Text(
          'Take this reading BEFORE drinking the glucose solution. Very low or very high baseline readings will stop the test safely before the drink.',
          style: TextStyle(fontSize: 15, color: DreamaColors.mutedText, height: 1.45),
        ),
        const SizedBox(height: DreamaSpacing.xl),
        const DreamaFieldLabel('Fasting blood sugar value'),
        TextField(
          key: const Key('ogtt_baseline_input'),
          controller: _baselineCtrl,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            hintText: 'e.g. 5.2 or 94',
            suffixText: _baselineUnit == GlucoseUnitType.mmol
                ? 'mmol/L'
                : (_baselineUnit == GlucoseUnitType.mgdl ? 'mg/dL' : null),
          ),
          onChanged: (v) => _onGlucoseChanged(v, isBaseline: true),
        ),
        if (_baselineDetected == GlucoseUnitDetection.ambiguous) ...[
          const SizedBox(height: DreamaSpacing.md),
          _disambiguationBox(
            raw: raw,
            selected: _baselineUnit,
            onSelect: (u) => setState(() => _baselineUnit = u),
          ),
        ],
        const SizedBox(height: DreamaSpacing.xl),
        DreamaFieldLabel(s.qL6Question),
        DreamaOptionTile(
          key: const Key('ogtt_base_lab'),
          label: s.qLabSource,
          selected: _baselineSource == 'laboratory',
          onTap: () => setState(() => _baselineSource = 'laboratory'),
        ),
        const SizedBox(height: DreamaSpacing.sm),
        DreamaOptionTile(
          key: const Key('ogtt_base_meter'),
          label: s.qMeterSource,
          selected: _baselineSource == 'meter',
          onTap: () => setState(() => _baselineSource = 'meter'),
        ),
        if (_baselineSource == 'meter') ...[
          const SizedBox(height: DreamaSpacing.md),
          DreamaInfoNotice(message: s.indicativeOnly),
        ],
        const SizedBox(height: DreamaSpacing.s2xl),
        FilledButton(
          key: const Key('ogtt_save_baseline_button'),
          onPressed: _busy ? null : _submitBaseline,
          child: const Text('Save Reading 1'),
        ),
        const SizedBox(height: DreamaSpacing.md),
        OutlinedButton(
          onPressed: _busy ? null : _showAbandonSheet,
          child: const Text('Stop test'),
        ),
      ],
    );
  }

  Widget _buildDrinkStartStep(DreamaStrings s, OgttRecord rec) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Take your 75 g glucose drink',
          style: TextStyle(fontSize: 24, fontWeight: FontWeight.w600, color: DreamaColors.ink),
        ),
        const SizedBox(height: DreamaSpacing.md),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(DreamaSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Reading 1 recorded', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: DreamaColors.ink)),
                const SizedBox(height: 4),
                Text(
                  '${rec.baselineMgdl ?? '-'} mg/dL · ${s.ogttCategoryLabel(rec.baselineCategory)}',
                  style: const TextStyle(fontSize: 16, color: DreamaColors.mutedText),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: DreamaSpacing.lg),
        const Text(
          'Finish the glucose drink within 5 minutes, then tap Start 2-hour timer right away. Rest quietly and avoid food, juice, or smoking during the 2-hour wait.',
          style: TextStyle(fontSize: 16, color: DreamaColors.ink, height: 1.5),
        ),
        const SizedBox(height: DreamaSpacing.s2xl),
        FilledButton(
          key: const Key('ogtt_start_timer_button'),
          onPressed: _busy ? null : _startTwoHourTimer,
          child: const Text('Start 2-hour timer'),
        ),
        const SizedBox(height: DreamaSpacing.md),
        OutlinedButton(
          onPressed: _busy ? null : _showAbandonSheet,
          child: const Text('Stop test'),
        ),
      ],
    );
  }

  Widget _buildTimerStep(DreamaStrings s, OgttRecord rec) {
    final now = ref.read(clockProvider)().toUtc();
    final dueAt = rec.dueAt ?? now.add(const Duration(hours: 2));
    final remaining = dueAt.difference(now);
    final elapsedMin = rec.elapsedMinutes(now);
    final isDue = remaining.inSeconds <= 0;
    final isLateNow = elapsedMin > 130;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          '2-hour wait timer',
          style: TextStyle(fontSize: 24, fontWeight: FontWeight.w600, color: DreamaColors.ink),
        ),
        const SizedBox(height: DreamaSpacing.lg),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(DreamaSpacing.s2xl),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isDue ? 'Second reading is due now' : 'Time remaining',
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: DreamaColors.mutedText),
                ),
                const SizedBox(height: DreamaSpacing.xs),
                Text(
                  isDue ? '00:00:00' : _formatDuration(remaining),
                  key: const Key('ogtt_countdown_text'),
                  style: const TextStyle(
                    fontSize: 40,
                    fontWeight: FontWeight.w700,
                    color: DreamaColors.ink,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(height: DreamaSpacing.md),
                // Build Guide 7.4: Always show due wall-clock time onscreen in case notifications are blocked
                Row(
                  children: [
                    const Icon(Icons.schedule_sharp, size: 18, color: DreamaColors.duskIndigo),
                    const SizedBox(width: DreamaSpacing.sm),
                    Expanded(
                      child: Text(
                        'Second reading due at ${_formatWallTime(dueAt)} (elapsed: $elapsedMin min)',
                        key: const Key('ogtt_due_time_label'),
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: DreamaColors.ink),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: DreamaSpacing.sm),
                const Text(
                  'This timer uses a saved timestamp, so closing the app or restarting your phone will not lose your progress.',
                  style: TextStyle(fontSize: 13, color: DreamaColors.mutedText, height: 1.4),
                ),
              ],
            ),
          ),
        ),
        if (isLateNow) ...[
          const SizedBox(height: DreamaSpacing.md),
          DreamaInfoNotice(message: s.ogttLateNote, icon: Icons.warning_sharp),
        ],
        const SizedBox(height: DreamaSpacing.s2xl),
        FilledButton(
          key: const Key('ogtt_open_second_reading_button'),
          onPressed: () => setState(() => _enterSecondReading = true),
          child: const Text('Enter Reading 2 (2-hour)'),
        ),
        const SizedBox(height: DreamaSpacing.md),
        OutlinedButton(
          key: const Key('ogtt_abandon_button'),
          onPressed: _busy ? null : _showAbandonSheet,
          child: const Text('Stop test'),
        ),
      ],
    );
  }

  Widget _buildSecondReadingStep(DreamaStrings s, OgttRecord rec) {
    final raw = _secondCtrl.text.trim();
    final now = ref.read(clockProvider)().toUtc();
    final elapsedMin = rec.elapsedMinutes(now);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Reading 2: 2-hour blood sugar',
          style: TextStyle(fontSize: 24, fontWeight: FontWeight.w600, color: DreamaColors.ink),
        ),
        const SizedBox(height: DreamaSpacing.xs),
        Text(
          'Elapsed time since glucose drink: $elapsedMin minutes.',
          style: const TextStyle(fontSize: 15, color: DreamaColors.mutedText),
        ),
        if (elapsedMin > 130) ...[
          const SizedBox(height: DreamaSpacing.md),
          DreamaInfoNotice(message: s.ogttLateNote, icon: Icons.warning_sharp),
        ],
        const SizedBox(height: DreamaSpacing.xl),
        const DreamaFieldLabel('2-hour blood sugar value'),
        TextField(
          key: const Key('ogtt_second_input'),
          controller: _secondCtrl,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            hintText: 'e.g. 7.4 or 134',
            suffixText: _secondUnit == GlucoseUnitType.mmol
                ? 'mmol/L'
                : (_secondUnit == GlucoseUnitType.mgdl ? 'mg/dL' : null),
          ),
          onChanged: (v) => _onGlucoseChanged(v, isBaseline: false),
        ),
        if (_secondDetected == GlucoseUnitDetection.ambiguous) ...[
          const SizedBox(height: DreamaSpacing.md),
          _disambiguationBox(
            raw: raw,
            selected: _secondUnit,
            onSelect: (u) => setState(() => _secondUnit = u),
          ),
        ],
        const SizedBox(height: DreamaSpacing.xl),
        DreamaFieldLabel(s.qL6Question),
        DreamaOptionTile(
          key: const Key('ogtt_second_lab'),
          label: s.qLabSource,
          selected: _secondSource == 'laboratory',
          onTap: () => setState(() => _secondSource = 'laboratory'),
        ),
        const SizedBox(height: DreamaSpacing.sm),
        DreamaOptionTile(
          key: const Key('ogtt_second_meter'),
          label: s.qMeterSource,
          selected: _secondSource == 'meter',
          onTap: () => setState(() => _secondSource = 'meter'),
        ),
        if (_secondSource == 'meter') ...[
          const SizedBox(height: DreamaSpacing.md),
          DreamaInfoNotice(message: s.indicativeOnly),
        ],
        const SizedBox(height: DreamaSpacing.s2xl),
        FilledButton(
          key: const Key('ogtt_finish_button'),
          onPressed: _busy ? null : _submitSecondReading,
          child: const Text('Complete OGTT and view result'),
        ),
        const SizedBox(height: DreamaSpacing.md),
        OutlinedButton(
          onPressed: () => setState(() => _enterSecondReading = false),
          child: const Text('Back to timer'),
        ),
      ],
    );
  }

  Widget _buildCompletedStep(DreamaStrings s, OgttRecord rec) {
    final (bg, fg, icon) = switch (rec.overallCategory) {
      'diabetes' => (DreamaColors.riskHigh, DreamaColors.onRiskHigh, Icons.warning_sharp),
      'prediabetes' => (DreamaColors.riskModerate, DreamaColors.onRiskModerate, Icons.info_sharp),
      _ => (DreamaColors.riskLow, DreamaColors.onRiskLow, Icons.check_circle_sharp),
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Your OGTT result',
          style: TextStyle(fontSize: 26, fontWeight: FontWeight.w600, color: DreamaColors.ink),
        ),
        const SizedBox(height: DreamaSpacing.lg),
        Container(
          key: const Key('ogtt_overall_badge'),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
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
                s.ogttCategoryLabel(rec.overallCategory),
                style: TextStyle(color: fg, fontSize: 15, fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
        if (rec.late) ...[
          const SizedBox(height: DreamaSpacing.lg),
          DreamaInfoNotice(message: s.ogttLateNote, icon: Icons.schedule_sharp),
        ],
        if (rec.meterSourced) ...[
          const SizedBox(height: DreamaSpacing.md),
          DreamaInfoNotice(message: s.indicativeOnly, icon: Icons.biotech_sharp),
        ],
        const SizedBox(height: DreamaSpacing.lg),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(DreamaSpacing.lg),
            child: Column(
              children: [
                _readingRow(
                  'Fasting (0 min)',
                  '${rec.baselineMgdl ?? '-'} mg/dL',
                  s.ogttCategoryLabel(rec.baselineCategory),
                ),
                const Divider(height: 24),
                _readingRow(
                  '2-hour (120 min)',
                  '${rec.secondMgdl ?? '-'} mg/dL',
                  s.ogttCategoryLabel(rec.secondCategory),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: DreamaSpacing.s2xl),
        FilledButton(
          key: const Key('ogtt_feed_screening_button'),
          onPressed: () {
            Navigator.of(context).pushReplacement(
              MaterialPageRoute<void>(
                builder: (_) => ScreeningWizardScreen(
                  initialOgttOverall: rec.overallCategory,
                ),
              ),
            );
          },
          child: const Text('Use in full diabetes risk screening'),
        ),
        const SizedBox(height: DreamaSpacing.md),
        OutlinedButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Done'),
        ),
      ],
    );
  }

  Widget _buildAbandonedStep(OgttRecord rec) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'OGTT stopped',
          style: TextStyle(fontSize: 24, fontWeight: FontWeight.w600, color: DreamaColors.ink),
        ),
        const SizedBox(height: DreamaSpacing.md),
        Text(
          'This test was marked stopped (${rec.abandonReason ?? 'other'}). You can start a new OGTT on another morning after fasting 8 to 14 hours.',
          style: const TextStyle(fontSize: 16, color: DreamaColors.mutedText, height: 1.5),
        ),
        const SizedBox(height: DreamaSpacing.s2xl),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Return to Home'),
        ),
      ],
    );
  }

  Widget _readingRow(String label, String value, String category) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(fontSize: 14, color: DreamaColors.mutedText)),
            const SizedBox(height: 2),
            Text(value, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: DreamaColors.ink)),
          ],
        ),
        Text(
          category,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: DreamaColors.ink),
        ),
      ],
    );
  }

  Widget _yesNoRow(String prefix, bool? value, ValueChanged<bool> onChanged, DreamaStrings s) {
    return Row(
      children: [
        Expanded(
          child: DreamaOptionTile(
            key: Key('${prefix}_yes'),
            label: s.yes,
            selected: value == true,
            onTap: () => onChanged(true),
          ),
        ),
        const SizedBox(width: DreamaSpacing.sm),
        Expanded(
          child: DreamaOptionTile(
            key: Key('${prefix}_no'),
            label: s.no,
            selected: value == false,
            onTap: () => onChanged(false),
          ),
        ),
      ],
    );
  }

  Widget _disambiguationBox({
    required String raw,
    required GlucoseUnitType? selected,
    required ValueChanged<GlucoseUnitType> onSelect,
  }) {
    return Container(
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
            'Is this $raw mg/dL or $raw mmol/L?',
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: DreamaColors.ink),
          ),
          const SizedBox(height: DreamaSpacing.sm),
          Row(
            children: [
              Expanded(
                child: DreamaOptionTile(
                  label: '$raw mg/dL',
                  selected: selected == GlucoseUnitType.mgdl,
                  onTap: () => onSelect(GlucoseUnitType.mgdl),
                ),
              ),
              const SizedBox(width: DreamaSpacing.sm),
              Expanded(
                child: DreamaOptionTile(
                  label: '$raw mmol/L',
                  selected: selected == GlucoseUnitType.mmol,
                  onTap: () => onSelect(GlucoseUnitType.mmol),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
