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

    final token = ref.read(sessionProvider).token ?? '';
    final api = ref.read(dreamaApiProvider);
    final unitStr = _confirmedUnit == GlucoseUnitType.mmol ? 'mmol' : 'mgdl';

    try {
      final entry = await api.createGlucoseLog(
        token,
        value: val,
        unit: unitStr,
        context: _context,
        loggedAt: DateTime.now().toUtc(),
      );
      ref.read(sessionProvider.notifier).prependGlucoseLog(entry);
      if (!mounted) return;

      if (entry.flagged == 'low' || entry.flagged == 'very_high') {
        final alertType = entry.flagged == 'low' ? 'hypoglycemia' : 'severe_hyperglycemia';
        Navigator.of(context).pushReplacement(
          MaterialPageRoute<void>(
            builder: (_) => ScreeningResultScreen(
              result: ScreeningResult.alert(alertType, 'drid-2.0.0', source: 'server'),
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
      appBar: AppBar(title: Text(s.logBloodSugarCta)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(DreamaSpacing.s2xl),
          children: [
            DreamaFieldLabel(
              'Blood sugar reading',
              helper: 'Unit (mmol/L or mg/dL) is detected automatically from the number',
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
                      'Is this $raw mg/dL or $raw mmol/L?',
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
            const DreamaFieldLabel('When was this reading taken?'),
            for (final ctx in const ['fasting', 'after_meal', 'random', 'bedtime']) ...[
              DreamaOptionTile(
                key: Key('ctx_$ctx'),
                label: s.glucoseContextLabel(ctx),
                selected: _context == ctx,
                onTap: () => setState(() => _context = ctx),
              ),
              const SizedBox(height: DreamaSpacing.sm),
            ],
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
