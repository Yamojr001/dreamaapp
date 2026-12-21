import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/dreama_theme.dart';
import '../shared/app_providers.dart';
import '../shared/dreama_widgets.dart';

/// Quick 4-digit Device Re-Login PIN screen shown when the user is already signed in on this device.
class PinLockScreen extends ConsumerStatefulWidget {
  const PinLockScreen({super.key});

  @override
  ConsumerState<PinLockScreen> createState() => _PinLockScreenState();
}

class _PinLockScreenState extends ConsumerState<PinLockScreen> {
  String _pin = '';
  bool _checking = false;
  String? _error;

  Future<void> _appendDigit(String digit) async {
    if (_checking || _pin.length >= 4) return;
    setState(() {
      _pin += digit;
      _error = null;
    });
    if (_pin.length == 4) {
      await _verify();
    }
  }

  void _backspace() {
    if (_checking || _pin.isEmpty) return;
    setState(() {
      _pin = _pin.substring(0, _pin.length - 1);
      _error = null;
    });
  }

  Future<void> _verify() async {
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

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(stringsProvider);
    final lang = ref.watch(languageProvider);
    final user = ref.watch(sessionProvider).user;
    final name = user?.displayName ?? '';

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
                const Icon(Icons.lock_outline_sharp, size: 36, color: DreamaColors.duskIndigo),
                const SizedBox(height: DreamaSpacing.md),
                Text(
                  s.pinWelcomeBack(name),
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600, color: DreamaColors.ink),
                ),
                const SizedBox(height: DreamaSpacing.xs),
                Text(
                  s.pinUnlockSubtitle,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 14, color: DreamaColors.mutedText),
                ),
                const SizedBox(height: DreamaSpacing.xl),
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
                if (_error != null) ...[
                  const SizedBox(height: DreamaSpacing.md),
                  DreamaErrorBanner(message: _error!),
                ],
                const SizedBox(height: DreamaSpacing.xl),
                // Tactile 3x4 numeric keypad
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
