import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/dreama_theme.dart';
import '../shared/app_providers.dart';
import '../shared/dreama_widgets.dart';
import 'consent_screen.dart';
import 'location_step_screen.dart';

class VerifyCodeScreen extends ConsumerStatefulWidget {
  const VerifyCodeScreen({
    super.key,
    required this.email,
    this.passwordFor2fa,
    this.displayTarget,
    this.expiresInSeconds = 600,
    this.onOnboardingFinished,
  });

  final String email;
  final String? passwordFor2fa;
  final String? displayTarget;
  final int expiresInSeconds;
  final VoidCallback? onOnboardingFinished;

  @override
  ConsumerState<VerifyCodeScreen> createState() => _VerifyCodeScreenState();
}

class _VerifyCodeScreenState extends ConsumerState<VerifyCodeScreen> {
  final _codeController = TextEditingController();
  Timer? _resendTimer;
  int _resendSeconds = 30;
  bool _verifying = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _startResendCountdown();
  }

  void _startResendCountdown() {
    _resendTimer?.cancel();
    setState(() => _resendSeconds = 30);
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_resendSeconds <= 1) {
        timer.cancel();
        setState(() => _resendSeconds = 0);
      } else {
        setState(() => _resendSeconds -= 1);
      }
    });
  }

  @override
  void dispose() {
    _resendTimer?.cancel();
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _verify() async {
    final s = ref.read(stringsProvider);
    final code = _codeController.text.trim();
    if (!RegExp(r'^[0-9]{6}$').hasMatch(code)) {
      setState(() => _error = s.errEnter6Digit);
      return;
    }

    setState(() {
      _verifying = true;
      _error = null;
    });

    final lang = ref.read(languageProvider);
    final api = ref.read(dreamaApiProvider);

    try {
      final session = widget.passwordFor2fa != null
          ? (await api.loginWithPassword(
              identifier: widget.email,
              password: widget.passwordFor2fa!,
              otpCode: code,
              language: lang,
            ))
              .session
          : await api.verifyOtp(
              email: widget.email,
              code: code,
              language: lang,
            );

      if (session == null) {
        throw Exception(s.errEnter6Digit);
      }

      ref.read(sessionProvider.notifier).setAuthenticated(session);

      if (!mounted) return;
      if (!session.user.hasConsent) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute<void>(
            builder: (_) => ConsentScreen(
              onOnboardingFinished: widget.onOnboardingFinished,
            ),
          ),
        );
      } else if (session.user.state == null || session.user.state!.isEmpty) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute<void>(
            builder: (_) => LocationStepScreen(
              onOnboardingFinished: widget.onOnboardingFinished,
            ),
          ),
        );
      } else {
        if (widget.onOnboardingFinished != null) {
          widget.onOnboardingFinished!();
        } else {
          Navigator.of(context).popUntil((route) => route.isFirst);
        }
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _verifying = false);
    }
  }

  Future<void> _resend() async {
    final lang = ref.read(languageProvider);
    final api = ref.read(dreamaApiProvider);
    setState(() => _error = null);
    try {
      if (widget.passwordFor2fa != null) {
        await api.loginWithPassword(
          identifier: widget.email,
          password: widget.passwordFor2fa!,
          language: lang,
        );
      } else {
        await api.requestOtp(email: widget.email, language: lang);
      }
      if (mounted) _startResendCountdown();
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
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
            Expanded(child: Text(s.verifyTitle)),
          ],
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(DreamaSpacing.s2xl),
          children: [
            Text(
              s.verifyCodePrompt(widget.displayTarget ?? widget.email),
              style: const TextStyle(fontSize: 16, color: DreamaColors.mutedText, height: 1.5),
            ),
            const SizedBox(height: DreamaSpacing.s2xl),
            DreamaFieldLabel(s.verifyCodeLabel),
            TextField(
              key: const Key('otp_code_input'),
              controller: _codeController,
              keyboardType: TextInputType.number,
              maxLength: 6,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              style: const TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w600,
                letterSpacing: 6,
                color: DreamaColors.ink,
              ),
              decoration: const InputDecoration(
                counterText: '',
                hintText: '000000',
              ),
              onSubmitted: (_) => _verify(),
            ),
            if (_error != null) ...[
              const SizedBox(height: DreamaSpacing.lg),
              DreamaErrorBanner(message: _error!),
            ],
            const SizedBox(height: DreamaSpacing.s2xl),
            FilledButton(
              onPressed: _verifying ? null : _verify,
              child: _verifying
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2, color: DreamaColors.onDuskIndigo),
                    )
                  : Text(s.verifyCta),
            ),
            const SizedBox(height: DreamaSpacing.md),
            OutlinedButton(
              onPressed: _resendSeconds == 0 ? _resend : null,
              child: Text(
                _resendSeconds == 0
                    ? s.resendCodeCta
                    : '${s.resendCodeCta} (${_resendSeconds}s)',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
