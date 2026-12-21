import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/dreama_theme.dart';
import '../../data/reference/nigeria_locations.dart';
import '../shared/app_providers.dart';
import '../shared/dreama_widgets.dart';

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
  String? _selectedState;
  String? _selectedLga;
  bool _saving = false;
  String? _error;

  void _finish() {
    if (widget.onOnboardingFinished != null) {
      widget.onOnboardingFinished!();
    } else {
      Navigator.of(context).popUntil((route) => route.isFirst);
    }
  }

  Future<void> _save() async {
    if (_selectedState == null || _selectedState!.isEmpty) {
      setState(() => _error = 'Choose your state, or tap Skip for now.');
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      await ref.read(sessionProvider.notifier).updateProfile(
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
      appBar: AppBar(title: Text(s.locationTitle)),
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
                DreamaInfoNotice(message: s.locationNote),
                const SizedBox(height: DreamaSpacing.s2xl),
                DreamaFieldLabel(s.stateLabel),
                DropdownButtonFormField<String>(
                  key: const Key('location_state_dropdown'),
                  initialValue: _selectedState,
                  isExpanded: true,
                  decoration: const InputDecoration(hintText: 'Select state (36 states + FCT)'),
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
                  decoration: const InputDecoration(hintText: 'Select local government area'),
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
