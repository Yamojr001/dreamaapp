import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/dreama_theme.dart';
import '../shared/app_providers.dart';
import '../shared/dreama_widgets.dart';
import 'verify_code_screen.dart';

/// Member sign-up / sign-in screen supporting:
/// 1) Email or Username + 6-digit Email OTP
/// 2) Email or Username + Password + 6-digit Email OTP (2FA)
class CreateAccountScreen extends ConsumerStatefulWidget {
  const CreateAccountScreen({
    super.key,
    this.onOnboardingFinished,
  });

  final VoidCallback? onOnboardingFinished;

  @override
  ConsumerState<CreateAccountScreen> createState() => _CreateAccountScreenState();
}

class _CreateAccountScreenState extends ConsumerState<CreateAccountScreen> {
  final _identifierController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _usePassword2fa = false;
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _identifierController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  bool _isValidIdentifier(String raw) {
    final trimmed = raw.trim().toLowerCase();
    if (trimmed.contains('@')) {
      return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(trimmed);
    }
    return RegExp(r'^[a-z0-9._-]{3,40}$').hasMatch(trimmed);
  }

  Future<void> _submit() async {
    final s = ref.read(stringsProvider);
    final identifier = _identifierController.text.trim().toLowerCase();
    if (!_isValidIdentifier(identifier)) {
      setState(() => _error = s.errInvalidIdentifier);
      return;
    }

    final password = _passwordController.text;
    if (_usePassword2fa && password.isEmpty) {
      setState(() => _error = s.errEnterPassword);
      return;
    }

    setState(() {
      _submitting = true;
      _error = null;
    });

    final lang = ref.read(languageProvider);
    final api = ref.read(dreamaApiProvider);

    try {
      if (!_usePassword2fa) {
        final expires = await api.requestOtp(email: identifier, language: lang);
        if (!mounted) return;
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => VerifyCodeScreen(
              email: identifier,
              expiresInSeconds: expires,
              onOnboardingFinished: widget.onOnboardingFinished,
            ),
          ),
        );
      } else {
        final res = await api.loginWithPassword(
          identifier: identifier,
          password: password,
          language: lang,
        );
        if (!mounted) return;
        if (res.requiresTwoFactor) {
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => VerifyCodeScreen(
                email: identifier,
                passwordFor2fa: password,
                displayTarget: res.maskedEmail ?? identifier,
                expiresInSeconds: res.expiresInSeconds,
                onOnboardingFinished: widget.onOnboardingFinished,
              ),
            ),
          );
          return;
        }
        if (res.session != null) {
          ref.read(sessionProvider.notifier).setAuthenticated(res.session!);
          if (widget.onOnboardingFinished != null) {
            widget.onOnboardingFinished!();
          } else {
            Navigator.of(context).popUntil((route) => route.isFirst);
          }
        }
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(stringsProvider);

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            const DreamaBrandLogo(size: 26, borderRadius: 6),
            const SizedBox(width: DreamaSpacing.sm),
            Expanded(child: Text(s.createAccountTitle)),
          ],
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(DreamaSpacing.s2xl),
          children: [
            Row(
              children: [
                Expanded(
                  child: DreamaOptionTile(
                    key: const Key('auth_mode_otp'),
                    label: s.authModeOtp,
                    selected: !_usePassword2fa,
                    onTap: () => setState(() {
                      _usePassword2fa = false;
                      _error = null;
                    }),
                  ),
                ),
                const SizedBox(width: DreamaSpacing.sm),
                Expanded(
                  child: DreamaOptionTile(
                    key: const Key('auth_mode_password_2fa'),
                    label: s.authModePassword2fa,
                    selected: _usePassword2fa,
                    onTap: () => setState(() {
                      _usePassword2fa = true;
                      _error = null;
                    }),
                  ),
                ),
              ],
            ),
            const SizedBox(height: DreamaSpacing.lg),
            Text(
              s.createAccountSubtitle,
              style: const TextStyle(fontSize: 15, color: DreamaColors.mutedText, height: 1.5),
            ),
            const SizedBox(height: DreamaSpacing.xl),
            DreamaFieldLabel(s.identifierLabel),
            TextField(
              key: const Key('auth_email_input'),
              controller: _identifierController,
              keyboardType: TextInputType.emailAddress,
              autocorrect: false,
              enableSuggestions: false,
              textInputAction: _usePassword2fa ? TextInputAction.next : TextInputAction.done,
              decoration: InputDecoration(hintText: s.identifierHint),
              onSubmitted: _usePassword2fa ? null : (_) => _submit(),
            ),
            if (_usePassword2fa) ...[
              const SizedBox(height: DreamaSpacing.lg),
              DreamaFieldLabel(s.passwordLabel),
              TextField(
                key: const Key('auth_password_input'),
                controller: _passwordController,
                obscureText: true,
                textInputAction: TextInputAction.done,
                decoration: InputDecoration(hintText: s.passwordHint),
                onSubmitted: (_) => _submit(),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: DreamaSpacing.lg),
              DreamaErrorBanner(message: _error!),
            ],
            const SizedBox(height: DreamaSpacing.s2xl),
            FilledButton(
              onPressed: _submitting ? null : _submit,
              child: _submitting
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2, color: DreamaColors.onDuskIndigo),
                    )
                  : Text(_usePassword2fa ? s.continue2faCta : s.sendCodeCta),
            ),
          ],
        ),
      ),
    );
  }
}
