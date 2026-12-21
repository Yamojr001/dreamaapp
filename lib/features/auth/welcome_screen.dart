import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/dreama_theme.dart';
import '../shared/app_providers.dart';
import '../shared/dreama_widgets.dart';
import 'create_account_screen.dart';

class WelcomeScreen extends ConsumerWidget {
  const WelcomeScreen({
    super.key,
    this.onStartAuth,
    this.onOnboardingFinished,
  });

  /// Optional test/host hook when user taps Start screening or Sign in.
  final VoidCallback? onStartAuth;

  /// Callback passed down through auth -> consent -> location upon completion.
  final VoidCallback? onOnboardingFinished;

  void _openAuth(BuildContext context) {
    if (onStartAuth != null) {
      onStartAuth!();
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CreateAccountScreen(
          onOnboardingFinished: onOnboardingFinished,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lang = ref.watch(languageProvider);
    final s = ref.watch(stringsProvider);

    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              padding: const EdgeInsets.all(DreamaSpacing.s2xl),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: constraints.maxHeight - DreamaSpacing.s2xl * 2,
                ),
                child: IntrinsicHeight(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.local_hospital_sharp,
                            color: DreamaColors.duskIndigo,
                            size: 28,
                          ),
                          const SizedBox(width: DreamaSpacing.sm),
                          Text(
                            s.appName,
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w600,
                              color: DreamaColors.ink,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: DreamaSpacing.s3xl),
                      Text(
                        s.welcomeHeadline,
                        style: const TextStyle(
                          fontSize: 30,
                          fontWeight: FontWeight.w600,
                          color: DreamaColors.ink,
                          height: 1.2,
                        ),
                      ),
                      const SizedBox(height: DreamaSpacing.md),
                      Text(
                        s.welcomeSubtext,
                        style: const TextStyle(
                          fontSize: 16,
                          color: DreamaColors.mutedText,
                          height: 1.5,
                        ),
                      ),
                      const SizedBox(height: DreamaSpacing.s2xl),
                      Text(
                        s.chooseLanguage,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: DreamaColors.ink,
                        ),
                      ),
                      const SizedBox(height: DreamaSpacing.md),
                      DreamaOptionTile(
                        label: 'English',
                        selected: lang == 'en',
                        onTap: () => ref.read(languageProvider.notifier).state = 'en',
                      ),
                      const SizedBox(height: DreamaSpacing.sm),
                      DreamaOptionTile(
                        label: 'Hausa (ɓ, ɗ, ƙ, ƴ)',
                        selected: lang == 'ha',
                        onTap: () => ref.read(languageProvider.notifier).state = 'ha',
                      ),
                      const Spacer(),
                      const SizedBox(height: DreamaSpacing.s2xl),
                      FilledButton(
                        onPressed: () => _openAuth(context),
                        child: Text(s.startScreeningCta),
                      ),
                      const SizedBox(height: DreamaSpacing.md),
                      OutlinedButton(
                        onPressed: () => _openAuth(context),
                        child: Text(s.signInExistingCta),
                      ),
                      const SizedBox(height: DreamaSpacing.lg),
                      DreamaDisclaimerText(s.disclaimer),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
