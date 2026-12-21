import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/dreama_theme.dart';
import '../history/history_screen.dart';
import '../ogtt/ogtt_flow_screen.dart';
import '../profile/profile_screen.dart';
import '../screening/screening_wizard_screen.dart';
import '../shared/app_providers.dart';
import 'home_screen.dart';

/// Main 4-tab clinical navigation shell (Home, Screen, History, Profile).
class MainShellScreen extends ConsumerStatefulWidget {
  const MainShellScreen({super.key});

  @override
  ConsumerState<MainShellScreen> createState() => _MainShellScreenState();
}

class _MainShellScreenState extends ConsumerState<MainShellScreen> {
  int _tabIndex = 0;

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      ref.read(sessionProvider.notifier).bootstrapSessionData();
    });
  }

  void _openScreeningWizard() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ScreeningWizardScreen(
          onSwitchToMonitoring: () {
            Navigator.of(context).pop();
            setState(() => _tabIndex = 0);
          },
          onCompleted: () {
            setState(() => _tabIndex = 0);
          },
        ),
      ),
    );
  }

  void _openOgttFlow() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const OgttFlowScreen(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(stringsProvider);

    final body = switch (_tabIndex) {
      0 => HomeScreen(onStartScreening: _openScreeningWizard, onOpenOgtt: _openOgttFlow),
      1 => _ScreenLauncherTab(onStartScreening: _openScreeningWizard),
      2 => HistoryScreen(onStartScreening: _openScreeningWizard),
      _ => const ProfileScreen(),
    };

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            const Icon(Icons.local_hospital_sharp, color: DreamaColors.duskIndigo, size: 22),
            const SizedBox(width: DreamaSpacing.sm),
            Text(
              s.appName,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: DreamaColors.ink),
            ),
          ],
        ),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1),
        ),
      ),
      body: SafeArea(child: body),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: DreamaColors.surface,
          border: Border(top: BorderSide(color: DreamaColors.line, width: 1)),
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 60,
            child: Row(
              children: [
                _navItem(0, Icons.home_sharp, s.navHome),
                _navItem(1, Icons.fact_check_sharp, s.navScreen),
                _navItem(2, Icons.show_chart_sharp, s.navHistory),
                _navItem(3, Icons.person_sharp, s.navProfile),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _navItem(int index, IconData icon, String label) {
    final active = _tabIndex == index;
    final color = active ? DreamaColors.duskIndigo : DreamaColors.mutedText;
    return Expanded(
      child: InkWell(
        key: Key('nav_tab_$index'),
        onTap: () => setState(() => _tabIndex = index),
        child: SizedBox(
          height: 60,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 22, color: color),
              const SizedBox(height: 2),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ScreenLauncherTab extends ConsumerWidget {
  const _ScreenLauncherTab({required this.onStartScreening});

  final VoidCallback onStartScreening;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);
    return ListView(
      padding: const EdgeInsets.all(DreamaSpacing.s2xl),
      children: [
        const Text(
          'Diabetes risk screening',
          style: TextStyle(fontSize: 26, fontWeight: FontWeight.w600, color: DreamaColors.ink),
        ),
        const SizedBox(height: DreamaSpacing.md),
        const Text(
          'Takes about 5 minutes. Optional measurements like waist size, blood pressure, fasting blood sugar, or HbA1c improve confidence, and you can skip any you do not have.',
          style: TextStyle(fontSize: 16, color: DreamaColors.mutedText, height: 1.5),
        ),
        const SizedBox(height: DreamaSpacing.s2xl),
        FilledButton(
          key: const Key('launch_screening_button'),
          onPressed: onStartScreening,
          child: Text(s.startScreeningCta),
        ),
        const SizedBox(height: DreamaSpacing.lg),
        Text(
          s.disclaimer,
          style: const TextStyle(fontSize: 13, color: DreamaColors.mutedText),
        ),
      ],
    );
  }
}
