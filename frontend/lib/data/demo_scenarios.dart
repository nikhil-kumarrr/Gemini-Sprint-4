class DemoScenario {
  const DemoScenario({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.scanType,
    required this.sampleText,
    this.upiId = '',
    this.payeeName = '',
    this.amount,
    this.requestType = 'unknown',
    this.url = '',
    this.mlKind = 'fraud',
  });

  final String id;
  final String title;
  final String subtitle;
  final String scanType;
  final String sampleText;
  final String upiId;
  final String payeeName;
  final double? amount;
  final String requestType;
  final String url;
  final String mlKind;
}

const List<DemoScenario> competitionDemoScenarios = [
  DemoScenario(
    id: 'demo-kyc',
    title: '1. Fake Bank KYC Message',
    subtitle: 'Artificial urgency + ₹4,999 verification demand',
    scanType: 'message',
    sampleText:
        'URGENT ALERT: Your SBI YONO account will be blocked in 10 minutes. Pay ₹4,999 immediately to complete KYC verification at http://sbi-kyc.verify-login.example.com/kyc',
  ),
  DemoScenario(
    id: 'demo-whatsapp-shot',
    title: '2. Suspicious WhatsApp Screenshot',
    subtitle: 'Simulated WhatsApp impersonation text',
    scanType: 'message',
    sampleText:
        'Dear Customer, your bank account is suspended today due to PAN expiry. Download AnyDesk support and share OTP 481209 with customer care immediately.',
  ),
  DemoScenario(
    id: 'demo-lottery',
    title: '3. Fake Lottery Notification',
    subtitle: 'Advance-fee prize claim lure',
    scanType: 'message',
    sampleText:
        'CONGRATULATIONS! You won ₹25,00,000 in Lucky Draw Jackpot! Deposit ₹2,500 processing fee today to claim reward.',
  ),
  DemoScenario(
    id: 'demo-upi-collect',
    title: '4. Suspicious UPI Payment Request',
    subtitle: 'Refund pretext using a UPI collect request',
    scanType: 'upi',
    sampleText: 'Approve collect request of ₹1,999 to receive instant cashback refund.',
    upiId: 'refund.helpdesk@ybl',
    payeeName: 'Instant Cashback Desk',
    amount: 1999,
    requestType: 'collect',
  ),
  DemoScenario(
    id: 'demo-qr-pay',
    title: '5. QR Payment Request',
    subtitle: 'Decoded UPI QR asking to pay ₹4,999 for KYC',
    scanType: 'qr',
    sampleText: 'upi://pay?pa=kyc.verify99@okaxis&pn=AccountVerify&am=4999&tn=KYC+Fee',
  ),
  DemoScenario(
    id: 'demo-legit-delivery',
    title: '6. Legitimate Delivery Message',
    subtitle: 'Normal courier status update with no financial ask',
    scanType: 'message',
    sampleText:
        'Your order #OD48291 has been dispatched via BlueDart and is expected to arrive tomorrow between 2 PM and 5 PM. Track inside the official app.',
  ),
  DemoScenario(
    id: 'demo-ml-fraud',
    title: '7. Fraudulent ML Dataset Transaction',
    subtitle: 'Loads real Class=1 row from ULB dataset',
    scanType: 'ml_transaction',
    sampleText: 'Real ULB credit card fraud row (V1-V28 PCA features).',
    mlKind: 'fraud',
  ),
  DemoScenario(
    id: 'demo-ml-legit',
    title: '8. Legitimate ML Dataset Transaction',
    subtitle: 'Loads real Class=0 row from ULB dataset',
    scanType: 'ml_transaction',
    sampleText: 'Real ULB legitimate credit card row (V1-V28 PCA features).',
    mlKind: 'legit',
  ),
];
