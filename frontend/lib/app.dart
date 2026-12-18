import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'core/theme/app_theme.dart';
import 'screens/analytics_screen.dart';
import 'screens/assistant_screen.dart';
import 'screens/auth_screen.dart';
import 'screens/history_screen.dart';
import 'screens/home_dashboard_screen.dart';
import 'screens/ml_lab_screen.dart';
import 'screens/onboarding_screen.dart';
import 'screens/scan_result_screen.dart';
import 'screens/scanner_hub_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/shell_scaffold.dart';
import 'screens/simulator_screen.dart';
import 'screens/splash_screen.dart';
import 'state/app_providers.dart';

final _rootNavigatorKey = GlobalKey<NavigatorState>();
final _shellNavigatorKey = GlobalKey<NavigatorState>();

final routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: '/splash',
    routes: [
      GoRoute(
        path: '/splash',
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: '/onboarding',
        builder: (context, state) => const OnboardingScreen(),
      ),
      GoRoute(
        path: '/auth',
        builder: (context, state) => const AuthScreen(),
      ),
      ShellRoute(
        navigatorKey: _shellNavigatorKey,
        builder: (context, state, child) => ShellScaffold(child: child),
        routes: [
          GoRoute(
            path: '/home',
            builder: (context, state) => const HomeDashboardScreen(),
          ),
          GoRoute(
            path: '/scan',
            builder: (context, state) {
              final tab = int.tryParse(state.uri.queryParameters['tab'] ?? '0') ?? 0;
              return ScannerHubScreen(initialTab: tab);
            },
          ),
          GoRoute(
            path: '/ml-lab',
            builder: (context, state) {
              final kind = state.uri.queryParameters['kind'] ?? 'random';
              return MLLabScreen(initialKind: kind);
            },
          ),
          GoRoute(
            path: '/history',
            builder: (context, state) => const HistoryScreen(),
          ),
          GoRoute(
            path: '/assistant',
            builder: (context, state) => const AssistantScreen(),
          ),
        ],
      ),
      GoRoute(
        path: '/result',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const ScanResultScreen(),
      ),
      GoRoute(
        path: '/analytics',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const AnalyticsScreen(),
      ),
      GoRoute(
        path: '/simulator',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const SimulatorScreen(),
      ),
      GoRoute(
        path: '/settings',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const SettingsScreen(),
      ),
    ],
  );
});

class FraudShieldApp extends ConsumerStatefulWidget {
  const FraudShieldApp({super.key});

  @override
  ConsumerState<FraudShieldApp> createState() => _FraudShieldAppState();
}

class _FraudShieldAppState extends ConsumerState<FraudShieldApp> {
  @override
  void initState() {
    super.initState();
    final shareSvc = ref.read(shareIntentServiceProvider);
    shareSvc.stream.listen((payload) {
      ref.read(sharedPayloadProvider.notifier).state = payload;
      ref.read(routerProvider).go('/scan');
    });
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(routerProvider);
    final themeMode = ref.watch(themeModeProvider);

    return MaterialApp.router(
      title: 'FraudShield AI',
      debugShowCheckedModeBanner: false,
      theme: FraudShieldTheme.lightTheme(),
      darkTheme: FraudShieldTheme.darkTheme(),
      themeMode: themeMode,
      routerConfig: router,
    );
  }
}
