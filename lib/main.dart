import 'dart:async';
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

class _DreamaAppState extends ConsumerState<DreamaApp> with WidgetsBindingObserver {
  Timer? _inactivityTimer;
  DateTime? _lastActivityAt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Future.microtask(() {
      if (mounted) {
        ref.read(sessionProvider.notifier).hydratePersistedSession();
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _inactivityTimer?.cancel();
    super.dispose();
  }

  void _resetInactivityTimer() {
    _inactivityTimer?.cancel();
    final session = ref.read(sessionProvider);
    if (!session.isSignedIn || session.pinLocked) {
      return;
    }
    final now = ref.read(clockProvider)();
    _lastActivityAt = now;
    final timeout = ref.read(inactivityLockDurationProvider);
    _inactivityTimer = Timer(timeout, () {
      if (!mounted) return;
      final current = ref.read(sessionProvider);
      if (current.isSignedIn && !current.pinLocked) {
        ref.read(sessionProvider.notifier).lockForInactivity();
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final session = ref.read(sessionProvider);
    if (!session.isSignedIn || session.pinLocked) return;

    final now = ref.read(clockProvider)();
    if (state == AppLifecycleState.paused || state == AppLifecycleState.inactive) {
      _lastActivityAt ??= now;
      _inactivityTimer?.cancel();
    } else if (state == AppLifecycleState.resumed) {
      final timeout = ref.read(inactivityLockDurationProvider);
      if (_lastActivityAt != null && now.difference(_lastActivityAt!) >= timeout) {
        ref.read(sessionProvider.notifier).lockForInactivity();
      } else {
        _resetInactivityTimer();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);

    ref.listen<DreamaSessionState>(sessionProvider, (prev, next) {
      if (next.isSignedIn && !next.pinLocked) {
        if (prev == null || !prev.isSignedIn || prev.pinLocked) {
          _resetInactivityTimer();
        }
      } else {
        _inactivityTimer?.cancel();
      }
    });

    if (session.isSignedIn && !session.pinLocked && _inactivityTimer == null) {
      _resetInactivityTimer();
    }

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

    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => _resetInactivityTimer(),
      onPointerMove: (_) => _resetInactivityTimer(),
      child: MaterialApp(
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
      ),
    );
  }
}
