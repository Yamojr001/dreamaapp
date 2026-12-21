import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/dreama_theme.dart';
import '../../data/reference/nigeria_locations.dart';
import '../shared/app_providers.dart';
import '../shared/dreama_widgets.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  String? _selectedState;
  String? _selectedLga;
  bool _savingLocation = false;
  bool _busyDataAction = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final user = ref.read(sessionProvider).user;
    _selectedState = user?.state;
    _selectedLga = user?.lga;
  }

  Future<void> _switchLanguage(String code) async {
    setState(() => _error = null);
    try {
      await ref.read(sessionProvider.notifier).updateProfile(language: code);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    }
  }

  Future<void> _saveLocation() async {
    setState(() {
      _savingLocation = true;
      _error = null;
    });
    try {
      await ref.read(sessionProvider.notifier).updateProfile(
            stateName: _selectedState,
            lga: _selectedLga,
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Location saved.')),
        );
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _savingLocation = false);
    }
  }

  Future<void> _downloadData() async {
    final token = ref.read(sessionProvider).token;
    if (token == null) return;
    setState(() {
      _busyDataAction = true;
      _error = null;
    });
    try {
      final export = await ref.read(dreamaApiProvider).exportMyData(token);
      final pretty = const JsonEncoder.withIndent('  ').convert(export);
      if (!mounted) return;
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (sheetCtx) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(DreamaSpacing.s2xl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Your Dreama data export',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: DreamaColors.ink),
                ),
                const SizedBox(height: DreamaSpacing.md),
                SizedBox(
                  height: 240,
                  width: double.infinity,
                  child: SingleChildScrollView(
                    child: Container(
                      padding: const EdgeInsets.all(DreamaSpacing.md),
                      decoration: BoxDecoration(
                        color: DreamaColors.paper,
                        border: Border.all(color: DreamaColors.line),
                        borderRadius: BorderRadius.circular(DreamaRadius.standard),
                      ),
                      child: SelectableText(
                        pretty,
                        style: const TextStyle(fontFamily: 'monospace', fontSize: 12, color: DreamaColors.ink),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: DreamaSpacing.lg),
                FilledButton(
                  key: const Key('copy_export_json_button'),
                  onPressed: () {
                    final messenger = ScaffoldMessenger.of(context);
                    Clipboard.setData(ClipboardData(text: pretty));
                    Navigator.of(sheetCtx).pop();
                    messenger.showSnackBar(
                      const SnackBar(content: Text('Data export copied to clipboard.')),
                    );
                  },
                  child: const Text('Copy export JSON'),
                ),
              ],
            ),
          ),
        ),
      );
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busyDataAction = false);
    }
  }

  Future<void> _confirmDeleteAccount() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Delete account and health data?'),
        content: const Text(
          'This permanently deletes your email account, consent records, screenings, OGTT records, and blood sugar logs under NDPR. This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: DreamaColors.emergencyAlert,
              foregroundColor: DreamaColors.onEmergencyAlert,
              minimumSize: const Size(120, 44),
            ),
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            child: const Text('Delete permanently'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;
    final token = ref.read(sessionProvider).token;
    if (token == null) return;

    setState(() {
      _busyDataAction = true;
      _error = null;
    });

    try {
      final msg = await ref.read(dreamaApiProvider).deleteAccount(token);
      await ref.read(sessionProvider.notifier).signOut();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busyDataAction = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(stringsProvider);
    final lang = ref.watch(languageProvider);
    final session = ref.watch(sessionProvider);
    final user = session.user;
    final statesAsync = ref.watch(nigeriaStatesProvider);

    return ListView(
      padding: const EdgeInsets.all(DreamaSpacing.s2xl),
      children: [
        Text(
          s.profileTitle,
          style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w600, color: DreamaColors.ink),
        ),
        const SizedBox(height: DreamaSpacing.lg),
        if (_error != null) ...[
          DreamaErrorBanner(message: _error!),
          const SizedBox(height: DreamaSpacing.lg),
        ],
        Card(
          child: Padding(
            padding: const EdgeInsets.all(DreamaSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Account', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: DreamaColors.ink)),
                const SizedBox(height: DreamaSpacing.xs),
                Text(
                  user?.email ?? 'Signed in',
                  style: const TextStyle(fontSize: 15, color: DreamaColors.ink),
                ),
                if (user?.consentVersion != null) ...[
                  const SizedBox(height: DreamaSpacing.xs),
                  Text(
                    'Consent policy version: ${user!.consentVersion}',
                    style: const TextStyle(fontSize: 13, color: DreamaColors.mutedText),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: DreamaSpacing.lg),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(DreamaSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s.chooseLanguage, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: DreamaColors.ink)),
                const SizedBox(height: DreamaSpacing.md),
                DreamaOptionTile(
                  label: 'English',
                  selected: lang == 'en',
                  onTap: () => _switchLanguage('en'),
                ),
                const SizedBox(height: DreamaSpacing.sm),
                DreamaOptionTile(
                  label: 'Hausa (ɓ, ɗ, ƙ, ƴ)',
                  selected: lang == 'ha',
                  onTap: () => _switchLanguage('ha'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: DreamaSpacing.lg),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(DreamaSpacing.lg),
            child: statesAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, _) => const Text('Could not load states.'),
              data: (states) {
                final entry = states.cast<NigeriaStateEntry?>().firstWhere(
                      (e) => e?.name == _selectedState,
                      orElse: () => null,
                    );
                final lgas = entry?.lgas ?? const <String>[];

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(s.locationTitle, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: DreamaColors.ink)),
                    const SizedBox(height: DreamaSpacing.xs),
                    Text(s.locationNote, style: const TextStyle(fontSize: 13, color: DreamaColors.mutedText, height: 1.4)),
                    const SizedBox(height: DreamaSpacing.md),
                    DreamaFieldLabel(s.stateLabel),
                    DropdownButtonFormField<String>(
                      initialValue: states.any((e) => e.name == _selectedState) ? _selectedState : null,
                      isExpanded: true,
                      decoration: const InputDecoration(hintText: 'Select state'),
                      items: states.map((e) => DropdownMenuItem(value: e.name, child: Text(e.name))).toList(),
                      onChanged: (v) => setState(() {
                        _selectedState = v;
                        _selectedLga = null;
                      }),
                    ),
                    const SizedBox(height: DreamaSpacing.md),
                    DreamaFieldLabel(s.lgaLabel),
                    DropdownButtonFormField<String>(
                      initialValue: lgas.contains(_selectedLga) ? _selectedLga : null,
                      isExpanded: true,
                      decoration: const InputDecoration(hintText: 'Select LGA'),
                      items: lgas.map((l) => DropdownMenuItem(value: l, child: Text(l))).toList(),
                      onChanged: lgas.isEmpty ? null : (v) => setState(() => _selectedLga = v),
                    ),
                    const SizedBox(height: DreamaSpacing.lg),
                    OutlinedButton(
                      onPressed: _savingLocation ? null : _saveLocation,
                      child: Text(s.saveLocationCta),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
        const SizedBox(height: DreamaSpacing.lg),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(DreamaSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Privacy and data rights (NDPR)', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: DreamaColors.ink)),
                const SizedBox(height: DreamaSpacing.md),
                OutlinedButton(
                  key: const Key('profile_export_button'),
                  onPressed: _busyDataAction ? null : _downloadData,
                  child: Text(s.downloadDataCta),
                ),
                const SizedBox(height: DreamaSpacing.sm),
                OutlinedButton(
                  key: const Key('profile_delete_button'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: DreamaColors.emergencyAlert,
                    side: const BorderSide(color: DreamaColors.emergencyAlert, width: 1),
                  ),
                  onPressed: _busyDataAction ? null : _confirmDeleteAccount,
                  child: Text(s.deleteDataCta),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: DreamaSpacing.lg),
        OutlinedButton(
          key: const Key('profile_sign_out_button'),
          onPressed: () => ref.read(sessionProvider.notifier).signOut(),
          child: Text(s.signOutCta),
        ),
        const SizedBox(height: DreamaSpacing.lg),
        DreamaDisclaimerText(s.disclaimer),
      ],
    );
  }
}
