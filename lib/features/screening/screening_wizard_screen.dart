import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/l10n/dreama_strings.dart';
import '../../core/theme/dreama_theme.dart';
import '../../domain/drid/decimal_math.dart';
import '../../domain/drid/glucose_unit.dart';
import '../../domain/drid/screening_models.dart';
import '../shared/app_providers.dart';
import '../shared/dreama_widgets.dart';
import 'screening_result_screen.dart';

/// Complete Section 3 Risk Screening Wizard (Online: submits validated payload to POST /v1/screenings).
/// Contains ZERO scoring math or hardcoded medical cutoffs:
/// - Unit detection & BMI preview call [GlucoseUnit] / [DecimalMath].
/// - Immediate safety gates (G1, G2, extreme glucose, pregnancy) call [ScoringEngine.checkImmediateGate].
/// - Final score, tier, confidence, and reasons come strictly from Laravel POST /v1/screenings.
class ScreeningWizardScreen extends ConsumerStatefulWidget {
  const ScreeningWizardScreen({
    super.key,
    this.onSwitchToMonitoring,
    this.onCompleted,
    this.initialOgttOverall,
  });

  final VoidCallback? onSwitchToMonitoring;
  final VoidCallback? onCompleted;
  final String? initialOgttOverall;

  @override
  ConsumerState<ScreeningWizardScreen> createState() => _ScreeningWizardScreenState();
}

class _ScreeningWizardScreenState extends ConsumerState<ScreeningWizardScreen> {
  static const int _totalSteps = 8;
  final _scrollController = ScrollController();
  int _step = 0;
  bool _under18Blocked = false;
  bool _submitting = false;
  String? _error;

  // G1 & G2
  bool? _diagnosed;
  final Set<String> _emergencySelected = <String>{};
  bool _emergencyNone = false;

  // R1, R2, R9 (pre-filled from saved profile gender; male never sees pregnancy or female history)
  final _ageCtrl = TextEditingController();
  String? _sex; // 'male' | 'female'
  bool _editingProfileSex = true;
  bool? _pregnantNow;

  // R3, R4
  final _heightCtrl = TextEditingController();
  final _weightCtrl = TextEditingController();
  final _waistCtrl = TextEditingController();
  String _waistUnit = 'cm'; // 'cm' | 'in'

  @override
  void initState() {
    super.initState();
    final savedGender = ref.read(sessionProvider).user?.gender;
    if (savedGender == 'male' || savedGender == 'female') {
      _sex = savedGender;
      _editingProfileSex = false;
    }
  }

  // R5, R10, R8, R11
  String? _familyHistory; // parent_or_sibling | other_relative | none | unknown
  String? _priorHighGlucose; // yes | no | not_sure
  bool? _femaleHistory;
  String? _cardioHistory; // yes | no | not_sure (collect-only)

  // R6, R7
  final _systolicCtrl = TextEditingController();
  final _diastolicCtrl = TextEditingController();
  bool _onBpMedication = false;
  String? _activityBand; // under_60 | 60_to_149 | 150_plus

  // L1-L6
  final _glucoseCtrl = TextEditingController();
  GlucoseUnitDetection? _detectedGlucose;
  GlucoseUnitType? _confirmedGlucoseUnit;
  bool? _fasted8h;
  final _hba1cCtrl = TextEditingController();
  final _labDateCtrl = TextEditingController();
  bool? _readingContextIssue;
  String? _readingSource; // laboratory | meter

  // S1-S3
  final Set<String> _classicSymptoms = <String>{};
  final Set<String> _supportingSymptoms = <String>{};
  bool? _suddenOnset;

  @override
  void dispose() {
    _scrollController.dispose();
    _ageCtrl.dispose();
    _heightCtrl.dispose();
    _weightCtrl.dispose();
    _waistCtrl.dispose();
    _systolicCtrl.dispose();
    _diastolicCtrl.dispose();
    _glucoseCtrl.dispose();
    _hba1cCtrl.dispose();
    _labDateCtrl.dispose();
    super.dispose();
  }

  void _onGlucoseChanged(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      setState(() {
        _detectedGlucose = null;
        _confirmedGlucoseUnit = null;
        _fasted8h = null;
        _error = null;
      });
      return;
    }
    final parsed = double.tryParse(trimmed);
    if (parsed == null || parsed <= 0) {
      setState(() {
        _detectedGlucose = null;
        _confirmedGlucoseUnit = null;
      });
      return;
    }
    final det = GlucoseUnit.detect(parsed);
    setState(() {
      _detectedGlucose = det;
      _error = null;
      if (det == GlucoseUnitDetection.mmol) {
        _confirmedGlucoseUnit = GlucoseUnitType.mmol;
      } else if (det == GlucoseUnitDetection.mgdl) {
        _confirmedGlucoseUnit = GlucoseUnitType.mgdl;
      } else {
        // Ambiguous (20..39.9): require explicit user disambiguation
        _confirmedGlucoseUnit = null;
      }
    });
  }

  String? _liveBmiLabel() {
    final h = int.tryParse(_heightCtrl.text.trim());
    final w = double.tryParse(_weightCtrl.text.trim());
    if (h == null || w == null || h < 80 || h > 260 || w < 25 || w > 350) {
      return null;
    }
    final tenths = DecimalMath.bmiTenths(_weightCtrl.text.trim(), h);
    return '${tenths ~/ 10}.${tenths % 10} kg/m²';
  }

  void _goToStep(int nextStep) {
    setState(() => _step = nextStep);
    if (_scrollController.hasClients) {
      _scrollController.jumpTo(0);
    }
  }

  double? _resolvedWaistCm() {
    final raw = _waistCtrl.text.trim();
    if (raw.isEmpty) return null;
    final parsed = double.tryParse(raw);
    if (parsed == null) return null;
    return _waistUnit == 'in' ? (parsed * 2.54 * 10).round() / 10.0 : parsed;
  }

  Future<void> _handleNext() async {
    final s = ref.read(stringsProvider);
    setState(() => _error = null);

    // Step 0: G1 diagnosed
    if (_step == 0) {
      if (_diagnosed == null) {
        setState(() => _error = s.errSelectYesNo);
        return;
      }
      if (_diagnosed == true) {
        ref.read(sessionProvider.notifier).setMonitoringMode(true);
        if (widget.onSwitchToMonitoring != null) {
          widget.onSwitchToMonitoring!();
          return;
        }
        try {
          await ref.read(sessionProvider.notifier).submitScreening(
                const ScreeningInput(diagnosed: true, emergencySymptoms: false),
              );
        } catch (_) {
          // Do not block monitoring switch
        }
        if (mounted && Navigator.of(context).canPop()) {
          Navigator.of(context).pop();
        }
        return;
      }
      _goToStep(1);
      return;
    }

    // Step 1: G2 emergency symptoms
    if (_step == 1) {
      if (_emergencySelected.isEmpty && !_emergencyNone) {
        setState(() => _error = s.errTickG2);
        return;
      }
      if (_emergencySelected.isNotEmpty) {
        final engine = await ref.read(localScoringEngineProvider.future);
        final alertResult = engine.checkImmediateGate(
              const ScreeningInput(diagnosed: false, emergencySymptoms: true),
            ) ??
            ScreeningResult.alert('emergency', 'drid-2.0.0');

        if (!mounted) return;
        Navigator.of(context).pushReplacement(
          MaterialPageRoute<void>(
            builder: (_) => ScreeningResultScreen(
              result: alertResult,
              onPrimaryAction: () {
                widget.onCompleted?.call();
                if (Navigator.of(context).canPop()) Navigator.of(context).pop();
              },
            ),
          ),
        );
        return;
      }
      _goToStep(2);
      return;
    }

    // Step 2: R1 age_years, R2 sex, R9 pregnant_now (female only — male NEVER sees pregnancy question)
    if (_step == 2) {
      final age = int.tryParse(_ageCtrl.text.trim());
      if (age == null) {
        setState(() => _error = s.errAgeWhole);
        return;
      }
      if (age < 18) {
        setState(() => _under18Blocked = true);
        return;
      }
      if (age > 120) {
        setState(() => _error = s.errAgeRange);
        return;
      }
      if (_sex == null) {
        setState(() => _error = s.errSelectSex);
        return;
      }
      if (_sex == 'female' && _pregnantNow == null) {
        setState(() => _error = s.errAnswerPregnant);
        return;
      }
      if (_sex == 'female' && _pregnantNow == true) {
        _goToStep(6);
        return;
      }
      _goToStep(3);
      return;
    }

    // Step 3: R3 height/weight, R4 waist (optional)
    if (_step == 3) {
      final hStr = _heightCtrl.text.trim();
      final wStr = _weightCtrl.text.trim();
      final waistStr = _waistCtrl.text.trim();
      if (hStr.isNotEmpty) {
        final h = int.tryParse(hStr);
        if (h == null || h < 80 || h > 260) {
          setState(() => _error = s.errHeightRange);
          return;
        }
      }
      if (wStr.isNotEmpty) {
        final w = double.tryParse(wStr);
        if (w == null || w < 25 || w > 350) {
          setState(() => _error = s.errWeightRange);
          return;
        }
      }
      if (waistStr.isNotEmpty) {
        final waistCm = _resolvedWaistCm();
        if (waistCm == null || waistCm < 40 || waistCm > 220) {
          setState(() => _error = s.errWaistRange);
          return;
        }
      }
      _goToStep(4);
      return;
    }

    // Step 4: R5, R10, R8 (female only), R11 (all optional)
    if (_step == 4) {
      _goToStep(5);
      return;
    }

    // Step 5: R6 BP & R7 activity (optional)
    if (_step == 5) {
      final sysStr = _systolicCtrl.text.trim();
      final diaStr = _diastolicCtrl.text.trim();
      if (sysStr.isNotEmpty) {
        final sys = int.tryParse(sysStr);
        if (sys == null || sys < 60 || sys > 280) {
          setState(() => _error = s.errSysRange);
          return;
        }
      }
      if (diaStr.isNotEmpty) {
        final dia = int.tryParse(diaStr);
        if (dia == null || dia < 30 || dia > 180) {
          setState(() => _error = s.errDiaRange);
          return;
        }
      }
      _goToStep(6);
      return;
    }

    // Step 6: L1-L6 optional labs
    if (_step == 6) {
      final gStr = _glucoseCtrl.text.trim();
      final a1cStr = _hba1cCtrl.text.trim();
      final dateStr = _labDateCtrl.text.trim();

      if (gStr.isNotEmpty) {
        final gVal = double.tryParse(gStr);
        if (gVal == null || gVal < 1) {
          setState(() => _error = s.errGlucoseCheck);
          return;
        }
        if (_confirmedGlucoseUnit == null) {
          setState(() => _error = s.errGlucoseUnit(gStr));
          return;
        }
        final mgdl = GlucoseUnit.toMgdl(gStr, _confirmedGlucoseUnit!);
        if (!GlucoseUnit.plausible(mgdl)) {
          setState(() => _error = s.errGlucosePlausible);
          return;
        }

        final engine = await ref.read(localScoringEngineProvider.future);
        final glucoseAlert = engine.checkGlucoseAlert(gStr, _confirmedGlucoseUnit!);
        if (glucoseAlert != null && glucoseAlert.kind == 'alert') {
          if (!mounted) return;
          Navigator.of(context).pushReplacement(
            MaterialPageRoute<void>(
              builder: (_) => ScreeningResultScreen(
                result: glucoseAlert,
                onPrimaryAction: () {
                  widget.onCompleted?.call();
                  if (Navigator.of(context).canPop()) Navigator.of(context).pop();
                },
              ),
            ),
          );
          return;
        }
      }

      if (a1cStr.isNotEmpty) {
        final a1c = double.tryParse(a1cStr);
        if (a1c == null || a1c < 3 || a1c > 18) {
          setState(() => _error = s.errHba1cRange);
          return;
        }
      }

      if (dateStr.isNotEmpty) {
        final parsed = DateTime.tryParse(dateStr);
        final now = DateTime.now();
        final todayOnly = DateTime(now.year, now.month, now.day);
        if (parsed == null) {
          setState(() => _error = s.errLabDateFmt);
          return;
        }
        final dOnly = DateTime(parsed.year, parsed.month, parsed.day);
        if (dOnly.isAfter(todayOnly)) {
          setState(() => _error = s.errLabDateFuture);
          return;
        }
      }

      if (_sex == 'female' && _pregnantNow == true) {
        await _submitScreening();
        return;
      }

      _goToStep(7);
      return;
    }

    if (_step == 7) {
      await _submitScreening();
    }
  }

  void _handleBack() {
    setState(() => _error = null);
    if (_under18Blocked) {
      setState(() => _under18Blocked = false);
      return;
    }
    if (_step == 6 && _sex == 'female' && _pregnantNow == true) {
      _goToStep(2);
      return;
    }
    if (_step > 0) {
      _goToStep(_step - 1);
    } else if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }

  ScreeningInput _buildInput() {
    final gStr = _glucoseCtrl.text.trim();
    final a1cStr = _hba1cCtrl.text.trim();
    final dateStr = _labDateCtrl.text.trim();
    DateTime? labDate;
    if (dateStr.isNotEmpty) {
      labDate = DateTime.tryParse(dateStr);
    }

    return ScreeningInput(
      diagnosed: _diagnosed == true,
      emergencySymptoms: _emergencySelected.isNotEmpty,
      ageYears: int.tryParse(_ageCtrl.text.trim()),
      sex: _sex,
      pregnantNow: _sex == 'female' ? _pregnantNow : null,
      heightCm: int.tryParse(_heightCtrl.text.trim()),
      weightKg: double.tryParse(_weightCtrl.text.trim()),
      waistCm: _resolvedWaistCm(),
      familyHistory: _familyHistory,
      priorHighGlucose: _priorHighGlucose,
      systolic: int.tryParse(_systolicCtrl.text.trim()),
      diastolic: int.tryParse(_diastolicCtrl.text.trim()),
      onBpMedication: _onBpMedication,
      activityBand: _activityBand,
      femaleHistory: _sex == 'female' ? _femaleHistory : null,
      cardioHistory: _cardioHistory,
      glucoseValue: gStr.isNotEmpty ? double.tryParse(gStr) : null,
      glucoseUnit: gStr.isNotEmpty ? _confirmedGlucoseUnit : null,
      fasted8h: gStr.isNotEmpty ? _fasted8h : null,
      hba1cPercent: a1cStr.isNotEmpty ? double.tryParse(a1cStr) : null,
      labDate: (gStr.isNotEmpty || a1cStr.isNotEmpty) ? labDate : null,
      readingContextIssue: (gStr.isNotEmpty || a1cStr.isNotEmpty) ? _readingContextIssue : null,
      readingSource: (gStr.isNotEmpty || a1cStr.isNotEmpty) ? _readingSource : null,
      classicSymptoms: _classicSymptoms.toList(),
      supportingSymptoms: _supportingSymptoms.toList(),
      suddenOnset: _classicSymptoms.isNotEmpty ? _suddenOnset : null,
      ogttOverall: widget.initialOgttOverall,
    );
  }

  Future<void> _submitScreening() async {
    setState(() {
      _submitting = true;
      _error = null;
    });

    final input = _buildInput();

    try {
      final record = await ref.read(sessionProvider.notifier).submitScreening(input);
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => ScreeningResultScreen(
            result: record.result,
            referenceId: record.referenceId,
            provisionalMismatch: record.provisionalMismatch,
            previousTier: record.previousTier,
            onPrimaryAction: () {
              widget.onCompleted?.call();
              if (Navigator.of(context).canPop()) Navigator.of(context).pop();
            },
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _pickLabDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: now,
      firstDate: DateTime(now.year - 5),
      lastDate: now,
    );
    if (picked != null) {
      final y = picked.year.toString().padLeft(4, '0');
      final m = picked.month.toString().padLeft(2, '0');
      final d = picked.day.toString().padLeft(2, '0');
      setState(() => _labDateCtrl.text = '$y-$m-$d');
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(stringsProvider);
    // Pre-warm bundled rules so safety gates (G2, extreme glucose) execute with zero disk latency.
    ref.watch(localScoringEngineProvider);

    if (_under18Blocked) {
      return Scaffold(
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_sharp),
            onPressed: _handleBack,
          ),
          title: Row(
            children: [
              const DreamaBrandLogo(size: 24, borderRadius: 5),
              const SizedBox(width: DreamaSpacing.sm),
              Expanded(child: Text(s.ageRequirementTitle)),
            ],
          ),
        ),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(DreamaSpacing.s2xl),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.info_sharp, size: 40, color: DreamaColors.duskIndigo),
                const SizedBox(height: DreamaSpacing.lg),
                Text(
                  s.qR1Under18Title,
                  style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w600, color: DreamaColors.ink, height: 1.25),
                ),
                const SizedBox(height: DreamaSpacing.md),
                Text(
                  s.qR1Under18Body,
                  style: const TextStyle(fontSize: 16, color: DreamaColors.ink, height: 1.5),
                ),
                const Spacer(),
                OutlinedButton(
                  onPressed: _handleBack,
                  child: Text(s.checkAgeEntryCta),
                ),
                const SizedBox(height: DreamaSpacing.md),
                DreamaDisclaimerText(s.disclaimer),
              ],
            ),
          ),
        ),
      );
    }

    final isFinalStep = _step == _totalSteps - 1 || (_step == 6 && _sex == 'female' && _pregnantNow == true);

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_sharp),
          onPressed: _handleBack,
        ),
        title: Row(
          children: [
            const DreamaBrandLogo(size: 24, borderRadius: 5),
            const SizedBox(width: DreamaSpacing.sm),
            Expanded(child: Text(s.stepOf(_step + 1, _totalSteps))),
          ],
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            LinearProgressIndicator(
              value: (_step + 1) / _totalSteps,
              minHeight: 4,
              backgroundColor: DreamaColors.line,
              color: DreamaColors.duskIndigo,
            ),
            Expanded(
              child: ListView(
                controller: _scrollController,
                padding: const EdgeInsets.all(DreamaSpacing.s2xl),
                children: [
                  _buildCurrentStep(s),
                  if (_error != null) ...[
                    const SizedBox(height: DreamaSpacing.lg),
                    DreamaErrorBanner(message: _error!),
                  ],
                  const SizedBox(height: DreamaSpacing.s2xl),
                  FilledButton(
                    key: const Key('wizard_next_button'),
                    onPressed: _submitting ? null : _handleNext,
                    child: _submitting
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(strokeWidth: 2, color: DreamaColors.onDuskIndigo),
                          )
                        : Text(isFinalStep ? s.submitScreeningCta : s.nextStepCta),
                  ),
                  if (_step > 0) ...[
                    const SizedBox(height: DreamaSpacing.md),
                    OutlinedButton(
                      onPressed: _submitting ? null : _handleBack,
                      child: Text(s.previousStepCta),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCurrentStep(DreamaStrings s) => switch (_step) {
        0 => _buildStepG1(s),
        1 => _buildStepG2(s),
        2 => _buildStepDemographics(s),
        3 => _buildStepBody(s),
        4 => _buildStepHistory(s),
        5 => _buildStepBpActivity(s),
        6 => _buildStepLabs(s),
        _ => _buildStepSymptoms(s),
      };

  Widget _buildStepG1(DreamaStrings s) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          s.qG1Title,
          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w600, color: DreamaColors.ink, height: 1.25),
        ),
        const SizedBox(height: DreamaSpacing.md),
        Text(
          s.qG1Help,
          style: const TextStyle(fontSize: 15, color: DreamaColors.mutedText, height: 1.45),
        ),
        const SizedBox(height: DreamaSpacing.s2xl),
        DreamaOptionTile(
          key: const Key('g1_yes'),
          label: s.yes,
          subtitle: s.g1YesSub,
          selected: _diagnosed == true,
          onTap: () => setState(() => _diagnosed = true),
        ),
        const SizedBox(height: DreamaSpacing.sm),
        DreamaOptionTile(
          key: const Key('g1_no'),
          label: s.no,
          selected: _diagnosed == false,
          onTap: () => setState(() => _diagnosed = false),
        ),
      ],
    );
  }

  Widget _buildStepG2(DreamaStrings s) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          s.qG2Title,
          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w600, color: DreamaColors.ink, height: 1.25),
        ),
        const SizedBox(height: DreamaSpacing.s2xl),
        for (final (key, label) in s.emergencySymptomOptions) ...[
          DreamaOptionTile(
            key: Key('g2_$key'),
            label: label,
            selected: _emergencySelected.contains(key),
            multiSelect: true,
            onTap: () => setState(() {
              if (_emergencySelected.contains(key)) {
                _emergencySelected.remove(key);
              } else {
                _emergencySelected.add(key);
                _emergencyNone = false;
              }
            }),
          ),
          const SizedBox(height: DreamaSpacing.sm),
        ],
        const Divider(height: 24),
        DreamaOptionTile(
          key: const Key('g2_none'),
          label: s.qG2None,
          selected: _emergencyNone,
          onTap: () => setState(() {
            _emergencySelected.clear();
            _emergencyNone = true;
          }),
        ),
      ],
    );
  }

  Widget _buildStepDemographics(DreamaStrings s) {
    final savedGender = ref.watch(sessionProvider).user?.gender;
    final showSavedPill = savedGender != null && !_editingProfileSex && _sex != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          s.qR1R2Title,
          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w600, color: DreamaColors.ink, height: 1.25),
        ),
        const SizedBox(height: DreamaSpacing.xl),
        DreamaFieldLabel(s.qR1Question, helper: s.adultsAgeHelper),
        TextField(
          key: const Key('r1_age_input'),
          controller: _ageCtrl,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: const InputDecoration(hintText: 'e.g. 42'),
        ),
        const SizedBox(height: DreamaSpacing.s2xl),
        if (showSavedPill)
          Container(
            padding: const EdgeInsets.all(DreamaSpacing.md),
            decoration: BoxDecoration(
              color: DreamaColors.surfaceSubtle,
              border: Border.all(color: DreamaColors.line),
              borderRadius: BorderRadius.circular(DreamaRadius.standard),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    s.usingProfileGender(_sex == 'male' ? s.male : s.female),
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: DreamaColors.ink),
                  ),
                ),
                TextButton(
                  onPressed: () => setState(() => _editingProfileSex = true),
                  child: Text(s.changeCta),
                ),
              ],
            ),
          )
        else ...[
          DreamaFieldLabel(s.qR2Question),
          Row(
            children: [
              Expanded(
                child: DreamaOptionTile(
                  key: const Key('r2_male'),
                  label: s.male,
                  selected: _sex == 'male',
                  onTap: () => setState(() {
                    _sex = 'male';
                    _pregnantNow = null;
                    _femaleHistory = null;
                  }),
                ),
              ),
              const SizedBox(width: DreamaSpacing.sm),
              Expanded(
                child: DreamaOptionTile(
                  key: const Key('r2_female'),
                  label: s.female,
                  selected: _sex == 'female',
                  onTap: () => setState(() => _sex = 'female'),
                ),
              ),
            ],
          ),
        ],
        if (_sex == 'female') ...[
          const SizedBox(height: DreamaSpacing.s2xl),
          DreamaFieldLabel(s.qR9Question, helper: s.qR9Help),
          Row(
            children: [
              Expanded(
                child: DreamaOptionTile(
                  key: const Key('r9_pregnant_yes'),
                  label: s.yes,
                  selected: _pregnantNow == true,
                  onTap: () => setState(() => _pregnantNow = true),
                ),
              ),
              const SizedBox(width: DreamaSpacing.sm),
              Expanded(
                child: DreamaOptionTile(
                  key: const Key('r9_pregnant_no'),
                  label: s.no,
                  selected: _pregnantNow == false,
                  onTap: () => setState(() => _pregnantNow = false),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildStepBody(DreamaStrings s) {
    final bmi = _liveBmiLabel();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          s.qR3R4Title,
          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w600, color: DreamaColors.ink, height: 1.25),
        ),
        const SizedBox(height: DreamaSpacing.xl),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  DreamaFieldLabel(s.qHeightLabel),
                  TextField(
                    key: const Key('r3_height_input'),
                    controller: _heightCtrl,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(hintText: 'e.g. 172'),
                    onChanged: (_) => setState(() {}),
                  ),
                ],
              ),
            ),
            const SizedBox(width: DreamaSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  DreamaFieldLabel(s.qWeightLabel),
                  TextField(
                    key: const Key('r3_weight_input'),
                    controller: _weightCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(hintText: 'e.g. 74.5'),
                    onChanged: (_) => setState(() {}),
                  ),
                ],
              ),
            ),
          ],
        ),
        if (bmi != null) ...[
          const SizedBox(height: DreamaSpacing.md),
          DreamaInfoNotice(message: s.calculatedBmi(bmi)),
        ],
        const SizedBox(height: DreamaSpacing.s2xl),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(child: DreamaFieldLabel(s.qWaistLabel, helper: s.qWaistHowTo)),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'cm', label: Text('cm')),
                ButtonSegment(value: 'in', label: Text('in')),
              ],
              selected: {_waistUnit},
              onSelectionChanged: (next) => setState(() {
                _waistUnit = next.first;
                _error = null;
              }),
            ),
          ],
        ),
        TextField(
          key: const Key('r4_waist_input'),
          controller: _waistCtrl,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            hintText: _waistUnit == 'cm' ? 'e.g. 88' : 'e.g. 34',
            suffixText: _waistUnit,
          ),
          onChanged: (_) => setState(() => _error = null),
        ),
        if (_waistUnit == 'cm') ...[
          Builder(builder: (_) {
            final raw = _waistCtrl.text.trim();
            final v = double.tryParse(raw);
            if (v == null || v < 16 || v >= 40) return const SizedBox.shrink();
            final cm = ((v * 2.54 * 10).round() / 10.0).toStringAsFixed(1);
            return Padding(
              padding: const EdgeInsets.only(top: DreamaSpacing.sm),
              child: Row(
                children: [
                  Expanded(
                    child: DreamaInfoNotice(message: s.waistInchesPrompt(raw, cm)),
                  ),
                  const SizedBox(width: DreamaSpacing.sm),
                  TextButton(
                    onPressed: () => setState(() {
                      _waistUnit = 'in';
                      _error = null;
                    }),
                    child: Text(s.switchWaistInches),
                  ),
                ],
              ),
            );
          }),
        ],
      ],
    );
  }

  Widget _buildStepHistory(DreamaStrings s) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          s.qR5R10Title,
          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w600, color: DreamaColors.ink, height: 1.25),
        ),
        const SizedBox(height: DreamaSpacing.xl),
        DreamaFieldLabel(s.qR5Question),
        DreamaOptionTile(
          label: s.qR5ParentSibling,
          selected: _familyHistory == 'parent_or_sibling',
          onTap: () => setState(() => _familyHistory = 'parent_or_sibling'),
        ),
        const SizedBox(height: DreamaSpacing.sm),
        DreamaOptionTile(
          label: s.qR5OtherRelative,
          selected: _familyHistory == 'other_relative',
          onTap: () => setState(() => _familyHistory = 'other_relative'),
        ),
        const SizedBox(height: DreamaSpacing.sm),
        DreamaOptionTile(
          label: s.qR5None,
          selected: _familyHistory == 'none',
          onTap: () => setState(() => _familyHistory = 'none'),
        ),
        const SizedBox(height: DreamaSpacing.sm),
        DreamaOptionTile(
          label: s.qR5Unknown,
          selected: _familyHistory == 'unknown',
          onTap: () => setState(() => _familyHistory = 'unknown'),
        ),
        const SizedBox(height: DreamaSpacing.s2xl),
        DreamaFieldLabel(s.qR10Question),
        _triChoiceRow(
          keyPrefix: 'r10',
          value: _priorHighGlucose,
          s: s,
          onChanged: (v) => setState(() => _priorHighGlucose = v),
        ),
        if (_sex == 'female') ...[
          const SizedBox(height: DreamaSpacing.s2xl),
          DreamaFieldLabel(s.qR8Question),
          Row(
            children: [
              Expanded(
                child: DreamaOptionTile(
                  key: const Key('r8_female_hx_yes'),
                  label: s.yes,
                  selected: _femaleHistory == true,
                  onTap: () => setState(() => _femaleHistory = true),
                ),
              ),
              const SizedBox(width: DreamaSpacing.sm),
              Expanded(
                child: DreamaOptionTile(
                  key: const Key('r8_female_hx_no'),
                  label: s.no,
                  selected: _femaleHistory == false,
                  onTap: () => setState(() => _femaleHistory = false),
                ),
              ),
            ],
          ),
        ],
        const SizedBox(height: DreamaSpacing.s2xl),
        DreamaFieldLabel(s.qR11Question, helper: s.qR11Note),
        _triChoiceRow(
          keyPrefix: 'r11',
          value: _cardioHistory,
          s: s,
          onChanged: (v) => setState(() => _cardioHistory = v),
        ),
      ],
    );
  }

  Widget _buildStepBpActivity(DreamaStrings s) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          s.qR6R7Title,
          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w600, color: DreamaColors.ink, height: 1.25),
        ),
        const SizedBox(height: DreamaSpacing.xl),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  DreamaFieldLabel(s.qSystolicLabel),
                  TextField(
                    key: const Key('r6_systolic_input'),
                    controller: _systolicCtrl,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(hintText: 'e.g. 122'),
                  ),
                ],
              ),
            ),
            const SizedBox(width: DreamaSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  DreamaFieldLabel(s.qDiastolicLabel),
                  TextField(
                    key: const Key('r6_diastolic_input'),
                    controller: _diastolicCtrl,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(hintText: 'e.g. 78'),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: DreamaSpacing.md),
        DreamaOptionTile(
          key: const Key('r6_bp_med'),
          label: s.qOnBpMed,
          selected: _onBpMedication,
          multiSelect: true,
          onTap: () => setState(() => _onBpMedication = !_onBpMedication),
        ),
        const SizedBox(height: DreamaSpacing.s2xl),
        DreamaFieldLabel(s.qR7Question),
        DreamaOptionTile(
          label: s.qR7Under60,
          selected: _activityBand == 'under_60',
          onTap: () => setState(() => _activityBand = 'under_60'),
        ),
        const SizedBox(height: DreamaSpacing.sm),
        DreamaOptionTile(
          label: s.qR7Mid,
          selected: _activityBand == '60_to_149',
          onTap: () => setState(() => _activityBand = '60_to_149'),
        ),
        const SizedBox(height: DreamaSpacing.sm),
        DreamaOptionTile(
          label: s.qR7High,
          selected: _activityBand == '150_plus',
          onTap: () => setState(() => _activityBand = '150_plus'),
        ),
      ],
    );
  }

  Widget _buildStepLabs(DreamaStrings s) {
    final gStr = _glucoseCtrl.text.trim();
    final hasGlucose = gStr.isNotEmpty;
    final hasAnyLab = hasGlucose || _hba1cCtrl.text.trim().isNotEmpty;
    final isPregnantSafetyCheck = _sex == 'female' && _pregnantNow == true;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          isPregnantSafetyCheck ? 'Blood sugar safety check (optional)' : s.qLabsTitle,
          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w600, color: DreamaColors.ink, height: 1.25),
        ),
        if (isPregnantSafetyCheck) ...[
          const SizedBox(height: DreamaSpacing.sm),
          const Text(
            'If you measured your blood sugar today, enter it here so we can check for urgent readings before showing pregnancy clinic advice.',
            style: TextStyle(fontSize: 15, color: DreamaColors.mutedText, height: 1.45),
          ),
        ],
        const SizedBox(height: DreamaSpacing.xl),
        DreamaFieldLabel(s.qL1Label, helper: 'Unit (mmol/L or mg/dL) is detected automatically from the number'),
        TextField(
          key: const Key('l1_glucose_input'),
          controller: _glucoseCtrl,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            hintText: 'e.g. 5.5 or 105',
            suffixText: _confirmedGlucoseUnit == GlucoseUnitType.mmol
                ? 'mmol/L'
                : (_confirmedGlucoseUnit == GlucoseUnitType.mgdl ? 'mg/dL' : null),
          ),
          onChanged: _onGlucoseChanged,
        ),
        if (_detectedGlucose == GlucoseUnitDetection.ambiguous) ...[
          const SizedBox(height: DreamaSpacing.md),
          Container(
            key: const Key('l1_unit_disambiguation'),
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
                  'Is this $gStr mg/dL or $gStr mmol/L?',
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: DreamaColors.ink),
                ),
                const SizedBox(height: DreamaSpacing.sm),
                Row(
                  children: [
                    Expanded(
                      child: DreamaOptionTile(
                        key: const Key('l1_choose_mgdl'),
                        label: '$gStr mg/dL',
                        selected: _confirmedGlucoseUnit == GlucoseUnitType.mgdl,
                        onTap: () => setState(() => _confirmedGlucoseUnit = GlucoseUnitType.mgdl),
                      ),
                    ),
                    const SizedBox(width: DreamaSpacing.sm),
                    Expanded(
                      child: DreamaOptionTile(
                        key: const Key('l1_choose_mmol'),
                        label: '$gStr mmol/L',
                        selected: _confirmedGlucoseUnit == GlucoseUnitType.mmol,
                        onTap: () => setState(() => _confirmedGlucoseUnit = GlucoseUnitType.mmol),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
        if (hasGlucose && !isPregnantSafetyCheck) ...[
          const SizedBox(height: DreamaSpacing.xl),
          DreamaFieldLabel(s.qL2Question),
          Row(
            children: [
              Expanded(
                child: DreamaOptionTile(
                  key: const Key('l2_fasted_yes'),
                  label: s.yes,
                  selected: _fasted8h == true,
                  onTap: () => setState(() => _fasted8h = true),
                ),
              ),
              const SizedBox(width: DreamaSpacing.sm),
              Expanded(
                child: DreamaOptionTile(
                  key: const Key('l2_fasted_no'),
                  label: s.no,
                  selected: _fasted8h == false,
                  onTap: () => setState(() => _fasted8h = false),
                ),
              ),
            ],
          ),
        ],
        if (!isPregnantSafetyCheck) ...[
          const SizedBox(height: DreamaSpacing.xl),
          DreamaFieldLabel(s.qL3Label),
          TextField(
            key: const Key('l3_hba1c_input'),
            controller: _hba1cCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(hintText: 'e.g. 5.8'),
            onChanged: (_) => setState(() {}),
          ),
          if (hasAnyLab) ...[
            const SizedBox(height: DreamaSpacing.xl),
            DreamaFieldLabel(s.qL4Label),
            TextField(
              key: const Key('l4_lab_date_input'),
              controller: _labDateCtrl,
              decoration: InputDecoration(
                hintText: 'YYYY-MM-DD',
                suffixIcon: IconButton(
                  icon: const Icon(Icons.calendar_today_sharp),
                  onPressed: _pickLabDate,
                ),
              ),
            ),
            const SizedBox(height: DreamaSpacing.xl),
            DreamaFieldLabel(s.qL5Question),
            Row(
              children: [
                Expanded(
                  child: DreamaOptionTile(
                    label: s.yes,
                    selected: _readingContextIssue == true,
                    onTap: () => setState(() => _readingContextIssue = true),
                  ),
                ),
                const SizedBox(width: DreamaSpacing.sm),
                Expanded(
                  child: DreamaOptionTile(
                    label: s.no,
                    selected: _readingContextIssue == false,
                    onTap: () => setState(() => _readingContextIssue = false),
                  ),
                ),
              ],
            ),
            const SizedBox(height: DreamaSpacing.xl),
            DreamaFieldLabel(s.qL6Question),
            DreamaOptionTile(
              label: s.qLabSource,
              selected: _readingSource == 'laboratory',
              onTap: () => setState(() => _readingSource = 'laboratory'),
            ),
            const SizedBox(height: DreamaSpacing.sm),
            DreamaOptionTile(
              label: s.qMeterSource,
              selected: _readingSource == 'meter',
              onTap: () => setState(() => _readingSource = 'meter'),
            ),
            if (_readingSource == 'meter') ...[
              const SizedBox(height: DreamaSpacing.md),
              DreamaInfoNotice(message: s.indicativeOnly),
            ],
          ],
        ],
      ],
    );
  }

  Widget _buildStepSymptoms(DreamaStrings s) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          s.qSymptomsTitle,
          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w600, color: DreamaColors.ink, height: 1.25),
        ),
        const SizedBox(height: DreamaSpacing.xl),
        DreamaFieldLabel(s.qS1Title),
        for (final (key, label) in s.classicSymptomOptions) ...[
          DreamaOptionTile(
            key: Key('s1_$key'),
            label: label,
            selected: _classicSymptoms.contains(key),
            multiSelect: true,
            onTap: () => setState(() {
              if (_classicSymptoms.contains(key)) {
                _classicSymptoms.remove(key);
                if (_classicSymptoms.isEmpty) _suddenOnset = null;
              } else {
                _classicSymptoms.add(key);
              }
            }),
          ),
          const SizedBox(height: DreamaSpacing.sm),
        ],
        if (_classicSymptoms.isNotEmpty) ...[
          const SizedBox(height: DreamaSpacing.xl),
          DreamaFieldLabel(s.qS3Question),
          Row(
            children: [
              Expanded(
                child: DreamaOptionTile(
                  key: const Key('s3_sudden_yes'),
                  label: s.yes,
                  selected: _suddenOnset == true,
                  onTap: () => setState(() => _suddenOnset = true),
                ),
              ),
              const SizedBox(width: DreamaSpacing.sm),
              Expanded(
                child: DreamaOptionTile(
                  key: const Key('s3_sudden_no'),
                  label: s.no,
                  selected: _suddenOnset == false,
                  onTap: () => setState(() => _suddenOnset = false),
                ),
              ),
            ],
          ),
        ],
        const SizedBox(height: DreamaSpacing.s2xl),
        DreamaFieldLabel(s.qS2Title),
        for (final (key, label) in s.supportingSymptomOptions) ...[
          DreamaOptionTile(
            key: Key('s2_$key'),
            label: label,
            selected: _supportingSymptoms.contains(key),
            multiSelect: true,
            onTap: () => setState(() {
              if (_supportingSymptoms.contains(key)) {
                _supportingSymptoms.remove(key);
              } else {
                _supportingSymptoms.add(key);
              }
            }),
          ),
          const SizedBox(height: DreamaSpacing.sm),
        ],
      ],
    );
  }

  Widget _triChoiceRow({
    required String keyPrefix,
    required String? value,
    required DreamaStrings s,
    required ValueChanged<String> onChanged,
  }) {
    return Column(
      children: [
        DreamaOptionTile(
          key: Key('${keyPrefix}_yes'),
          label: s.yes,
          selected: value == 'yes',
          onTap: () => onChanged('yes'),
        ),
        const SizedBox(height: DreamaSpacing.sm),
        DreamaOptionTile(
          key: Key('${keyPrefix}_no'),
          label: s.no,
          selected: value == 'no',
          onTap: () => onChanged('no'),
        ),
        const SizedBox(height: DreamaSpacing.sm),
        DreamaOptionTile(
          key: Key('${keyPrefix}_not_sure'),
          label: s.notSure,
          selected: value == 'not_sure',
          onTap: () => onChanged('not_sure'),
        ),
      ],
    );
  }
}
