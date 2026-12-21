import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/dreama_theme.dart';
import '../shared/app_providers.dart';
import '../shared/dreama_widgets.dart';
import 'verify_code_screen.dart';

/// Email-only OTP sign-up / sign-in screen.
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
  final _emailController = TextEditingController();
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  String? _validateEmail() {
    final email = _emailController.text.trim();
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      return 'Enter a valid email address (for example amina@example.com).';
    }
    return null;
  }

  Future<void> _submit() async {
    final validationError = _validateEmail();
    if (validationError != null) {
      setState(() => _error = validationError);
      return;
    }

    setState(() {
      _submitting = true;
      _error = null;
    });

    final lang = ref.read(languageProvider);
    final api = ref.read(dreamaApiProvider);
    final email = _emailController.text.trim().toLowerCase();

    try {
      final expires = await api.requestOtp(email: email, language: lang);
      if (!mounted) return;
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => VerifyCodeScreen(
            email: email,
            expiresInSeconds: expires,
            onOnboardingFinished: widget.onOnboardingFinished,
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

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(stringsProvider);

    return Scaffold(
      appBar: AppBar(title: Text(s.createAccountTitle)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(DreamaSpacing.s2xl),
          children: [
            Text(
              s.createAccountSubtitle,
              style: const TextStyle(fontSize: 16, color: DreamaColors.mutedText, height: 1.5),
            ),
            const SizedBox(height: DreamaSpacing.s2xl),
            DreamaFieldLabel(s.emailLabel),
            TextField(
              key: const Key('auth_email_input'),
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              autocorrect: false,
              enableSuggestions: false,
              textInputAction: TextInputAction.done,
              decoration: InputDecoration(hintText: s.emailHint),
              onSubmitted: (_) => _submit(),
            ),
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
                  : Text(s.sendCodeCta),
            ),
          ],
        ),
      ),
    );
  }
}
