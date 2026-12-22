import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/dreama_theme.dart';
import '../../domain/drid/glucose_unit.dart';
import '../../domain/drid/screening_models.dart';
import '../screening/screening_result_screen.dart';
import '../shared/app_providers.dart';
import '../shared/dreama_widgets.dart';

class LogBloodSugarScreen extends ConsumerStatefulWidget {
  const LogBloodSugarScreen({super.key});

  @override
  ConsumerState<LogBloodSugarScreen> createState() => _LogBloodSugarScreenState();
}

class _LogBloodSugarScreenState extends ConsumerState<LogBloodSugarScreen> {
  final _valueCtrl = TextEditingController();
  GlucoseUnitDetection? _detected;
  GlucoseUnitType? _confirmedUnit;
  String _context = 'fasting';
  String _readingSource = 'meter';
  final Set<String> _contextChips = {};
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _valueCtrl.dispose();
    super.dispose();
  }

  void _onValueChanged(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      setState(() {
        _detected = null;
        _confirmedUnit = null;
        _error = null;
      });
      return;
    }
    final parsed = double.tryParse(trimmed);
    if (parsed == null || parsed <= 0) {
      setState(() {
        _detected = null;
        _confirmedUnit = null;
      });
      return;
    }
    final det = GlucoseUnit.detect(parsed);
    setState(() {
      _detected = det;
      _error = null;
      if (det == GlucoseUnitDetection.mmol) {
        _confirmedUnit = GlucoseUnitType.mmol;
      } else if (det == GlucoseUnitDetection.mgdl) {
        _confirmedUnit = GlucoseUnitType.mgdl;
      } else {
        _confirmedUnit = null;
      }
    });
  }

  Future<void> _save() async {
    final raw = _valueCtrl.text.trim();
    final val = double.tryParse(raw);
    if (val == null || val < 1) {
      setState(() => _error = 'Enter your blood sugar reading.');
      return;
    }
    if (_confirmedUnit == null) {
      setState(() => _error = 'Select whether $raw is in mg/dL or mmol/L.');
      return;
    }
    final mgdl = GlucoseUnit.toMgdl(raw, _confirmedUnit!);
    if (!GlucoseUnit.plausible(mgdl)) {
      setState(
        () => _error =
            'Check your reading: after unit conversion it must be between 20 and 600 mg/dL (1.2 to 33.3 mmol/L).',
      );
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });

    final unitStr = _confirmedUnit == GlucoseUnitType.mmol ? 'mmol' : 'mgdl';

    try {
      final entry = await ref.read(sessionProvider.notifier).logGlucose(
            value: val,
            unit: unitStr,
            context: _context,
            readingSource: _readingSource,
            contextChips: _contextChips.toList(),
            loggedAt: ref.read(clockProvider)().toUtc(),
          );
      if (!mounted) return;

      if (entry.flagged == 'low' || entry.flagged == 'very_high') {
        final rules = await ref.read(rulesCacheRepositoryProvider).loadLocal();
        if (!mounted) return;
        final alertType = entry.flagged == 'low'
            ? (entry.valueMgdl < rules.ruleSet.severeLowAlertMgdl ? 'severe_hypoglycemia' : 'hypoglycemia')
            : 'severe_hyperglycemia';
        Navigator.of(context).pushReplacement(
          MaterialPageRoute<void>(
            builder: (_) => ScreeningResultScreen(
              result: ScreeningResult.alert(
                alertType,
                'drid-2.0.0',
                source: entry.pendingSync ? 'device' : 'server',
              ),
            ),
          ),
        );
        return;
      }

      Navigator.of(context).pop(entry);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(stringsProvider);
    final raw = _valueCtrl.text.trim();

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            const DreamaBrandLogo(size: 26, borderRadius: 6),
            const SizedBox(width: DreamaSpacing.sm),
            Expanded(child: Text(s.logBloodSugarCta)),
          ],
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(DreamaSpacing.s2xl),
          children: [
            DreamaFieldLabel(
              s.bloodSugarReadingLabel,
              helper: s.bloodSugarUnitHelper,
            ),
            TextField(
              key: const Key('monitor_glucose_input'),
              controller: _valueCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                hintText: 'e.g. 6.2 or 112',
                suffixText: _confirmedUnit == GlucoseUnitType.mmol
                    ? 'mmol/L'
                    : (_confirmedUnit == GlucoseUnitType.mgdl ? 'mg/dL' : null),
              ),
              onChanged: _onValueChanged,
            ),
            if (_detected == GlucoseUnitDetection.ambiguous) ...[
              const SizedBox(height: DreamaSpacing.md),
              Container(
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
                      s.ambiguousGlucosePrompt(raw),
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: DreamaColors.ink),
                    ),
                    const SizedBox(height: DreamaSpacing.sm),
                    Row(
                      children: [
                        Expanded(
                          child: DreamaOptionTile(
                            label: '$raw mg/dL',
                            selected: _confirmedUnit == GlucoseUnitType.mgdl,
                            onTap: () => setState(() => _confirmedUnit = GlucoseUnitType.mgdl),
                          ),
                        ),
                        const SizedBox(width: DreamaSpacing.sm),
                        Expanded(
                          child: DreamaOptionTile(
                            label: '$raw mmol/L',
                            selected: _confirmedUnit == GlucoseUnitType.mmol,
                            onTap: () => setState(() => _confirmedUnit = GlucoseUnitType.mmol),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: DreamaSpacing.s2xl),
            DreamaFieldLabel(s.whenReadingTaken),
            for (final ctx in const ['fasting', 'after_meal', 'random', 'bedtime']) ...[
              DreamaOptionTile(
                key: Key('ctx_$ctx'),
                label: s.glucoseContextLabel(ctx),
                selected: _context == ctx,
                onTap: () => setState(() => _context = ctx),
              ),
              const SizedBox(height: DreamaSpacing.sm),
            ],
            const SizedBox(height: DreamaSpacing.lg),
            DreamaFieldLabel(s.readingSourceQ),
            Row(
              children: [
                Expanded(
                  child: DreamaOptionTile(
                    label: s.sourceMeter,
                    selected: _readingSource == 'meter',
                    onTap: () => setState(() => _readingSource = 'meter'),
                  ),
                ),
                const SizedBox(width: DreamaSpacing.sm),
                Expanded(
                  child: DreamaOptionTile(
                    label: s.sourceLab,
                    selected: _readingSource == 'laboratory',
                    onTap: () => setState(() => _readingSource = 'laboratory'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: DreamaSpacing.lg),
            DreamaFieldLabel(s.readingChipsLabel),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                for (final chip in const ['new_meter', 'not_fasted', 'ill_today', 'stressed', 'travelled'])
                  FilterChip(
                    key: Key('glucose_chip_$chip'),
                    label: Text(s.chipLabel(chip)),
                    selected: _contextChips.contains(chip),
                    onSelected: (selected) {
                      setState(() {
                        if (selected) {
                          _contextChips.add(chip);
                        } else {
                          _contextChips.remove(chip);
                        }
                      });
                    },
                  ),
              ],
            ),
            if (_error != null) ...[
              const SizedBox(height: DreamaSpacing.lg),
              DreamaErrorBanner(message: _error!),
            ],
            const SizedBox(height: DreamaSpacing.s2xl),
            FilledButton(
              key: const Key('save_glucose_log_button'),
              onPressed: _saving ? null : _save,
              child: _saving
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2, color: DreamaColors.onDuskIndigo),
                    )
                  : Text(s.saveReadingCta),
            ),
          ],
        ),
      ),
    );
  }
}
