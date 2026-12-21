import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/theme/dreama_theme.dart';
import 'features/auth/consent_screen.dart';
import 'features/auth/pin_lock_screen.dart';
import 'features/auth/welcome_screen.dart';
import 'features/home/main_shell_screen.dart';
import 'features/shared/app_providers.dart';

void main() {
  runApp(const ProviderScope(child: DreamaApp()));
}

class DreamaApp extends ConsumerStatefulWidget {
  const DreamaApp({super.key});

  @override
  ConsumerState<DreamaApp> createState() => _DreamaAppState();
}

class _DreamaAppState extends ConsumerState<DreamaApp> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (mounted) {
        ref.read(sessionProvider.notifier).hydratePersistedSession();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);

    Widget home;
    if (!session.isSignedIn) {
      home = const WelcomeScreen();
    } else if (session.pinLocked) {
      home = const PinLockScreen();
    } else if (!session.user!.hasConsent) {
      home = const ConsentScreen();
    } else {
      home = const MainShellScreen();
    }

    return MaterialApp(
      title: 'Dreama',
      debugShowCheckedModeBanner: false,
      theme: DreamaTheme.light(),
      // DreamaStrings handles EN and HA (ɓ, ɗ, ƙ, ƴ) natively without missing-delegate warnings.
      locale: const Locale('en'),
      supportedLocales: const [Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: home,
    );
  }
}
