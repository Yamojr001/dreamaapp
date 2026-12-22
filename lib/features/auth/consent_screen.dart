import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/dreama_theme.dart';
import '../shared/app_providers.dart';
import '../shared/dreama_widgets.dart';
import 'location_step_screen.dart';

class ConsentScreen extends ConsumerStatefulWidget {
  const ConsentScreen({
    super.key,
    this.onOnboardingFinished,
  });

  final VoidCallback? onOnboardingFinished;

  @override
  ConsumerState<ConsentScreen> createState() => _ConsentScreenState();
}

class _ConsentScreenState extends ConsumerState<ConsentScreen> {
  bool _accepted = false;
  bool _saving = false;
  String? _error;

  Future<void> _submit() async {
    if (!_accepted) {
      setState(() => _error = 'Tick the consent box before continuing.');
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      await ref.read(sessionProvider.notifier).recordConsent(policyVersion: '1.0');
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => LocationStepScreen(
            onOnboardingFinished: widget.onOnboardingFinished,
          ),
        ),
      );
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

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            const DreamaBrandLogo(size: 26, borderRadius: 6),
            const SizedBox(width: DreamaSpacing.sm),
            Expanded(child: Text(s.consentTitle)),
          ],
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(DreamaSpacing.s2xl),
          children: [
            Text(
              s.consentIntro,
              style: const TextStyle(fontSize: 16, color: DreamaColors.ink, height: 1.5),
            ),
            const SizedBox(height: DreamaSpacing.lg),
            _infoSection(s.consentCollectTitle, s.consentCollectBody),
            const SizedBox(height: DreamaSpacing.md),
            _infoSection(s.consentWhyTitle, s.consentWhyBody),
            const SizedBox(height: DreamaSpacing.md),
            _infoSection(s.consentWhoTitle, s.consentWhoBody),
            const SizedBox(height: DreamaSpacing.md),
            DreamaInfoNotice(message: s.adaCutoffNotice),
            const SizedBox(height: DreamaSpacing.xl),
            DreamaOptionTile(
              label: s.consentCheckboxLabel,
              selected: _accepted,
              multiSelect: true,
              onTap: () => setState(() {
                _accepted = !_accepted;
                if (_accepted) _error = null;
              }),
            ),
            if (_error != null) ...[
              const SizedBox(height: DreamaSpacing.lg),
              DreamaErrorBanner(message: _error!),
            ],
            const SizedBox(height: DreamaSpacing.s2xl),
            FilledButton(
              onPressed: _saving ? null : _submit,
              child: _saving
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2, color: DreamaColors.onDuskIndigo),
                    )
                  : Text(s.consentSubmitCta),
            ),
          ],
        ),
      ),
    );
  }

  Widget _infoSection(String title, String body) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(DreamaSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: DreamaColors.ink),
            ),
            const SizedBox(height: DreamaSpacing.xs),
            Text(
              body,
              style: const TextStyle(fontSize: 14, color: DreamaColors.mutedText, height: 1.45),
            ),
          ],
        ),
      ),
    );
  }
}
