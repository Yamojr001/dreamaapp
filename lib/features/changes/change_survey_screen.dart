import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/dreama_theme.dart';
import '../../data/local/checkup_schedule_store.dart';
import '../../data/models/api_models.dart';
import '../reminders/checkup_schedule_sheet.dart';
import '../shared/app_providers.dart';
import '../shared/dreama_widgets.dart';
import 'share_with_doctor_screen.dart';

class _QuestionSectionSpec {
  const _QuestionSectionSpec({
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

/// Full, scrollable actual form for Dreama Change Check-in Survey (C1..C12).
/// Displays all relevant sections on one clean clinical form so users can review,
/// answer what applies (every question optional), and submit in one pass.
class ChangeSurveyScreen extends ConsumerStatefulWidget {
  const ChangeSurveyScreen({super.key, required this.event});

  final ChangeEventRecord event;

  @override
  ConsumerState<ChangeSurveyScreen> createState() => _ChangeSurveyScreenState();
}

class _ChangeSurveyScreenState extends ConsumerState<ChangeSurveyScreen> {
  final _formKey = GlobalKey<FormState>();
  final DateTime _startedAt = DateTime.now();
  bool _submitted = false;
  final Map<String, dynamic> _answers = {};
  final _noteCtrl = TextEditingController();
  bool _contextConsentChecked = true;
  String _closingKey = 'default_added_to_history';
  bool _hasDoctorShare = false;
  CheckupSchedule? _bookedReminder;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _noteCtrl.dispose();
    super.dispose();
  }

  List<_QuestionSectionSpec> _buildSections(bool isMale) {
    final hasWeight = widget.event.signals.any((s) => s.name == 'weight' || s.name == 'bmi_category');
    return [
      const _QuestionSectionSpec(
        key: 'when_started',
        isMulti: false,
        options: ['this_week', 'one_to_four_weeks', 'over_a_month', 'not_sure'],
      ),
      const _QuestionSectionSpec(
        key: 'expected',
        isMulti: false,
        options: ['yes', 'no', 'not_sure'],
      ),
      const _QuestionSectionSpec(
        key: 'measurement',
        isMulti: true,
        options: [
          'new_device',
          'different_lab_or_clinic',
          'not_fasted',
          'different_time_of_day',
          'unsure_if_measured_correctly',
        ],
        exclusiveOption: 'nothing_changed',
      ),
      const _QuestionSectionSpec(
        key: 'medication',
        isMulti: true,
        hasMedSubtitle: true,
        options: [
          'started_new',
          'stopped',
          'changed_dose',
          'missed_doses',
          'steroids',
          'herbal_or_traditional',
        ],
      ),
      const _QuestionSectionSpec(
        key: 'food_drink',
        isMulti: true,
        options: [
          'more_sugary_drinks',
          'more_sugary_food',
          'less_sugar',
          'new_diet_plan',
          'changed_meal_times',
          'fasting_ramadan',
          'fasting_other',
          'less_food_available',
        ],
      ),
      const _QuestionSectionSpec(
        key: 'activity',
        isMulti: true,
        options: ['more_exercise', 'less_exercise', 'routine_or_job_change'],
      ),
      if (hasWeight)
        const _QuestionSectionSpec(
          key: 'weight_intent',
          isMulti: false,
          options: ['on_purpose', 'not_on_purpose', 'not_sure'],
        ),
      _QuestionSectionSpec(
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
      const _QuestionSectionSpec(
        key: 'environment',
        isMulti: true,
        options: [
          'moved_home_or_city',
          'travelled',
          'very_hot_weather',
          'harmattan_or_cold_dry_weather',
          'changed_drinking_water_or_less_water',
          'new_work_schedule',
        ],
      ),
      const _QuestionSectionSpec(
        key: 'habits',
        isMulti: true,
        options: ['started_smoking', 'quit_smoking', 'other_habit_changed'],
      ),
      const _QuestionSectionSpec(
        key: 'feeling',
        isMulti: false,
        options: ['better', 'same', 'worse', 'not_sure'],
      ),
      const _QuestionSectionSpec(key: 'note', isMulti: false, isNote: true),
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
    final session = ref.read(sessionProvider);
    final token = session.token;
    if (token == null) return;

    if (session.user?.contextSurveyConsented != true && !_contextConsentChecked) {
      setState(() => _error = ref.read(stringsProvider).contextConsentBody);
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (session.user?.contextSurveyConsented != true && _contextConsentChecked) {
        await ref.read(sessionProvider.notifier).recordContextConsent(accepted: true);
      }
      final elapsed = DateTime.now().difference(_startedAt).inSeconds.clamp(1, 3600);
      final res = await ref.read(dreamaApiProvider).respondChangeEvent(
            token,
            widget.event.id,
            answers: _answers,
            note: _noteCtrl.text.trim(),
            responseSeconds: elapsed,
          );
      ref.read(sessionProvider.notifier).clearPendingChangeEvent();
      if (!mounted) return;
      setState(() {
        _closingKey = res.closingMessageKey;
        _hasDoctorShare = res.hasActiveDoctorShare;
        _submitted = true;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _snooze() async {
    await ref.read(sessionProvider.notifier).snoozePendingChangeEvent(widget.event.id);
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _turnOff() async {
    await ref.read(sessionProvider.notifier).dismissPendingChangeEvent(widget.event.id, turnOff: true);
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _openRetestSchedule() async {
    final saved = await showCheckupScheduleSheet(
      context,
      ref,
      initialOverride: CheckupSchedule.fromPreset(
        CheckupPreset.custom,
        customValue: 2,
        customUnit: CheckupUnit.weeks,
        now: ref.read(clockProvider)(),
      ),
    );
    if (saved != null && saved.enabled && mounted) {
      setState(() => _bookedReminder = saved);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(stringsProvider);
    final session = ref.watch(sessionProvider);
    final isMale = session.user?.gender == 'male';
    final needsConsent = session.user?.contextSurveyConsented != true;
    final sections = _buildSections(isMale);

    if (_submitted) {
      return Scaffold(
        appBar: AppBar(
          title: Row(
            children: [
              const DreamaBrandLogo(size: 26, borderRadius: 6),
              const SizedBox(width: DreamaSpacing.sm),
              Expanded(child: Text(s.surveyFormTitle)),
            ],
          ),
        ),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(DreamaSpacing.s2xl),
            children: [
              Text(
                s.surveyClosingMessage(_closingKey),
                key: const Key('survey_closing_message'),
                style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600, color: DreamaColors.ink, height: 1.3),
              ),
              if (_bookedReminder != null && _bookedReminder!.nextDueAt != null) ...[
                const SizedBox(height: DreamaSpacing.md),
                DreamaInfoNotice(
                  icon: Icons.event_repeat_sharp,
                  message:
                      '${s.scheduleSavedMsg} ${s.scheduleSummaryLabel(_bookedReminder!.intervalValue, _bookedReminder!.intervalUnit.name)} (${formatShortDateTime(_bookedReminder!.nextDueAt!)})',
                ),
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
                key: const Key('survey_book_retest_button'),
                onPressed: _openRetestSchedule,
                child: Text(s.bookRetestReminderCta),
              ),
              const SizedBox(height: DreamaSpacing.sm),
              FilledButton(
                key: const Key('survey_closing_done'),
                onPressed: () => Navigator.of(context).pop(),
                child: Text(s.doneCta),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            const DreamaBrandLogo(size: 26, borderRadius: 6),
            const SizedBox(width: DreamaSpacing.sm),
            Expanded(child: Text(s.surveyFormTitle)),
          ],
        ),
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(DreamaSpacing.lg),
            children: [
              // Header card showing what changed + quick skip/turn-off controls
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(DreamaSpacing.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        s.pendingCheckinTitle,
                        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: DreamaColors.ink),
                      ),
                      const SizedBox(height: DreamaSpacing.xs),
                      Text(
                        s.surveyFormIntro,
                        style: const TextStyle(fontSize: 14, color: DreamaColors.mutedText, height: 1.45),
                      ),
                      if (widget.event.signals.isNotEmpty) ...[
                        const SizedBox(height: DreamaSpacing.md),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(DreamaSpacing.md),
                          decoration: BoxDecoration(
                            color: DreamaColors.duskIndigoTint,
                            border: Border.all(color: DreamaColors.duskIndigo),
                            borderRadius: BorderRadius.circular(DreamaRadius.standard),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              for (final sig in widget.event.signals)
                                Text(
                                  describeChangeSignal(sig),
                                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: DreamaColors.ink),
                                ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: DreamaSpacing.sm),
                      Wrap(
                        spacing: 8,
                        children: [
                          TextButton(onPressed: _snooze, child: Text(s.pendingNotNowCta)),
                          TextButton(onPressed: _turnOff, child: Text(s.pendingTurnOffCta)),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              if (needsConsent) ...[
                const SizedBox(height: DreamaSpacing.md),
                Card(
                  child: CheckboxListTile(
                    key: const Key('survey_consent_checkbox'),
                    value: _contextConsentChecked,
                    onChanged: (v) => setState(() => _contextConsentChecked = v ?? false),
                    title: Text(s.contextConsentTitle, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                    subtitle: Text(s.contextConsentBody, style: const TextStyle(fontSize: 12, color: DreamaColors.mutedText)),
                    controlAffinity: ListTileControlAffinity.leading,
                  ),
                ),
              ],
              const SizedBox(height: DreamaSpacing.md),

              // All C1..C12 sections rendered as a real complete clinical form
              for (var i = 0; i < sections.length; i++) ...[
                _buildSectionCard(s, i + 1, sections[i]),
                const SizedBox(height: DreamaSpacing.md),
              ],

              if (_error != null) ...[
                DreamaErrorBanner(message: _error!),
                const SizedBox(height: DreamaSpacing.md),
              ],

              FilledButton(
                key: const Key('survey_submit_button'),
                onPressed: _busy ? null : _submit,
                child: _busy
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2, color: DreamaColors.onDuskIndigo),
                      )
                    : Text(s.surveySubmitFormCta),
              ),
              const SizedBox(height: DreamaSpacing.lg),
              DreamaDisclaimerText(s.disclaimer),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSectionCard(dynamic s, int number, _QuestionSectionSpec spec) {
    final rawVal = _answers[spec.key];
    final selectedMulti = rawVal is List ? List<String>.from(rawVal) : const <String>[];

    return Card(
      key: Key('survey_section_${spec.key}'),
      child: Padding(
        padding: const EdgeInsets.all(DreamaSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '$number. ${s.surveyQuestionTitle(spec.key)}',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: DreamaColors.ink),
            ),
            if (spec.hasMedSubtitle) ...[
              const SizedBox(height: 4),
              Text(
                s.surveyMedSubtitle as String,
                style: const TextStyle(fontSize: 13, color: DreamaColors.mutedText),
              ),
            ],
            const SizedBox(height: DreamaSpacing.md),
            if (spec.isNote)
              TextFormField(
                key: const Key('survey_note_input'),
                controller: _noteCtrl,
                maxLength: 200,
                maxLines: 3,
                decoration: InputDecoration(hintText: s.surveyQuestionTitle('note') as String),
              )
            else if (!spec.isMulti)
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final opt in spec.options)
                    ChoiceChip(
                      key: Key('survey_opt_${spec.key}_$opt'),
                      label: Text(s.surveyOptionLabel(opt) as String),
                      selected: _answers[spec.key] == opt,
                      onSelected: (sel) => setState(() {
                        if (sel) {
                          _answers[spec.key] = opt;
                        } else {
                          _answers.remove(spec.key);
                        }
                      }),
                    ),
                ],
              )
            else
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final opt in [...spec.options, spec.exclusiveOption, 'not_sure'])
                    FilterChip(
                      key: Key('survey_opt_${spec.key}_$opt'),
                      label: Text(s.surveyOptionLabel(opt) as String),
                      selected: selectedMulti.contains(opt),
                      onSelected: (_) => _toggleMulti(spec.key, opt, spec.exclusiveOption),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
