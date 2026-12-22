import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/dreama_theme.dart';
import '../../data/local/checkup_schedule_store.dart';
import '../../data/models/api_models.dart';
import '../changes/change_survey_screen.dart';
import '../shared/app_providers.dart';
import '../shared/dreama_widgets.dart';

String formatShortDateTime(DateTime dt) {
  final l = dt.toLocal();
  const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  final h = l.hour.toString().padLeft(2, '0');
  final m = l.minute.toString().padLeft(2, '0');
  return '${l.day} ${months[l.month - 1]} ${l.year} · $h:$m';
}

String describeChangeSignal(ChangeSignal sig) {
  final label = switch (sig.name) {
    'fasting_glucose' => 'Fasting glucose',
    'hba1c' => 'HbA1c',
    'weight' => 'Weight',
    'bmi_category' => 'BMI',
    'systolic_bp' => 'Blood pressure (systolic)',
    'risk_tier' => 'Risk tier',
    _ => sig.name.replaceAll('_', ' '),
  };
  final fromStr = sig.fromValue == sig.fromValue.roundToDouble()
      ? sig.fromValue.round().toString()
      : sig.fromValue.toStringAsFixed(1);
  final toStr = sig.toValue == sig.toValue.roundToDouble()
      ? sig.toValue.round().toString()
      : sig.toValue.toStringAsFixed(1);
  final unit = (sig.unit != null && sig.unit!.isNotEmpty) ? ' ${sig.unit}' : '';
  return '$label: $fromStr → $toStr$unit';
}

/// Automatic pop-up shown when Dreama detects a sudden change in records.
/// Calm wording, never says "spike" or "danger", optional at every step.
Future<void> showChangeDetectedPopup(
  BuildContext context,
  WidgetRef ref,
  ChangeEventRecord event,
) async {
  final s = ref.read(stringsProvider);
  final action = await showDialog<String>(
    context: context,
    barrierDismissible: true,
    builder: (dialogCtx) => AlertDialog(
      key: const Key('change_detected_popup'),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      title: Row(
        children: [
          const DreamaBrandLogo(size: 32, borderRadius: 6),
          const SizedBox(width: DreamaSpacing.sm),
          Expanded(
            child: Text(
              s.pendingCheckinTitle,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: DreamaColors.ink),
            ),
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              s.pendingCheckinBody,
              style: const TextStyle(fontSize: 14, color: DreamaColors.mutedText, height: 1.45),
            ),
            if (event.signals.isNotEmpty) ...[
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
                    for (final sig in event.signals)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text(
                          describeChangeSignal(sig),
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: DreamaColors.ink,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
      actionsAlignment: MainAxisAlignment.end,
      actions: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            FilledButton(
              key: const Key('popup_change_yes'),
              onPressed: () => Navigator.of(dialogCtx).pop('yes'),
              child: Text(s.popupFillSurveyCta),
            ),
            const SizedBox(height: DreamaSpacing.xs),
            OutlinedButton(
              key: const Key('popup_change_snooze'),
              onPressed: () => Navigator.of(dialogCtx).pop('snooze'),
              child: Text(s.pendingNotNowCta),
            ),
            TextButton(
              key: const Key('popup_change_turn_off'),
              onPressed: () => Navigator.of(dialogCtx).pop('turn_off'),
              child: Text(s.pendingTurnOffCta),
            ),
          ],
        ),
      ],
    ),
  );

  if (!context.mounted) return;
  if (action == 'yes') {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => ChangeSurveyScreen(event: event)),
    );
  } else if (action == 'snooze') {
    await ref.read(sessionProvider.notifier).snoozePendingChangeEvent(event.id);
  } else if (action == 'turn_off') {
    await ref.read(sessionProvider.notifier).dismissPendingChangeEvent(event.id, turnOff: true);
  }
}

/// Automatic pop-up shown when a scheduled checkup reminder is due.
Future<void> showCheckupDuePopup(
  BuildContext context,
  WidgetRef ref,
  CheckupSchedule schedule, {
  required VoidCallback onStartScreening,
  required VoidCallback onLogBloodSugar,
}) async {
  final s = ref.read(stringsProvider);
  final summary = s.scheduleSummaryLabel(schedule.intervalValue, schedule.intervalUnit.name);

  final action = await showDialog<String>(
    context: context,
    barrierDismissible: true,
    builder: (dialogCtx) => AlertDialog(
      key: const Key('checkup_due_popup'),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      title: Row(
        children: [
          const DreamaBrandLogo(size: 32, borderRadius: 6),
          const SizedBox(width: DreamaSpacing.sm),
          Expanded(
            child: Text(
              s.scheduleDueTitle,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: DreamaColors.ink),
            ),
          ),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: DreamaColors.duskIndigoTint,
              borderRadius: BorderRadius.circular(DreamaRadius.standard),
            ),
            child: Text(
              '$summary · ${schedule.formattedTime()}',
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: DreamaColors.duskIndigo),
            ),
          ),
          const SizedBox(height: DreamaSpacing.md),
          Text(
            s.scheduleDueBody,
            style: const TextStyle(fontSize: 14, color: DreamaColors.mutedText, height: 1.45),
          ),
        ],
      ),
      actions: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            FilledButton(
              key: const Key('popup_checkup_screen'),
              onPressed: () => Navigator.of(dialogCtx).pop('screen'),
              child: Text(s.startScreeningCta),
            ),
            const SizedBox(height: DreamaSpacing.xs),
            OutlinedButton(
              key: const Key('popup_checkup_log'),
              onPressed: () => Navigator.of(dialogCtx).pop('log'),
              child: Text(s.scheduleLogSugarCta),
            ),
            const SizedBox(height: DreamaSpacing.xs),
            Row(
              children: [
                Expanded(
                  child: TextButton(
                    key: const Key('popup_checkup_snooze'),
                    onPressed: () => Navigator.of(dialogCtx).pop('snooze'),
                    child: Text(s.scheduleSnooze1DayCta),
                  ),
                ),
                Expanded(
                  child: TextButton(
                    key: const Key('popup_checkup_done'),
                    onPressed: () => Navigator.of(dialogCtx).pop('done'),
                    child: Text(s.scheduleMarkDoneCta),
                  ),
                ),
              ],
            ),
          ],
        ),
      ],
    ),
  );

  if (action == 'screen') {
    await ref.read(sessionProvider.notifier).completeCurrentCheckup();
    if (context.mounted) onStartScreening();
  } else if (action == 'log') {
    await ref.read(sessionProvider.notifier).completeCurrentCheckup();
    if (context.mounted) onLogBloodSugar();
  } else if (action == 'snooze') {
    await ref.read(sessionProvider.notifier).snoozeCheckupOneDay();
  } else if (action == 'done') {
    await ref.read(sessionProvider.notifier).completeCurrentCheckup();
  }
}

/// Modal bottom sheet for configuring Checkup Schedule:
/// Daily, Weekly, Monthly, or Custom (number 1..30 + Days / Weeks / Months + reminder time).
Future<CheckupSchedule?> showCheckupScheduleSheet(
  BuildContext context,
  WidgetRef ref, {
  CheckupSchedule? initialOverride,
}) {
  return showModalBottomSheet<CheckupSchedule>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(12)),
    ),
    builder: (_) => _CheckupScheduleSheetContent(initialOverride: initialOverride),
  );
}

class _CheckupScheduleSheetContent extends ConsumerStatefulWidget {
  const _CheckupScheduleSheetContent({this.initialOverride});

  final CheckupSchedule? initialOverride;

  @override
  ConsumerState<_CheckupScheduleSheetContent> createState() => _CheckupScheduleSheetContentState();
}

class _CheckupScheduleSheetContentState extends ConsumerState<_CheckupScheduleSheetContent> {
  late bool _enabled;
  late CheckupPreset _preset;
  late int _intervalValue;
  late CheckupUnit _intervalUnit;
  late int _hour;
  late int _minute;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final cur = widget.initialOverride ?? ref.read(sessionProvider).checkupSchedule;
    _enabled = widget.initialOverride != null ? true : cur.enabled;
    _preset = cur.preset;
    _intervalValue = CheckupSchedule.clampInterval(cur.intervalValue);
    _intervalUnit = cur.intervalUnit;
    _hour = cur.hour;
    _minute = cur.minute;
  }

  void _selectPreset(CheckupPreset p) {
    setState(() {
      _enabled = true;
      _preset = p;
      switch (p) {
        case CheckupPreset.daily:
          _intervalValue = 1;
          _intervalUnit = CheckupUnit.days;
        case CheckupPreset.weekly:
          _intervalValue = 1;
          _intervalUnit = CheckupUnit.weeks;
        case CheckupPreset.monthly:
          _intervalValue = 1;
          _intervalUnit = CheckupUnit.months;
        case CheckupPreset.custom:
          if (_intervalValue == 1 && _intervalUnit == CheckupUnit.days) {
            _intervalValue = 2;
            _intervalUnit = CheckupUnit.weeks;
          }
      }
    });
  }

  CheckupSchedule _buildDraft() {
    final now = ref.read(clockProvider)();
    return CheckupSchedule.fromPreset(
      _preset,
      customValue: _intervalValue,
      customUnit: _intervalUnit,
      hour: _hour,
      minute: _minute,
      enabled: _enabled,
      now: now,
    );
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: _hour, minute: _minute),
    );
    if (picked != null && mounted) {
      setState(() {
        _hour = picked.hour;
        _minute = picked.minute;
      });
    }
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final draft = _buildDraft();
      final saved = await ref.read(sessionProvider.notifier).saveCheckupSchedule(draft);
      if (!mounted) return;
      final s = ref.read(stringsProvider);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(saved.enabled ? s.scheduleSavedMsg : s.scheduleDisabledMsg)),
      );
      Navigator.of(context).pop(saved);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(stringsProvider);
    final preview = _buildDraft();

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(DreamaSpacing.s2xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const DreamaBrandLogo(size: 32, borderRadius: 6),
                const SizedBox(width: DreamaSpacing.sm),
                Expanded(
                  child: Text(
                    s.scheduleTitle,
                    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: DreamaColors.ink),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_sharp),
                ),
              ],
            ),
            const SizedBox(height: DreamaSpacing.xs),
            Text(
              s.scheduleSubtitle,
              style: const TextStyle(fontSize: 14, color: DreamaColors.mutedText, height: 1.4),
            ),
            const SizedBox(height: DreamaSpacing.md),
            SwitchListTile(
              key: const Key('schedule_enable_switch'),
              contentPadding: EdgeInsets.zero,
              title: Text(s.scheduleEnableLabel, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
              value: _enabled,
              onChanged: (v) => setState(() => _enabled = v),
            ),
            if (_enabled) ...[
              const SizedBox(height: DreamaSpacing.sm),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ChoiceChip(
                    key: const Key('schedule_preset_daily'),
                    label: Text(s.schedulePresetDaily),
                    selected: _preset == CheckupPreset.daily,
                    onSelected: (_) => _selectPreset(CheckupPreset.daily),
                  ),
                  ChoiceChip(
                    key: const Key('schedule_preset_weekly'),
                    label: Text(s.schedulePresetWeekly),
                    selected: _preset == CheckupPreset.weekly,
                    onSelected: (_) => _selectPreset(CheckupPreset.weekly),
                  ),
                  ChoiceChip(
                    key: const Key('schedule_preset_monthly'),
                    label: Text(s.schedulePresetMonthly),
                    selected: _preset == CheckupPreset.monthly,
                    onSelected: (_) => _selectPreset(CheckupPreset.monthly),
                  ),
                  ChoiceChip(
                    key: const Key('schedule_preset_custom'),
                    label: Text(s.schedulePresetCustom),
                    selected: _preset == CheckupPreset.custom,
                    onSelected: (_) => _selectPreset(CheckupPreset.custom),
                  ),
                ],
              ),
              if (_preset == CheckupPreset.custom) ...[
                const SizedBox(height: DreamaSpacing.lg),
                // Quick shortcuts: 2 weeks, 4 weeks
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ActionChip(
                      key: const Key('schedule_quick_2w'),
                      label: Text(s.scheduleQuick2Weeks),
                      onPressed: () => setState(() {
                        _intervalValue = 2;
                        _intervalUnit = CheckupUnit.weeks;
                      }),
                    ),
                    ActionChip(
                      key: const Key('schedule_quick_4w'),
                      label: Text(s.scheduleQuick4Weeks),
                      onPressed: () => setState(() {
                        _intervalValue = 4;
                        _intervalUnit = CheckupUnit.weeks;
                      }),
                    ),
                  ],
                ),
                const SizedBox(height: DreamaSpacing.md),
                DreamaFieldLabel(s.scheduleNumberLabel),
                Row(
                  children: [
                    IconButton.outlined(
                      key: const Key('schedule_decrement_button'),
                      onPressed: _intervalValue > 1 ? () => setState(() => _intervalValue -= 1) : null,
                      icon: const Icon(Icons.remove_sharp),
                    ),
                    const SizedBox(width: DreamaSpacing.sm),
                    Expanded(
                      child: DropdownButtonFormField<int>(
                        key: const Key('schedule_interval_dropdown'),
                        initialValue: _intervalValue,
                        decoration: const InputDecoration(
                          contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        ),
                        items: List.generate(
                          30,
                          (i) => DropdownMenuItem<int>(
                            value: i + 1,
                            child: Text('${i + 1}', style: const TextStyle(fontWeight: FontWeight.w600)),
                          ),
                        ),
                        onChanged: (v) {
                          if (v != null) setState(() => _intervalValue = v);
                        },
                      ),
                    ),
                    const SizedBox(width: DreamaSpacing.sm),
                    IconButton.outlined(
                      key: const Key('schedule_increment_button'),
                      onPressed: _intervalValue < 30 ? () => setState(() => _intervalValue += 1) : null,
                      icon: const Icon(Icons.add_sharp),
                    ),
                  ],
                ),
                const SizedBox(height: DreamaSpacing.md),
                DreamaFieldLabel(s.scheduleUnitLabel),
                Row(
                  children: [
                    Expanded(
                      child: DreamaOptionTile(
                        key: const Key('schedule_unit_days'),
                        label: s.scheduleUnitDays,
                        selected: _intervalUnit == CheckupUnit.days,
                        onTap: () => setState(() => _intervalUnit = CheckupUnit.days),
                      ),
                    ),
                    const SizedBox(width: DreamaSpacing.xs),
                    Expanded(
                      child: DreamaOptionTile(
                        key: const Key('schedule_unit_weeks'),
                        label: s.scheduleUnitWeeks,
                        selected: _intervalUnit == CheckupUnit.weeks,
                        onTap: () => setState(() => _intervalUnit = CheckupUnit.weeks),
                      ),
                    ),
                    const SizedBox(width: DreamaSpacing.xs),
                    Expanded(
                      child: DreamaOptionTile(
                        key: const Key('schedule_unit_months'),
                        label: s.scheduleUnitMonths,
                        selected: _intervalUnit == CheckupUnit.months,
                        onTap: () => setState(() => _intervalUnit = CheckupUnit.months),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: DreamaSpacing.lg),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(s.scheduleTimeLabel, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: DreamaColors.ink)),
                        Text(preview.formattedTime(), style: const TextStyle(fontSize: 14, color: DreamaColors.mutedText)),
                      ],
                    ),
                  ),
                  OutlinedButton(
                    key: const Key('schedule_pick_time_button'),
                    style: OutlinedButton.styleFrom(minimumSize: const Size(110, 44)),
                    onPressed: _pickTime,
                    child: Text(preview.formattedTime()),
                  ),
                ],
              ),
              const SizedBox(height: DreamaSpacing.md),
              DreamaInfoNotice(
                icon: Icons.event_repeat_sharp,
                message: preview.nextDueAt != null
                    ? '${s.scheduleSummaryLabel(preview.intervalValue, preview.intervalUnit.name)} · ${formatShortDateTime(preview.nextDueAt!)}'
                    : s.scheduleSummaryLabel(preview.intervalValue, preview.intervalUnit.name),
              ),
            ],
            const SizedBox(height: DreamaSpacing.xl),
            FilledButton(
              key: const Key('schedule_save_button'),
              onPressed: _saving ? null : _save,
              child: Text(s.scheduleSaveCta),
            ),
          ],
        ),
      ),
    );
  }
}
