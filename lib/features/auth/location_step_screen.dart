import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/dreama_theme.dart';
import '../../data/reference/nigeria_locations.dart';
import '../shared/app_providers.dart';
import '../shared/dreama_widgets.dart';

/// Post-consent profile setup: Name, Username, Gender (male skips pregnancy questions), State, and LGA.
class LocationStepScreen extends ConsumerStatefulWidget {
  const LocationStepScreen({
    super.key,
    this.onOnboardingFinished,
  });

  final VoidCallback? onOnboardingFinished;

  @override
  ConsumerState<LocationStepScreen> createState() => _LocationStepScreenState();
}

class _LocationStepScreenState extends ConsumerState<LocationStepScreen> {
  final _nameCtrl = TextEditingController();
  final _usernameCtrl = TextEditingController();
  String? _gender; // 'male' | 'female'
  String? _selectedState;
  String? _selectedLga;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final user = ref.read(sessionProvider).user;
    _nameCtrl.text = user?.name ?? '';
    _usernameCtrl.text = user?.username ?? '';
    _gender = user?.gender;
    _selectedState = user?.state;
    _selectedLga = user?.lga;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _usernameCtrl.dispose();
    super.dispose();
  }

  void _finish() {
    if (widget.onOnboardingFinished != null) {
      widget.onOnboardingFinished!();
    } else {
      Navigator.of(context).popUntil((route) => route.isFirst);
    }
  }

  Future<void> _save() async {
    final name = _nameCtrl.text.trim();
    final username = _usernameCtrl.text.trim().toLowerCase();
    if (_selectedState == null && name.isEmpty && username.isEmpty && _gender == null) {
      setState(() => _error = ref.read(stringsProvider).selectStateHint);
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      await ref.read(sessionProvider.notifier).updateProfile(
            name: name.isNotEmpty ? name : null,
            username: username.isNotEmpty ? username : null,
            gender: _gender,
            stateName: _selectedState,
            lga: _selectedLga,
          );
      if (!mounted) return;
      _finish();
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
    final statesAsync = ref.watch(nigeriaStatesProvider);

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            const DreamaBrandLogo(size: 26, borderRadius: 6),
            const SizedBox(width: DreamaSpacing.sm),
            Expanded(child: Text(s.locationTitle)),
          ],
        ),
      ),
      body: SafeArea(
        child: statesAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (err, _) => Padding(
            padding: const EdgeInsets.all(DreamaSpacing.s2xl),
            child: DreamaErrorBanner(
              message: 'Could not load Nigerian states list.',
              onRetry: () => ref.invalidate(nigeriaStatesProvider),
            ),
          ),
          data: (states) {
            final currentState = states.cast<NigeriaStateEntry?>().firstWhere(
                  (e) => e?.name == _selectedState,
                  orElse: () => null,
                );
            final lgas = currentState?.lgas ?? const <String>[];

            return ListView(
              padding: const EdgeInsets.all(DreamaSpacing.s2xl),
              children: [
                DreamaFieldLabel(s.fullNameLabel),
                TextField(
                  key: const Key('onboarding_name_input'),
                  controller: _nameCtrl,
                  decoration: InputDecoration(hintText: s.fullNameHint),
                ),
                const SizedBox(height: DreamaSpacing.lg),
                DreamaFieldLabel(s.usernameLabel, helper: s.usernameHelper),
                TextField(
                  key: const Key('onboarding_username_input'),
                  controller: _usernameCtrl,
                  autocorrect: false,
                  decoration: InputDecoration(hintText: s.usernameHint),
                ),
                const SizedBox(height: DreamaSpacing.lg),
                DreamaFieldLabel(s.genderLabel, helper: s.genderNote),
                Row(
                  children: [
                    Expanded(
                      child: DreamaOptionTile(
                        key: const Key('onboarding_gender_male'),
                        label: s.male,
                        selected: _gender == 'male',
                        onTap: () => setState(() => _gender = 'male'),
                      ),
                    ),
                    const SizedBox(width: DreamaSpacing.sm),
                    Expanded(
                      child: DreamaOptionTile(
                        key: const Key('onboarding_gender_female'),
                        label: s.female,
                        selected: _gender == 'female',
                        onTap: () => setState(() => _gender = 'female'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: DreamaSpacing.xl),
                DreamaInfoNotice(message: s.locationNote),
                const SizedBox(height: DreamaSpacing.lg),
                DreamaFieldLabel(s.stateLabel),
                DropdownButtonFormField<String>(
                  key: const Key('location_state_dropdown'),
                  initialValue: _selectedState,
                  isExpanded: true,
                  decoration: InputDecoration(hintText: s.selectStateHint),
                  items: states
                      .map((entry) => DropdownMenuItem(value: entry.name, child: Text(entry.name)))
                      .toList(),
                  onChanged: (value) {
                    setState(() {
                      _selectedState = value;
                      _selectedLga = null;
                      _error = null;
                    });
                  },
                ),
                const SizedBox(height: DreamaSpacing.xl),
                DreamaFieldLabel(s.lgaLabel),
                DropdownButtonFormField<String>(
                  key: const Key('location_lga_dropdown'),
                  initialValue: lgas.contains(_selectedLga) ? _selectedLga : null,
                  isExpanded: true,
                  decoration: InputDecoration(hintText: s.selectLgaHint),
                  items: lgas
                      .map((lga) => DropdownMenuItem(value: lga, child: Text(lga)))
                      .toList(),
                  onChanged: lgas.isEmpty ? null : (value) => setState(() => _selectedLga = value),
                ),
                if (_error != null) ...[
                  const SizedBox(height: DreamaSpacing.lg),
                  DreamaErrorBanner(message: _error!),
                ],
                const SizedBox(height: DreamaSpacing.s2xl),
                FilledButton(
                  onPressed: _saving ? null : _save,
                  child: _saving
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(strokeWidth: 2, color: DreamaColors.onDuskIndigo),
                        )
                      : Text(s.saveLocationCta),
                ),
                const SizedBox(height: DreamaSpacing.md),
                OutlinedButton(
                  onPressed: _saving ? null : _finish,
                  child: Text(s.skipForNow),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
