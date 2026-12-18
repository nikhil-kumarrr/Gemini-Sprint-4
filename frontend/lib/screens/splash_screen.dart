import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/config/app_config.dart';
import '../core/theme/app_theme.dart';
import '../state/app_providers.dart';

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    )..forward();
    _scale = CurvedAnimation(parent: _controller, curve: Curves.easeOutBack);
    _boot();
  }

  Future<void> _boot() async {
    await ref.read(authProvider.notifier).restoreSession();
    final prefs = await SharedPreferences.getInstance();
    final onboarded = prefs.getBool('onboarding_done') ?? false;
    final lang = prefs.getString('preferred_language') ?? 'en';
    final themeStr = prefs.getString('theme_mode') ?? 'light';

    ref.read(onboardingCompleteProvider.notifier).state = onboarded;
    ref.read(languageProvider.notifier).state = lang;
    ref.read(themeModeProvider.notifier).state =
        themeStr == 'dark' ? ThemeMode.dark : ThemeMode.light;

    // Check if Android launched via Share Intent
    final shared = await ref.read(shareIntentServiceProvider).consumeInitialSharedPayload();
    if (shared != null) {
      ref.read(sharedPayloadProvider.notifier).state = shared;
    }

    await Future<void>.delayed(const Duration(milliseconds: 750));
    if (!mounted) return;

    final auth = ref.read(authProvider);
    if (shared != null) {
      if (!auth.isSignedIn) {
        await ref.read(authProvider.notifier).signInAsGuest();
      }
      if (!mounted) return;
      context.go('/scan');
      return;
    }
    if (auth.isSignedIn) {
      context.go('/home');
    } else if (onboarded) {
      context.go('/auth');
    } else {
      context.go('/onboarding');
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF0F172A), Color(0xFF1E293B), Color(0xFF312E81)],
          ),
        ),
        child: Center(
          child: ScaleTransition(
            scale: _scale,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 88,
                  height: 88,
                  decoration: BoxDecoration(
                    color: FraudShieldTheme.primaryIndigo,
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: [
                      BoxShadow(
                        color: FraudShieldTheme.primaryIndigo.withValues(alpha: 0.45),
                        blurRadius: 28,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: const Icon(Icons.shield_rounded, size: 48, color: Colors.white),
                ),
                const SizedBox(height: 20),
                const Text(
                  AppConfig.appName,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.4,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  AppConfig.tagline,
                  style: TextStyle(color: Color(0xFFC7D2FE), fontSize: 14),
                ),
                const SizedBox(height: 28),
                const SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
