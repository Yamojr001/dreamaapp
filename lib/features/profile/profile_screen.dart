import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/dreama_theme.dart';
import '../../data/reference/nigeria_locations.dart';
import '../changes/share_with_doctor_screen.dart';
import '../reminders/checkup_schedule_sheet.dart';
import '../shared/app_providers.dart';
import '../shared/dreama_widgets.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  final _nameCtrl = TextEditingController();
  final _usernameCtrl = TextEditingController();
  final _pinCtrl = TextEditingController();
  final _pinConfirmCtrl = TextEditingController();
  final _curPasswordCtrl = TextEditingController();
  final _newPasswordCtrl = TextEditingController();

  String? _gender;
  String? _selectedState;
  String? _selectedLga;
  bool _savingPersonal = false;
  bool _savingPin = false;
  bool _savingPassword = false;
  bool _savingLocation = false;
  bool _busyDataAction = false;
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
    _pinCtrl.dispose();
    _pinConfirmCtrl.dispose();
    _curPasswordCtrl.dispose();
    _newPasswordCtrl.dispose();
    super.dispose();
  }

  Future<void> _switchLanguage(String code) async {
    setState(() => _error = null);
    try {
      await ref.read(sessionProvider.notifier).updateProfile(language: code);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    }
  }

  Future<void> _savePersonal() async {
    final s = ref.read(stringsProvider);
    setState(() {
      _savingPersonal = true;
      _error = null;
    });
    try {
      await ref.read(sessionProvider.notifier).updateProfile(
            name: _nameCtrl.text.trim(),
            username: _usernameCtrl.text.trim().toLowerCase(),
            gender: _gender,
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(s.personalSavedMsg)),
        );
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _savingPersonal = false);
    }
  }

  Future<void> _savePin() async {
    final s = ref.read(stringsProvider);
    final pin = _pinCtrl.text.trim();
    final confirm = _pinConfirmCtrl.text.trim();
    if (!RegExp(r'^[0-9]{4,6}$').hasMatch(pin)) {
      setState(() => _error = s.errPinFormat);
      return;
    }
    if (pin != confirm) {
      setState(() => _error = s.errPinMismatch);
      return;
    }
    setState(() {
      _savingPin = true;
      _error = null;
    });
    try {
      await ref.read(sessionProvider.notifier).setDevicePin(pin);
      _pinCtrl.clear();
      _pinConfirmCtrl.clear();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(s.pinSavedMsg)),
        );
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _savingPin = false);
    }
  }

  Future<void> _removePin() async {
    final s = ref.read(stringsProvider);
    await ref.read(sessionProvider.notifier).removeDevicePin();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.pinRemovedMsg)),
      );
    }
  }

  Future<void> _savePassword() async {
    final s = ref.read(stringsProvider);
    final newPw = _newPasswordCtrl.text;
    if (newPw.length < 8) {
      setState(() => _error = s.newPasswordLabel);
      return;
    }
    setState(() {
      _savingPassword = true;
      _error = null;
    });
    try {
      await ref.read(sessionProvider.notifier).updatePassword(
            currentPassword: _curPasswordCtrl.text.isEmpty ? null : _curPasswordCtrl.text,
            password: newPw,
          );
      _curPasswordCtrl.clear();
      _newPasswordCtrl.clear();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(s.passwordSavedMsg)),
        );
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _savingPassword = false);
    }
  }

  Future<void> _saveLocation() async {
    final s = ref.read(stringsProvider);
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
          SnackBar(content: Text(s.locationSavedMsg)),
        );
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _savingLocation = false);
    }
  }

  Future<void> _downloadData() async {
    final s = ref.read(stringsProvider);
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
                Text(
                  s.exportSheetTitle,
                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: DreamaColors.ink),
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
                      SnackBar(content: Text(s.exportCopiedMsg)),
                    );
                  },
                  child: Text(s.copyExportCta),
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
    final s = ref.read(stringsProvider);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: Text(s.deleteDialogTitle),
        content: Text(s.deleteDialogBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: Text(s.cancelCta),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: DreamaColors.emergencyAlert,
              foregroundColor: DreamaColors.onEmergencyAlert,
              minimumSize: const Size(120, 44),
            ),
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            child: Text(s.deletePermanentlyCta),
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
                Text(s.accountHeading, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: DreamaColors.ink)),
                const SizedBox(height: DreamaSpacing.xs),
                Text(
                  user?.email ?? s.signedInFallback,
                  style: const TextStyle(fontSize: 15, color: DreamaColors.ink),
                ),
                if (user?.username != null && user!.username!.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text('@${user.username}', style: const TextStyle(fontSize: 14, color: DreamaColors.duskIndigo, fontWeight: FontWeight.w600)),
                ],
                if (user?.consentVersion != null) ...[
                  const SizedBox(height: DreamaSpacing.xs),
                  Text(
                    s.consentPolicyVersion(user!.consentVersion!),
                    style: const TextStyle(fontSize: 13, color: DreamaColors.mutedText),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: DreamaSpacing.lg),
        // Personal details: Name, Username, Gender
        Card(
          child: Padding(
            padding: const EdgeInsets.all(DreamaSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s.personalDetailsTitle, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: DreamaColors.ink)),
                const SizedBox(height: DreamaSpacing.md),
                DreamaFieldLabel(s.fullNameLabel),
                TextField(
                  key: const Key('profile_name_input'),
                  controller: _nameCtrl,
                  decoration: InputDecoration(hintText: s.fullNameHint),
                ),
                const SizedBox(height: DreamaSpacing.md),
                DreamaFieldLabel(s.usernameLabel, helper: s.usernameHelper),
                TextField(
                  key: const Key('profile_username_input'),
                  controller: _usernameCtrl,
                  autocorrect: false,
                  decoration: InputDecoration(hintText: s.usernameHint),
                ),
                const SizedBox(height: DreamaSpacing.md),
                DreamaFieldLabel(s.genderLabel, helper: s.genderNote),
                Row(
                  children: [
                    Expanded(
                      child: DreamaOptionTile(
                        key: const Key('profile_gender_male'),
                        label: s.male,
                        selected: _gender == 'male',
                        onTap: () => setState(() => _gender = 'male'),
                      ),
                    ),
                    const SizedBox(width: DreamaSpacing.sm),
                    Expanded(
                      child: DreamaOptionTile(
                        key: const Key('profile_gender_female'),
                        label: s.female,
                        selected: _gender == 'female',
                        onTap: () => setState(() => _gender = 'female'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: DreamaSpacing.lg),
                FilledButton(
                  key: const Key('profile_save_personal_button'),
                  onPressed: _savingPersonal ? null : _savePersonal,
                  child: Text(s.savePersonalCta),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: DreamaSpacing.lg),
        // Quick Re-Login Device PIN
        Card(
          child: Padding(
            padding: const EdgeInsets.all(DreamaSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s.pinSectionTitle, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: DreamaColors.ink)),
                const SizedBox(height: DreamaSpacing.xs),
                Text(s.pinSectionDesc, style: const TextStyle(fontSize: 13, color: DreamaColors.mutedText, height: 1.4)),
                const SizedBox(height: DreamaSpacing.xs),
                Text(
                  session.hasDevicePin ? s.pinActiveStatus : s.pinNotSetStatus,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: session.hasDevicePin ? DreamaColors.riskLow : DreamaColors.mutedText,
                  ),
                ),
                const SizedBox(height: DreamaSpacing.md),
                DreamaFieldLabel(s.newPinLabel),
                TextField(
                  key: const Key('profile_pin_input'),
                  controller: _pinCtrl,
                  obscureText: true,
                  keyboardType: TextInputType.number,
                  maxLength: 4,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: const InputDecoration(counterText: '', hintText: '••••'),
                ),
                const SizedBox(height: DreamaSpacing.sm),
                DreamaFieldLabel(s.confirmPinLabel),
                TextField(
                  key: const Key('profile_pin_confirm_input'),
                  controller: _pinConfirmCtrl,
                  obscureText: true,
                  keyboardType: TextInputType.number,
                  maxLength: 4,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: const InputDecoration(counterText: '', hintText: '••••'),
                ),
                const SizedBox(height: DreamaSpacing.md),
                OutlinedButton(
                  key: const Key('profile_save_pin_button'),
                  onPressed: _savingPin ? null : _savePin,
                  child: Text(s.savePinCta),
                ),
                if (session.hasDevicePin || session.canUseBiometricUnlock) ...[
                  const SizedBox(height: DreamaSpacing.sm),
                  OutlinedButton(
                    key: const Key('profile_lock_now_button'),
                    onPressed: () => ref.read(sessionProvider.notifier).lockWithPin(),
                    child: Text(s.lockNowCta),
                  ),
                ],
                if (session.hasDevicePin) ...[
                  const SizedBox(height: DreamaSpacing.sm),
                  TextButton(
                    key: const Key('profile_remove_pin_button'),
                    onPressed: _removePin,
                    child: Text(s.removePinCta),
                  ),
                ],
                const Divider(height: 24),
                Text(s.biometricTitle, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: DreamaColors.ink)),
                const SizedBox(height: DreamaSpacing.xs),
                if (session.biometricReady)
                  SwitchListTile(
                    key: const Key('profile_biometric_switch'),
                    contentPadding: EdgeInsets.zero,
                    title: Text(s.biometricDesc, style: const TextStyle(fontSize: 13, color: DreamaColors.mutedText)),
                    value: session.biometricEnabled,
                    onChanged: (v) async {
                      final ok = await ref.read(sessionProvider.notifier).setBiometricEnabled(
                            v,
                            reason: s.biometricReason,
                          );
                      if (!ok && mounted) {
                        setState(() => _error = s.biometricFailed);
                      }
                    },
                  )
                else
                  Text(
                    s.biometricUnavailable,
                    style: const TextStyle(fontSize: 13, color: DreamaColors.mutedText),
                  ),
                const SizedBox(height: DreamaSpacing.xs),
                Text(
                  s.inactivityPolicyNote,
                  style: const TextStyle(fontSize: 12, color: DreamaColors.mutedText),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: DreamaSpacing.lg),
        // Password + Email OTP 2FA Setup
        Card(
          child: Padding(
            padding: const EdgeInsets.all(DreamaSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s.password2faTitle, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: DreamaColors.ink)),
                const SizedBox(height: DreamaSpacing.xs),
                Text(s.password2faBody, style: const TextStyle(fontSize: 13, color: DreamaColors.mutedText, height: 1.4)),
                if (user?.hasPassword == true) ...[
                  const SizedBox(height: DreamaSpacing.xs),
                  Text(s.password2faEnabled, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: DreamaColors.riskLow)),
                  const SizedBox(height: DreamaSpacing.md),
                  DreamaFieldLabel(s.currentPasswordLabel),
                  TextField(
                    controller: _curPasswordCtrl,
                    obscureText: true,
                  ),
                ],
                const SizedBox(height: DreamaSpacing.md),
                DreamaFieldLabel(s.newPasswordLabel),
                TextField(
                  key: const Key('profile_new_password_input'),
                  controller: _newPasswordCtrl,
                  obscureText: true,
                ),
                const SizedBox(height: DreamaSpacing.md),
                OutlinedButton(
                  key: const Key('profile_save_password_button'),
                  onPressed: _savingPassword ? null : _savePassword,
                  child: Text(s.savePasswordCta),
                ),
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
                      decoration: InputDecoration(hintText: s.selectStateHint),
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
                      decoration: InputDecoration(hintText: s.selectLgaHint),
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
        // Checkup schedule & reminders
        Card(
          key: const Key('profile_checkup_schedule_card'),
          child: Padding(
            padding: const EdgeInsets.all(DreamaSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s.scheduleTitle, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: DreamaColors.ink)),
                const SizedBox(height: DreamaSpacing.xs),
                Text(
                  session.checkupSchedule.enabled && session.checkupSchedule.nextDueAt != null
                      ? '${s.scheduleSummaryLabel(session.checkupSchedule.intervalValue, session.checkupSchedule.intervalUnit.name)} · ${formatShortDateTime(session.checkupSchedule.nextDueAt!)}'
                      : s.scheduleOffLabel,
                  style: const TextStyle(fontSize: 13, color: DreamaColors.mutedText, height: 1.4),
                ),
                const SizedBox(height: DreamaSpacing.md),
                OutlinedButton(
                  key: const Key('profile_edit_schedule_button'),
                  onPressed: () => showCheckupScheduleSheet(context, ref),
                  child: Text(session.checkupSchedule.enabled ? s.scheduleEditCta : s.scheduleSetCta),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: DreamaSpacing.lg),
        // Change Check-ins & Context Survey Consent + Doctor Share
        Card(
          child: Padding(
            padding: const EdgeInsets.all(DreamaSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s.checkinsSettingTitle, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: DreamaColors.ink)),
                const SizedBox(height: DreamaSpacing.xs),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(s.myChangesTitle, style: const TextStyle(fontSize: 14)),
                  value: user?.checkinsEnabled ?? true,
                  onChanged: (v) async {
                    try {
                      await ref.read(sessionProvider.notifier).updateProfile(checkinsEnabled: v);
                    } catch (e) {
                      if (mounted) setState(() => _error = e.toString());
                    }
                  },
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(s.contextConsentTitle, style: const TextStyle(fontSize: 14)),
                  value: user?.contextSurveyConsented ?? false,
                  onChanged: (v) async {
                    try {
                      await ref.read(sessionProvider.notifier).recordContextConsent(accepted: v);
                    } catch (e) {
                      if (mounted) setState(() => _error = e.toString());
                    }
                  },
                ),
                const SizedBox(height: DreamaSpacing.sm),
                OutlinedButton(
                  key: const Key('profile_share_doctor_button'),
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(builder: (_) => const ShareWithDoctorScreen()),
                    );
                  },
                  child: Text(s.shareDoctorTitle),
                ),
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
                Text(s.privacyDataRightsTitle, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: DreamaColors.ink)),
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
