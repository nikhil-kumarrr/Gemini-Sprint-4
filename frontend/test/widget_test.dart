import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fraudshield_ai/app.dart';
import 'package:fraudshield_ai/models/scan_models.dart';
import 'package:fraudshield_ai/screens/onboarding_screen.dart';
import 'package:fraudshield_ai/screens/simulator_screen.dart';
import 'package:fraudshield_ai/widgets/risk_badge.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('App boots cleanly with FraudShieldApp', (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: FraudShieldApp()));
    expect(find.text('FraudShield AI'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('Onboarding screen renders slides and Skip button', (WidgetTester tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(home: OnboardingScreen()),
      ),
    );
    expect(find.text('Spot Scam Patterns Instantly'), findsOneWidget);
    expect(find.text('Skip'), findsOneWidget);
  });

  testWidgets('RiskBadge renders all risk levels accurately', (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              RiskBadge(riskLevel: 'HIGH'),
              RiskBadge(riskLevel: 'SUSPICIOUS'),
              RiskBadge(riskLevel: 'LOW'),
              RiskBadge(riskLevel: 'INCONCLUSIVE'),
            ],
          ),
        ),
      ),
    );
    expect(find.text('HIGH RISK'), findsOneWidget);
    expect(find.text('SUSPICIOUS'), findsOneWidget);
    expect(find.text('LOW RISK'), findsOneWidget);
    expect(find.text('INCONCLUSIVE'), findsOneWidget);
  });

  testWidgets('Scam Simulator evaluates answers and tracks score', (WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(home: SimulatorScreen()));
    expect(find.text('Scenario 1 of 6'), findsOneWidget);
    await tester.tap(find.text('Scam'));
    await tester.pump();
    expect(find.text('Correct Assessment!'), findsOneWidget);
    expect(find.text('Score: 1 / 6'), findsOneWidget);
  });

  test('ScanResult parses structured JSON payload', () {
    final parsed = ScanResult.fromJson({
      'scan_id': 'scan_123',
      'scan_type': 'message',
      'risk_level': 'HIGH',
      'category': 'Fake KYC Scam',
      'summary': 'Urgency and unexpected fee',
      'analysis_source': 'Live Gemini Analysis',
      'warning_signs': [
        {
          'evidence': 'blocked in 10 minutes',
          'reason': 'Artificial urgency',
          'explanation': 'Classic phishing pressure.',
          'severity': 'high',
        }
      ],
      'recommended_actions': ['Do not pay'],
      'uncertainties': ['Cannot check live bank records'],
      'language': 'en',
    });
    expect(parsed.riskLevel, 'HIGH');
    expect(parsed.warningSigns.length, 1);
    expect(parsed.warningSigns.first.evidence, 'blocked in 10 minutes');
  });
}
