import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/dreama_theme.dart';
import '../shared/app_providers.dart';
import '../shared/dreama_widgets.dart';

enum _UnlockMethod { biometric, pin, password, otp }

/// Multi-method Re-Login & 5-Minute Inactivity Lock screen.
/// Supports Face ID / Fingerprint (when hardware is available & enabled),
/// 4-digit Device PIN, Password (+ Email OTP 2FA), and Email OTP.
class PinLockScreen extends ConsumerStatefulWidget {
  const PinLockScreen({super.key});

  @override
  ConsumerState<PinLockScreen> createState() => _PinLockScreenState();
}

class _PinLockScreenState extends ConsumerState<PinLockScreen> {
  _UnlockMethod? _selectedMethod;
  String _pin = '';
  bool _checking = false;
  String? _error;

  // Password + 2FA state
  final _passwordCtrl = TextEditingController();
  final _twoFactorOtpCtrl = TextEditingController();
  bool _passwordNeedsOtp = false;

  // Email OTP state
  final _emailOtpCtrl = TextEditingController();
  bool _emailOtpSent = false;

  @override
  void initState() {
    super.initState();
    Future.microtask(() async {
      if (!mounted) return;
      final session = ref.read(sessionProvider);
      if (session.canUseBiometricUnlock && !session.hasDevicePin) {
        await _tryBiometric();
      }
    });
  }

  @override
  void dispose() {
    _passwordCtrl.dispose();
    _twoFactorOtpCtrl.dispose();
    _emailOtpCtrl.dispose();
    super.dispose();
  }

  List<_UnlockMethod> _availableMethods(DreamaSessionState session) {
    return [
      if (session.canUseBiometricUnlock) _UnlockMethod.biometric,
      if (session.hasDevicePin) _UnlockMethod.pin,
      if (session.user?.hasPassword == true) _UnlockMethod.password,
      _UnlockMethod.otp,
    ];
  }

  _UnlockMethod _activeMethod(DreamaSessionState session) {
    final avail = _availableMethods(session);
    if (_selectedMethod != null && avail.contains(_selectedMethod)) {
      return _selectedMethod!;
    }
    if (avail.contains(_UnlockMethod.pin)) return _UnlockMethod.pin;
    return avail.first;
  }

  Future<void> _tryBiometric() async {
    if (_checking) return;
    setState(() {
      _checking = true;
      _error = null;
    });
    try {
      final s = ref.read(stringsProvider);
      final ok = await ref.read(sessionProvider.notifier).unlockWithBiometrics(reason: s.biometricReason);
      if (!mounted) return;
      if (!ok) {
        setState(() => _error = s.biometricFailed);
      }
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  Future<void> _appendDigit(String digit) async {
    if (_checking || _pin.length >= 4) return;
    setState(() {
      _pin += digit;
      _error = null;
    });
    if (_pin.length == 4) {
      await _verifyPin();
    }
  }

  void _backspace() {
    if (_checking || _pin.isEmpty) return;
    setState(() {
      _pin = _pin.substring(0, _pin.length - 1);
      _error = null;
    });
  }

  Future<void> _verifyPin() async {
    setState(() => _checking = true);
    try {
      final result = await ref.read(sessionProvider.notifier).unlockWithPin(_pin);
      if (!mounted) return;
      if (!result.ok) {
        final s = ref.read(stringsProvider);
        setState(() {
          _pin = '';
          _error = result.lockedOut
              ? s.pinUseEmailInstead
              : s.pinWrongAttempts(result.remainingAttempts);
        });
      }
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  Future<void> _submitPasswordUnlock() async {
    final user = ref.read(sessionProvider).user;
    final identifier = user?.email ?? user?.username ?? '';
    if (identifier.isEmpty) return;
    final password = _passwordCtrl.text;
    if (password.isEmpty) return;

    setState(() {
      _checking = true;
      _error = null;
    });
    try {
      final lang = ref.read(languageProvider);
      final res = await ref.read(dreamaApiProvider).loginWithPassword(
            identifier: identifier,
            password: password,
            otpCode: _passwordNeedsOtp ? _twoFactorOtpCtrl.text.trim() : null,
            language: lang,
          );
      if (!mounted) return;
      if (res.requiresTwoFactor) {
        setState(() => _passwordNeedsOtp = true);
      } else if (res.session != null) {
        ref.read(sessionProvider.notifier).unlockWithFreshSession(res.session!);
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  Future<void> _sendEmailOtp() async {
    final user = ref.read(sessionProvider).user;
    final identifier = user?.email ?? user?.username ?? '';
    if (identifier.isEmpty) return;

    setState(() {
      _checking = true;
      _error = null;
    });
    try {
      await ref.read(dreamaApiProvider).requestOtp(
            email: identifier,
            language: ref.read(languageProvider),
          );
      if (!mounted) return;
      setState(() => _emailOtpSent = true);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  Future<void> _verifyEmailOtp() async {
    final user = ref.read(sessionProvider).user;
    final identifier = user?.email ?? user?.username ?? '';
    final code = _emailOtpCtrl.text.trim();
    if (identifier.isEmpty || code.length != 6) return;

    setState(() {
      _checking = true;
      _error = null;
    });
    try {
      final session = await ref.read(dreamaApiProvider).verifyOtp(
            email: identifier,
            code: code,
            language: ref.read(languageProvider),
          );
      if (!mounted) return;
      ref.read(sessionProvider.notifier).unlockWithFreshSession(session);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(stringsProvider);
    final lang = ref.watch(languageProvider);
    final session = ref.watch(sessionProvider);
    final name = session.user?.displayName ?? '';
    final methods = _availableMethods(session);
    final active = _activeMethod(session);

    return Scaffold(
      appBar: AppBar(
        title: Text(s.pinUnlockTitle),
        actions: [
          TextButton(
            onPressed: () {
              ref.read(languageProvider.notifier).state = lang == 'ha' ? 'en' : 'ha';
            },
            child: Text(lang == 'ha' ? 'EN' : 'HA'),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(
              horizontal: DreamaSpacing.s2xl,
              vertical: DreamaSpacing.lg,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Icon(
                  active == _UnlockMethod.biometric
                      ? (session.biometricHasFace ? Icons.face_sharp : Icons.fingerprint_sharp)
                      : Icons.lock_outline_sharp,
                  size: 36,
                  color: DreamaColors.duskIndigo,
                ),
                const SizedBox(height: DreamaSpacing.md),
                Text(
                  s.pinWelcomeBack(name),
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600, color: DreamaColors.ink),
                ),
                const SizedBox(height: DreamaSpacing.xs),
                Text(
                  session.lockedByInactivity ? s.inactivityLockNotice : s.pinUnlockSubtitle,
                  key: const Key('lock_screen_subtitle'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 14, color: DreamaColors.mutedText),
                ),
                if (methods.length > 1) ...[
                  const SizedBox(height: DreamaSpacing.md),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    alignment: WrapAlignment.center,
                    children: [
                      for (final m in methods)
                        ChoiceChip(
                          key: Key('unlock_tab_${m.name}'),
                          label: Text(switch (m) {
                            _UnlockMethod.biometric => s.methodBiometricTab,
                            _UnlockMethod.pin => s.methodPinTab,
                            _UnlockMethod.password => s.methodPasswordTab,
                            _UnlockMethod.otp => s.methodOtpTab,
                          }),
                          selected: active == m,
                          onSelected: (_) => setState(() {
                            _selectedMethod = m;
                            _error = null;
                          }),
                        ),
                    ],
                  ),
                ],
                if (_error != null) ...[
                  const SizedBox(height: DreamaSpacing.md),
                  DreamaErrorBanner(message: _error!),
                ],
                const SizedBox(height: DreamaSpacing.lg),

                if (active == _UnlockMethod.biometric) ...[
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 320),
                    child: FilledButton.icon(
                      key: const Key('biometric_unlock_button'),
                      onPressed: _checking ? null : _tryBiometric,
                      icon: Icon(session.biometricHasFace ? Icons.face_sharp : Icons.fingerprint_sharp),
                      label: Text(
                        s.biometricUnlockCta(
                          hasFace: session.biometricHasFace,
                          hasFingerprint: session.biometricHasFingerprint,
                        ),
                      ),
                    ),
                  ),
                ] else if (active == _UnlockMethod.pin) ...[
                  // 4-dot PIN indicator
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(4, (i) {
                      final filled = i < _pin.length;
                      return Container(
                        margin: const EdgeInsets.symmetric(horizontal: 10),
                        width: 18,
                        height: 18,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: filled ? DreamaColors.duskIndigo : DreamaColors.surface,
                          border: Border.all(
                            color: filled ? DreamaColors.duskIndigo : DreamaColors.borderControl,
                            width: 2,
                          ),
                        ),
                      );
                    }),
                  ),
                  const SizedBox(height: DreamaSpacing.lg),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 300),
                    child: Column(
                      children: [
                        for (final row in const [
                          ['1', '2', '3'],
                          ['4', '5', '6'],
                          ['7', '8', '9'],
                        ])
                          Padding(
                            padding: const EdgeInsets.only(bottom: DreamaSpacing.md),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                              children: [
                                for (final d in row)
                                  _PinKeyButton(
                                    key: Key('pin_key_$d'),
                                    label: d,
                                    onTap: () => _appendDigit(d),
                                  ),
                              ],
                            ),
                          ),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: [
                            if (session.canUseBiometricUnlock)
                              SizedBox(
                                width: 72,
                                height: 56,
                                child: IconButton(
                                  key: const Key('keypad_biometric_button'),
                                  onPressed: _tryBiometric,
                                  icon: Icon(
                                    session.biometricHasFace ? Icons.face_sharp : Icons.fingerprint_sharp,
                                    color: DreamaColors.duskIndigo,
                                  ),
                                ),
                              )
                            else
                              const SizedBox(width: 72, height: 56),
                            _PinKeyButton(
                              key: const Key('pin_key_0'),
                              label: '0',
                              onTap: () => _appendDigit('0'),
                            ),
                            SizedBox(
                              width: 72,
                              height: 56,
                              child: IconButton(
                                key: const Key('pin_key_backspace'),
                                onPressed: _backspace,
                                icon: const Icon(Icons.backspace_outlined, color: DreamaColors.ink),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ] else if (active == _UnlockMethod.password) ...[
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 340),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextField(
                          key: const Key('unlock_password_input'),
                          controller: _passwordCtrl,
                          obscureText: true,
                          enabled: !_passwordNeedsOtp,
                          decoration: InputDecoration(labelText: s.passwordLabel),
                        ),
                        if (_passwordNeedsOtp) ...[
                          const SizedBox(height: DreamaSpacing.sm),
                          TextField(
                            key: const Key('unlock_password_otp_input'),
                            controller: _twoFactorOtpCtrl,
                            keyboardType: TextInputType.number,
                            maxLength: 6,
                            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                            decoration: InputDecoration(
                              counterText: '',
                              labelText: s.verifyCodeLabel,
                            ),
                          ),
                        ],
                        const SizedBox(height: DreamaSpacing.md),
                        FilledButton(
                          key: const Key('unlock_password_submit'),
                          onPressed: _checking ? null : _submitPasswordUnlock,
                          child: Text(_passwordNeedsOtp ? s.verifyAndUnlockCta : s.unlockWithPasswordCta),
                        ),
                      ],
                    ),
                  ),
                ] else ...[
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 340),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (!_emailOtpSent)
                          FilledButton(
                            key: const Key('unlock_send_otp_button'),
                            onPressed: _checking ? null : _sendEmailOtp,
                            child: Text(s.sendEmailOtpCta),
                          )
                        else ...[
                          Text(s.otpSentToAccount, style: const TextStyle(fontSize: 13, color: DreamaColors.mutedText)),
                          const SizedBox(height: DreamaSpacing.sm),
                          TextField(
                            key: const Key('unlock_email_otp_input'),
                            controller: _emailOtpCtrl,
                            keyboardType: TextInputType.number,
                            maxLength: 6,
                            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                            decoration: InputDecoration(
                              counterText: '',
                              labelText: s.verifyCodeLabel,
                            ),
                          ),
                          const SizedBox(height: DreamaSpacing.md),
                          FilledButton(
                            key: const Key('unlock_verify_otp_button'),
                            onPressed: _checking ? null : _verifyEmailOtp,
                            child: Text(s.verifyAndUnlockCta),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: DreamaSpacing.md),
                TextButton(
                  key: const Key('pin_use_email_button'),
                  onPressed: () => ref.read(sessionProvider.notifier).signOut(),
                  child: Text(s.pinUseEmailInstead),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PinKeyButton extends StatelessWidget {
  const _PinKeyButton({super.key, required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 72,
      height: 56,
      child: OutlinedButton(
        onPressed: onTap,
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(72, 56),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(DreamaRadius.standard),
          ),
        ),
        child: Text(
          label,
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600, color: DreamaColors.ink),
        ),
      ),
    );
  }
}
