import 'package:material_ui/material_ui.dart';

import '../core/theme/app_theme.dart';

class _QuizItem {
  const _QuizItem({
    required this.category,
    required this.message,
    required this.isScam,
    required this.explanation,
  });

  final String category;
  final String message;
  final bool isScam;
  final String explanation;
}

const _quizItems = [
  _QuizItem(
    category: 'Fake Bank KYC',
    message:
        'Dear User, your bank KYC expires in 2 hours. Tap http://kyc-update-fast.example.com and pay ₹10 to keep your account active.',
    isScam: true,
    explanation:
        'Banks never ask for KYC fees or threaten 2-hour blockage over SMS links. Always update KYC inside your official bank branch or app.',
  ),
  _QuizItem(
    category: 'UPI Collect Scam',
    message:
        'To receive your ₹2,500 marketplace refund, open your UPI app, accept the collect request, and enter your UPI PIN.',
    isScam: true,
    explanation:
        'Entering your UPI PIN on a collect request SENDS money out of your account—you never enter a PIN to receive money.',
  ),
  _QuizItem(
    category: 'Lottery Scam',
    message:
        'Congratulations! Your mobile number won ₹15,00,000. Pay ₹1,999 GST processing fee first to unlock payout.',
    isScam: true,
    explanation:
        'Unexpected lottery prizes asking for upfront processing or tax fees are advance-fee scams.',
  ),
  _QuizItem(
    category: 'Fake Customer Support',
    message:
        'Our helpline agent will refund your failed order. Install AnyDesk QuickSupport and read out the 9-digit session code.',
    isScam: true,
    explanation:
        'Legitimate customer support never asks you to install screen-sharing apps like AnyDesk or TeamViewer.',
  ),
  _QuizItem(
    category: 'Fake Job Offer',
    message:
        'Earn ₹5,000/day liking YouTube videos! Deposit ₹3,000 security fee to activate VIP payout tasks.',
    isScam: true,
    explanation:
        'Prepaid task scams start with small payouts and pressure victims into larger deposits.',
  ),
  _QuizItem(
    category: 'Legitimate Bank Alert',
    message:
        'INR 450.00 debited from A/c XX4821 on 18-Dec. If not done by you, call the official helpline on your card or block in your bank app.',
    isScam: false,
    explanation:
        'Informational transaction alerts contain no external payment link, no OTP request, and direct you to official channels.',
  ),
];

class SimulatorScreen extends StatefulWidget {
  const SimulatorScreen({super.key});

  @override
  State<SimulatorScreen> createState() => _SimulatorScreenState();
}

class _SimulatorScreenState extends State<SimulatorScreen> {
  int _index = 0;
  int _score = 0;
  bool? _selectedIsScam;

  void _answer(bool guessIsScam) {
    if (_selectedIsScam != null) return;
    final current = _quizItems[_index];
    setState(() {
      _selectedIsScam = guessIsScam;
      if (guessIsScam == current.isScam) {
        _score++;
      }
    });
  }

  void _next() {
    setState(() {
      if (_index < _quizItems.length - 1) {
        _index++;
        _selectedIsScam = null;
      } else {
        _index = 0;
        _score = 0;
        _selectedIsScam = null;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final item = _quizItems[_index];
    final answered = _selectedIsScam != null;
    final correct = answered && _selectedIsScam == item.isScam;

    return Scaffold(
      appBar: AppBar(title: const Text('Interactive Scam Simulator')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              LinearProgressIndicator(value: (_index + 1) / _quizItems.length),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Scenario ${_index + 1} of ${_quizItems.length}',
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                  Chip(label: Text('Score: $_score / ${_quizItems.length}')),
                ],
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Chip(label: Text(item.category)),
                      const SizedBox(height: 10),
                      Text(
                        item.message,
                        style: const TextStyle(fontSize: 16, height: 1.5, fontWeight: FontWeight.w500),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(backgroundColor: FraudShieldTheme.highRiskRed),
                      onPressed: answered ? null : () => _answer(true),
                      icon: const Icon(Icons.gpp_bad_outlined),
                      label: const Text('Scam'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(backgroundColor: FraudShieldTheme.lowRiskGreen),
                      onPressed: answered ? null : () => _answer(false),
                      icon: const Icon(Icons.verified_user_outlined),
                      label: const Text('Legitimate'),
                    ),
                  ),
                ],
              ),
              if (answered) ...[
                const SizedBox(height: 16),
                Card(
                  color: correct ? FraudShieldTheme.lowRiskBg : FraudShieldTheme.highRiskBg,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          correct ? 'Correct Assessment!' : 'Watch Out — Review This Clue',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: correct ? FraudShieldTheme.lowRiskGreen : FraudShieldTheme.highRiskRed,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          item.explanation,
                          style: const TextStyle(color: FraudShieldTheme.deepNavy),
                        ),
                        const SizedBox(height: 12),
                        FilledButton(
                          onPressed: _next,
                          child: Text(_index < _quizItems.length - 1 ? 'Next Scenario' : 'Restart Quiz'),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
