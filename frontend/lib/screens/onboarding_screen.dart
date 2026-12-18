import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/config/app_config.dart';
import '../core/theme/app_theme.dart';
import '../state/app_providers.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _page = 0;

  static const _slides = [
    (
      icon: Icons.document_scanner_rounded,
      title: 'Spot Scam Patterns Instantly',
      body:
          'Inspect suspicious SMS, WhatsApp messages, payment screenshots, QR payloads, UPI requests, and phishing links before you act.',
    ),
    (
      icon: Icons.auto_awesome_rounded,
      title: 'Explainable AI + Evidence Breakdown',
      body:
          'Powered by Google Gemini, FraudShield highlights exact warning phrases and explains why in English or Hindi—never a black box.',
    ),
    (
      icon: Icons.science_rounded,
      title: 'Real ML Lab & Privacy First',
      body:
          'Test the preserved ULB Credit Card Fraud Detection model, tune thresholds honestly, and keep sensitive OTPs/PINs masked locally.',
    ),
  ];

  Future<void> _finish() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('onboarding_done', true);
    ref.read(onboardingCompleteProvider.notifier).state = true;
    if (mounted) context.go('/auth');
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.shield_rounded, color: FraudShieldTheme.primaryIndigo),
                          const SizedBox(width: 8),
                          const Text(
                            AppConfig.appName,
                            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
                          ),
                        ],
                      ),
                      TextButton(onPressed: _finish, child: const Text('Skip')),
                    ],
                  ),
                  Expanded(
                    child: PageView.builder(
                      controller: _pageController,
                      onPageChanged: (i) => setState(() => _page = i),
                      itemCount: _slides.length,
                      itemBuilder: (context, index) {
                        final s = _slides[index];
                        return Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              width: 112,
                              height: 112,
                              decoration: BoxDecoration(
                                color: FraudShieldTheme.primaryIndigo.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(28),
                              ),
                              child: Icon(s.icon, size: 56, color: FraudShieldTheme.primaryIndigo),
                            ),
                            const SizedBox(height: 28),
                            Text(
                              s.title,
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                                    fontWeight: FontWeight.w800,
                                  ),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              s.body,
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                                    color: FraudShieldTheme.mutedSlate,
                                    height: 1.5,
                                  ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(
                      _slides.length,
                      (i) => AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        margin: const EdgeInsets.symmetric(horizontal: 4),
                        width: _page == i ? 24 : 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: _page == i
                              ? FraudShieldTheme.primaryIndigo
                              : FraudShieldTheme.cardBorder,
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: () {
                        if (_page < _slides.length - 1) {
                          _pageController.nextPage(
                            duration: const Duration(milliseconds: 280),
                            curve: Curves.easeOut,
                          );
                        } else {
                          _finish();
                        }
                      },
                      child: Text(_page < _slides.length - 1 ? 'Continue' : 'Get Started'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
