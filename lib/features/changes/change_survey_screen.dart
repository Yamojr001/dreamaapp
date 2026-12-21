import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/dreama_theme.dart';
import '../../data/models/api_models.dart';
import '../shared/app_providers.dart';
import '../shared/dreama_widgets.dart';
import 'share_with_doctor_screen.dart';

class _StepSpec {
  const _StepSpec({
    required this.key,
    required this.isMulti,
    this.isNote = false,
    this.options = const [],
    this.exclusiveOption = 'none',
    this.hasMedSubtitle = false,
  });

  final String key;
  final bool isMulti;
  final bool isNote;
  final List<String> options;
  final String exclusiveOption;
  final bool hasMedSubtitle;
}

/// Implements Stitch #48 ("Change check-in: Medicines") + Opening + C1..C12 + Closing screen.
class ChangeSurveyScreen extends ConsumerStatefulWidget {
  const ChangeSurveyScreen({super.key, required this.event});

  final ChangeEventRecord event;

  @override
  ConsumerState<ChangeSurveyScreen> createState() => _ChangeSurveyScreenState();
}

class _ChangeSurveyScreenState extends ConsumerState<ChangeSurveyScreen> {
  final DateTime _startedAt = DateTime.now();
  String _phase = 'opening'; // opening | steps | closing
  int _stepIndex = 0;
  final Map<String, dynamic> _answers = {};
  final _noteCtrl = TextEditingController();
  String _closingKey = 'default_added_to_history';
  bool _hasDoctorShare = false;
  bool _retestNoted = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _noteCtrl.dispose();
    super.dispose();
  }

  List<_StepSpec> _buildSteps(bool isMale) {
    final hasWeight = widget.event.signals.any((s) => s.name == 'weight');
    return [
      const _StepSpec(key: 'when_started', isMulti: false, options: ['this_week', 'one_to_four_weeks', 'over_a_month', 'not_sure']),
      const _StepSpec(key: 'expected', isMulti: false, options: ['yes', 'no', 'not_sure']),
      const _StepSpec(
        key: 'measurement',
        isMulti: true,
        options: ['new_device', 'different_lab_or_clinic', 'not_fasted', 'different_time_of_day', 'unsure_if_measured_correctly'],
        exclusiveOption: 'nothing_changed',
      ),
      const _StepSpec(
        key: 'medication',
        isMulti: true,
        hasMedSubtitle: true,
        options: ['started_new', 'stopped', 'changed_dose', 'missed_doses', 'steroids', 'herbal_or_traditional'],
      ),
      const _StepSpec(
        key: 'food_drink',
        isMulti: true,
        options: ['more_sugary_drinks', 'more_sugary_food', 'less_sugar', 'new_diet_plan', 'changed_meal_times', 'fasting_ramadan', 'fasting_other', 'less_food_available'],
      ),
      const _StepSpec(
        key: 'activity',
        isMulti: true,
        options: ['more_exercise', 'less_exercise', 'routine_or_job_change'],
      ),
      if (hasWeight)
        const _StepSpec(key: 'weight_intent', isMulti: false, options: ['on_purpose', 'not_on_purpose', 'not_sure']),
      _StepSpec(
        key: 'health_stress',
        isMulti: true,
        options: [
          'recent_illness_or_infection',
          'injury_or_surgery',
          'hospital_stay',
          'poor_sleep',
          'high_stress_or_loss',
          if (!isMale) 'new_pregnancy',
        ],
      ),
      const _StepSpec(
        key: 'environment',
        isMulti: true,
        options: ['moved_home_or_city', 'travelled', 'very_hot_weather', 'harmattan_or_cold_dry_weather', 'changed_drinking_water_or_less_water', 'new_work_schedule'],
      ),
      const _StepSpec(key: 'habits', isMulti: true, options: ['started_smoking', 'quit_smoking', 'other_habit_changed']),
      const _StepSpec(key: 'feeling', isMulti: false, options: ['better', 'same', 'worse', 'not_sure']),
      const _StepSpec(key: 'note', isMulti: false, isNote: true),
    ];
  }

  void _toggleMulti(String key, String opt, String exclusiveOpt) {
    final current = List<String>.from((_answers[key] as List?) ?? const []);
    if (opt == exclusiveOpt || opt == 'not_sure') {
      _answers[key] = current.contains(opt) ? <String>[] : <String>[opt];
    } else {
      current.remove(exclusiveOpt);
      current.remove('not_sure');
      if (current.contains(opt)) {
        current.remove(opt);
      } else {
        current.add(opt);
      }
      _answers[key] = current;
    }
    setState(() {});
  }

  Future<void> _submit() async {
    final token = ref.read(sessionProvider).token;
    if (token == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final elapsed = DateTime.now().difference(_startedAt).inSeconds.clamp(1, 3600);
      final res = await ref.read(dreamaApiProvider).respondChangeEvent(
            token,
            widget.event.id,
            answers: _answers,
            note: _noteCtrl.text.trim(),
            responseSeconds: elapsed,
          );
      if (!mounted) return;
      setState(() {
        _closingKey = res.closingMessageKey;
        _hasDoctorShare = res.hasActiveDoctorShare;
        _phase = 'closing';
      });
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _snooze() async {
    final token = ref.read(sessionProvider).token;
    if (token != null) {
      await ref.read(dreamaApiProvider).snoozeChangeEvent(token, widget.event.id);
    }
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _turnOff() async {
    final token = ref.read(sessionProvider).token;
    if (token != null) {
      await ref.read(dreamaApiProvider).dismissChangeEvent(token, widget.event.id, turnOff: true);
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(stringsProvider);
    final isMale = ref.watch(sessionProvider).user?.gender == 'male';
    final steps = _buildSteps(isMale);

    if (_phase == 'opening') {
      final sig = widget.event.signals.isNotEmpty ? widget.event.signals.first : null;
      return Scaffold(
        appBar: AppBar(title: Text(s.myChangesTitle)),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(DreamaSpacing.s2xl),
            children: [
              Text(s.pendingCheckinTitle, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w600, color: DreamaColors.ink)),
              const SizedBox(height: DreamaSpacing.sm),
              Text(s.pendingCheckinBody, style: const TextStyle(fontSize: 15, color: DreamaColors.mutedText, height: 1.45)),
              if (sig != null) ...[
                const SizedBox(height: DreamaSpacing.lg),
                DreamaInfoNotice(
                  message: '${sig.name.replaceAll('_', ' ')}: ${sig.fromValue.round()} → ${sig.toValue.round()} ${sig.unit ?? ''}',
                ),
              ],
              const SizedBox(height: DreamaSpacing.s2xl),
              FilledButton(
                key: const Key('survey_opening_yes'),
                onPressed: () => setState(() => _phase = 'steps'),
                child: Text(s.pendingYesCta),
              ),
              const SizedBox(height: DreamaSpacing.sm),
              OutlinedButton(onPressed: _snooze, child: Text(s.pendingNotNowCta)),
              const SizedBox(height: DreamaSpacing.sm),
              TextButton(onPressed: _turnOff, child: Text(s.pendingTurnOffCta)),
            ],
          ),
        ),
      );
    }

    if (_phase == 'closing') {
      return Scaffold(
        appBar: AppBar(title: Text(s.myChangesTitle)),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(DreamaSpacing.s2xl),
            children: [
              Text(s.surveyClosingMessage(_closingKey), key: const Key('survey_closing_message'), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: DreamaColors.ink)),
              if (_retestNoted) ...[
                const SizedBox(height: DreamaSpacing.md),
                const DreamaInfoNotice(message: 'Re-test reminder noted for 7 to 14 days.'),
              ],
              const SizedBox(height: DreamaSpacing.s2xl),
              if (_hasDoctorShare) ...[
                FilledButton(
                  onPressed: () {
                    Navigator.of(context).pushReplacement(
                      MaterialPageRoute<void>(builder: (_) => const ShareWithDoctorScreen()),
                    );
                  },
                  child: Text(s.shareDoctorTitle),
                ),
                const SizedBox(height: DreamaSpacing.sm),
              ],
              OutlinedButton(
                onPressed: () => setState(() => _retestNoted = true),
                child: const Text('Book a re-test reminder'),
              ),
              const SizedBox(height: DreamaSpacing.sm),
              FilledButton(
                key: const Key('survey_closing_done'),
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Done'),
              ),
            ],
          ),
        ),
      );
    }

    final step = steps[_stepIndex];
    final selectedMulti = List<String>.from((_answers[step.key] as List?) ?? const []);

    return Scaffold(
      appBar: AppBar(
        title: Text(s.surveyStepOf(_stepIndex + 1, steps.length)),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_sharp),
          onPressed: () {
            if (_stepIndex == 0) {
              setState(() => _phase = 'opening');
            } else {
              setState(() => _stepIndex -= 1);
            }
          },
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(DreamaSpacing.s2xl),
          children: [
            Text(s.surveyQuestionTitle(step.key), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600, color: DreamaColors.ink)),
            if (step.hasMedSubtitle) ...[
              const SizedBox(height: DreamaSpacing.xs),
              Text(s.surveyMedSubtitle, style: const TextStyle(fontSize: 14, color: DreamaColors.mutedText)),
            ],
            const SizedBox(height: DreamaSpacing.lg),
            if (step.isNote)
              TextField(
                controller: _noteCtrl,
                maxLength: 200,
                maxLines: 4,
                decoration: InputDecoration(hintText: s.surveyQuestionTitle('note')),
              )
            else if (!step.isMulti)
              for (final opt in step.options) ...[
                DreamaOptionTile(
                  key: Key('survey_opt_${step.key}_$opt'),
                  label: s.surveyOptionLabel(opt),
                  selected: _answers[step.key] == opt,
                  onTap: () => setState(() => _answers[step.key] = opt),
                ),
                const SizedBox(height: DreamaSpacing.sm),
              ]
            else
              for (final opt in [...step.options, step.exclusiveOption, 'not_sure']) ...[
                DreamaOptionTile(
                  key: Key('survey_opt_${step.key}_$opt'),
                  label: s.surveyOptionLabel(opt),
                  selected: selectedMulti.contains(opt),
                  onTap: () => _toggleMulti(step.key, opt, step.exclusiveOption),
                ),
                const SizedBox(height: DreamaSpacing.sm),
              ],
            if (_error != null) ...[
              const SizedBox(height: DreamaSpacing.md),
              DreamaErrorBanner(message: _error!),
            ],
            const SizedBox(height: DreamaSpacing.xl),
            Row(
              children: [
                TextButton(
                  onPressed: _busy
                      ? null
                      : () {
                          if (_stepIndex < steps.length - 1) {
                            setState(() => _stepIndex += 1);
                          } else {
                            _submit();
                          }
                        },
                  child: Text(s.skipCta),
                ),
                const Spacer(),
                SizedBox(
                  width: 160,
                  child: FilledButton(
                    key: const Key('survey_next_button'),
                    onPressed: _busy
                        ? null
                        : () {
                            if (_stepIndex < steps.length - 1) {
                              setState(() => _stepIndex += 1);
                            } else {
                              _submit();
                            }
                          },
                    child: Text(_stepIndex == steps.length - 1 ? s.saveReadingCta : s.continueCta),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
