import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/config/app_config.dart';
import '../core/theme/app_theme.dart';
import '../state/app_providers.dart';

class ShellScaffold extends ConsumerWidget {
  const ShellScaffold({super.key, required this.child});

  final Widget child;

  static const _tabs = [
    (path: '/home', label: 'Home', icon: Icons.home_outlined, activeIcon: Icons.home_rounded),
    (path: '/scan', label: 'Scan', icon: Icons.document_scanner_outlined, activeIcon: Icons.document_scanner_rounded),
    (path: '/ml-lab', label: 'ML Lab', icon: Icons.science_outlined, activeIcon: Icons.science_rounded),
    (path: '/history', label: 'History', icon: Icons.history_outlined, activeIcon: Icons.history_rounded),
    (path: '/assistant', label: 'Assistant', icon: Icons.auto_awesome_outlined, activeIcon: Icons.auto_awesome_rounded),
  ];

  int _currentIndex(String location) {
    for (int i = 0; i < _tabs.length; i++) {
      if (location.startsWith(_tabs[i].path)) return i;
    }
    return 0;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final location = GoRouterState.of(context).uri.toString();
    final currentIndex = _currentIndex(location);
    final demoMode = ref.watch(demoModeProvider);
    final lang = ref.watch(languageProvider);
    final width = MediaQuery.of(context).size.width;
    final useRail = width >= 900;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: FraudShieldTheme.primaryIndigo,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.shield_rounded, color: Colors.white, size: 18),
            ),
            const SizedBox(width: 10),
            const Text(
              AppConfig.appName,
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
            ),
            if (demoMode) ...[
              const SizedBox(width: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: FraudShieldTheme.suspiciousAmber.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: FraudShieldTheme.suspiciousAmber),
                ),
                child: const Text(
                  'DEMO MODE',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: FraudShieldTheme.suspiciousAmber,
                  ),
                ),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              ref.read(languageProvider.notifier).state = lang == 'en' ? 'hi' : 'en';
            },
            child: Text(
              lang == 'en' ? 'EN / हिं' : 'हिं / EN',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          IconButton(
            tooltip: 'Analytics',
            icon: const Icon(Icons.bar_chart_rounded),
            onPressed: () => context.push('/analytics'),
          ),
          IconButton(
            tooltip: 'Scam Simulator',
            icon: const Icon(Icons.quiz_outlined),
            onPressed: () => context.push('/simulator'),
          ),
          IconButton(
            tooltip: 'Settings & Profile',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => context.push('/settings'),
          ),
        ],
      ),
      body: Row(
        children: [
          if (useRail)
            NavigationRail(
              selectedIndex: currentIndex,
              onDestinationSelected: (i) => context.go(_tabs[i].path),
              labelType: NavigationRailLabelType.all,
              destinations: _tabs
                  .map(
                    (t) => NavigationRailDestination(
                      icon: Icon(t.icon),
                      selectedIcon: Icon(t.activeIcon),
                      label: Text(t.label),
                    ),
                  )
                  .toList(),
            ),
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1040),
                child: child,
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: useRail
          ? null
          : NavigationBar(
              selectedIndex: currentIndex,
              onDestinationSelected: (i) => context.go(_tabs[i].path),
              destinations: _tabs
                  .map(
                    (t) => NavigationDestination(
                      icon: Icon(t.icon),
                      selectedIcon: Icon(t.activeIcon),
                      label: t.label,
                    ),
                  )
                  .toList(),
            ),
    );
  }
}
