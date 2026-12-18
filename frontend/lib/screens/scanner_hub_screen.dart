import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../data/demo_scenarios.dart';
import '../models/scan_models.dart';
import '../state/app_providers.dart';
import '../widgets/advisory_banner.dart';

class ScannerHubScreen extends ConsumerStatefulWidget {
  const ScannerHubScreen({super.key, this.initialTab = 0});

  final int initialTab;

  @override
  ConsumerState<ScannerHubScreen> createState() => _ScannerHubScreenState();
}

class _ScannerHubScreenState extends ConsumerState<ScannerHubScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  // Message Scanner
  final _msgCtrl = TextEditingController();
  String _msgChannel = 'whatsapp';

  // Screenshot Scanner
  Uint8List? _imageBytes;
  String _imageName = 'screenshot.png';
  final _hintCtrl = TextEditingController();
  bool _redactLocally = true;
  bool _uploadConsent = false;

  // QR Scanner
  final _qrPayloadCtrl = TextEditingController();
  bool _showCameraQr = false;

  // UPI Checker
  final _upiIdCtrl = TextEditingController();
  final _upiPayeeCtrl = TextEditingController();
  final _upiAmountCtrl = TextEditingController();
  final _upiNoteCtrl = TextEditingController();
  String _upiType = 'collect';

  // URL Phishing Scanner
  final _urlCtrl = TextEditingController();
  final _urlContextCtrl = TextEditingController();

  bool _scanning = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 5,
      vsync: this,
      initialIndex: widget.initialTab.clamp(0, 4),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => _consumeSharedIfAny());
  }

  void _consumeSharedIfAny() {
    final shared = ref.read(sharedPayloadProvider);
    if (shared == null) return;
    if (shared.hasImage) {
      setState(() {
        _imageBytes = shared.imageBytes;
        _imageName = 'shared_screenshot.jpg';
        _tabController.index = 1;
      });
    } else if (shared.hasText) {
      setState(() {
        _msgCtrl.text = shared.text!;
        _tabController.index = 0;
      });
    }
    ref.read(sharedPayloadProvider.notifier).state = null;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Imported shared content! Review it and tap Analyze when ready.'),
      ),
    );
  }

  @override
  void dispose() {
    _tabController.dispose();
    _msgCtrl.dispose();
    _hintCtrl.dispose();
    _qrPayloadCtrl.dispose();
    _upiIdCtrl.dispose();
    _upiPayeeCtrl.dispose();
    _upiAmountCtrl.dispose();
    _upiNoteCtrl.dispose();
    _urlCtrl.dispose();
    _urlContextCtrl.dispose();
    super.dispose();
  }

  Future<void> _runScan(Future<ScanResult> Function() action) async {
    HapticFeedback.lightImpact();
    setState(() => _scanning = true);
    try {
      final result = await action();
      ref.read(activeScanResultProvider.notifier).state = result;
      ref.invalidate(dashboardAnalyticsProvider);
      ref.invalidate(historyListProvider);
      if (mounted) context.push('/result');
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Scan failed: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _scanning = false);
    }
  }

  Future<void> _pickImage(ImageSource source) async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(source: source, maxWidth: 1600, imageQuality: 85);
    if (picked == null) return;
    final bytes = await picked.readAsBytes();
    setState(() {
      _imageBytes = bytes;
      _imageName = picked.name;
    });
  }

  Future<void> _decodeQrFromGallery() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(source: ImageSource.gallery);
    if (picked == null) return;
    final ctrl = MobileScannerController();
    try {
      final capture = await ctrl.analyzeImage(picked.path);
      final code = capture?.barcodes.firstOrNull?.rawValue;
      if (code != null && code.isNotEmpty) {
        setState(() => _qrPayloadCtrl.text = code);
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No QR code detected in selected image.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gallery QR decoding unavailable on this platform: $e')),
        );
      }
    } finally {
      await ctrl.dispose();
    }
  }

  void _openDemoPicker() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Competition Demo Scenarios',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          const Text('Load a fictional scenario with one tap.'),
          const SizedBox(height: 12),
          ...competitionDemoScenarios.map(
            (s) => Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                title: Text(s.title, style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text(s.subtitle),
                trailing: const Icon(Icons.play_arrow_rounded),
                onTap: () {
                  Navigator.pop(ctx);
                  _applyDemoScenario(s);
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _applyDemoScenario(DemoScenario s) {
    ref.read(demoModeProvider.notifier).state = true;
    if (s.scanType == 'ml_transaction') {
      context.go('/ml-lab?kind=${s.mlKind}');
      return;
    }
    if (s.scanType == 'upi') {
      _tabController.animateTo(3);
      _upiIdCtrl.text = s.upiId;
      _upiPayeeCtrl.text = s.payeeName;
      _upiAmountCtrl.text = s.amount?.toStringAsFixed(0) ?? '';
      _upiNoteCtrl.text = s.sampleText;
      _upiType = s.requestType;
      setState(() {});
      return;
    }
    if (s.scanType == 'qr') {
      _tabController.animateTo(2);
      _qrPayloadCtrl.text = s.sampleText;
      setState(() {});
      return;
    }
    _tabController.animateTo(0);
    _msgCtrl.text = s.sampleText;
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final api = ref.watch(apiClientProvider);
    final lang = ref.watch(languageProvider);
    final demoMode = ref.watch(demoModeProvider);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: Row(
            children: [
              Expanded(
                child: TabBar(
                  controller: _tabController,
                  isScrollable: true,
                  tabs: const [
                    Tab(icon: Icon(Icons.sms_outlined), text: 'Message'),
                    Tab(icon: Icon(Icons.image_outlined), text: 'Screenshot'),
                    Tab(icon: Icon(Icons.qr_code_scanner_rounded), text: 'QR Code'),
                    Tab(icon: Icon(Icons.currency_rupee_rounded), text: 'UPI Check'),
                    Tab(icon: Icon(Icons.link_rounded), text: 'URL Check'),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Load Demo Scenario',
                icon: const Icon(Icons.playlist_play_rounded),
                onPressed: _openDemoPicker,
              ),
            ],
          ),
        ),
        if (_scanning) const LinearProgressIndicator(),
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: [
              // 1. MESSAGE SCANNER
              ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Text(
                            'Paste SMS, WhatsApp, Email or Payment Request',
                            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                          ),
                          const SizedBox(height: 10),
                          DropdownButtonFormField<String>(
                            initialValue: _msgChannel,
                            decoration: const InputDecoration(labelText: 'Source Channel'),
                            items: const [
                              DropdownMenuItem(value: 'whatsapp', child: Text('WhatsApp')),
                              DropdownMenuItem(value: 'sms', child: Text('SMS / Bank Alert')),
                              DropdownMenuItem(value: 'email', child: Text('Email')),
                              DropdownMenuItem(value: 'payment_app', child: Text('Payment App')),
                            ],
                            onChanged: (v) => setState(() => _msgChannel = v ?? 'sms'),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _msgCtrl,
                            maxLines: 6,
                            decoration: const InputDecoration(
                              hintText:
                                  'Example: "Your account will be blocked in 10 minutes. Pay ₹4,999 immediately to complete KYC."',
                              alignLabelWithHint: true,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              ActionChip(
                                label: const Text('Load Demo KYC Scam'),
                                onPressed: () => setState(() {
                                  _msgCtrl.text = competitionDemoScenarios.first.sampleText;
                                }),
                              ),
                              ActionChip(
                                label: const Text('Clear'),
                                onPressed: () => setState(() => _msgCtrl.clear()),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          FilledButton.icon(
                            onPressed: _scanning || _msgCtrl.text.trim().length < 3
                                ? null
                                : () => _runScan(
                                      () => api.scanMessage(
                                        content: _msgCtrl.text.trim(),
                                        channel: _msgChannel,
                                        language: lang,
                                        demoMode: demoMode,
                                      ),
                                    ),
                            icon: const Icon(Icons.auto_awesome_rounded),
                            label: const Text('Analyze Message'),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  const AdvisoryBanner(),
                ],
              ),

              // 2. MULTIMODAL SCREENSHOT SCANNER
              ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Text(
                            'Multimodal Screenshot Analysis',
                            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'Original screenshots are never permanently stored by default. Metadata is stripped before upload.',
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: () => _pickImage(ImageSource.gallery),
                                  icon: const Icon(Icons.photo_library_outlined),
                                  label: const Text('Gallery'),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: () => _pickImage(ImageSource.camera),
                                  icon: const Icon(Icons.camera_alt_outlined),
                                  label: const Text('Camera'),
                                ),
                              ),
                            ],
                          ),
                          if (_imageBytes != null) ...[
                            const SizedBox(height: 12),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(maxHeight: 240),
                                child: Image.memory(_imageBytes!, fit: BoxFit.contain),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Selected: $_imageName (${(_imageBytes!.length / 1024).toStringAsFixed(1)} KB)',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                          const SizedBox(height: 12),
                          TextField(
                            controller: _hintCtrl,
                            maxLines: 3,
                            decoration: const InputDecoration(
                              labelText: 'Optional extracted text / context (sensitive digits masked)',
                            ),
                          ),
                          CheckboxListTile(
                            value: _redactLocally,
                            onChanged: (v) => setState(() => _redactLocally = v ?? true),
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Strip EXIF metadata & mask sensitive text before upload'),
                          ),
                          CheckboxListTile(
                            value: _uploadConsent,
                            onChanged: (v) => setState(() => _uploadConsent = v ?? false),
                            contentPadding: EdgeInsets.zero,
                            title: const Text('I consent to send this redacted image for cloud AI inspection'),
                          ),
                          const SizedBox(height: 10),
                          FilledButton.icon(
                            onPressed: _scanning || _imageBytes == null || !_uploadConsent
                                ? null
                                : () => _runScan(
                                      () => api.scanScreenshot(
                                        bytes: _imageBytes!,
                                        filename: _imageName,
                                        consentConfirmed: _uploadConsent,
                                        extractedHint: _hintCtrl.text.trim(),
                                        language: lang,
                                        demoMode: demoMode,
                                      ),
                                    ),
                            icon: const Icon(Icons.visibility_rounded),
                            label: const Text('Analyze Screenshot'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),

              // 3. QR CODE SCANNER
              ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Text(
                            'Intelligent QR Code Inspector',
                            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'Safely inspects decoded UPI or URL QR payloads without launching payment apps or visiting links.',
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: () => setState(() => _showCameraQr = !_showCameraQr),
                                  icon: Icon(_showCameraQr ? Icons.close : Icons.qr_code_scanner),
                                  label: Text(_showCameraQr ? 'Close Camera' : 'Camera Scan'),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: _decodeQrFromGallery,
                                  icon: const Icon(Icons.photo_outlined),
                                  label: const Text('Gallery QR'),
                                ),
                              ),
                            ],
                          ),
                          if (_showCameraQr) ...[
                            const SizedBox(height: 12),
                            SizedBox(
                              height: 240,
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: MobileScanner(
                                  onDetect: (capture) {
                                    final raw = capture.barcodes.firstOrNull?.rawValue;
                                    if (raw != null && raw.isNotEmpty) {
                                      setState(() {
                                        _qrPayloadCtrl.text = raw;
                                        _showCameraQr = false;
                                      });
                                    }
                                  },
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(height: 12),
                          TextField(
                            controller: _qrPayloadCtrl,
                            maxLines: 3,
                            decoration: const InputDecoration(
                              labelText: 'Decoded QR Payload',
                              hintText: 'upi://pay?pa=example@okaxis&pn=Merchant&am=4999',
                            ),
                          ),
                          const SizedBox(height: 8),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: ActionChip(
                              label: const Text('Load Demo UPI QR'),
                              onPressed: () => setState(() {
                                _qrPayloadCtrl.text =
                                    'upi://pay?pa=kyc.verify99@okaxis&pn=AccountVerify&am=4999&tn=KYC+Fee';
                              }),
                            ),
                          ),
                          const SizedBox(height: 14),
                          FilledButton.icon(
                            onPressed: _scanning || _qrPayloadCtrl.text.trim().isEmpty
                                ? null
                                : () => _runScan(
                                      () => api.scanQr(
                                        payload: _qrPayloadCtrl.text.trim(),
                                        language: lang,
                                        demoMode: demoMode,
                                      ),
                                    ),
                            icon: const Icon(Icons.verified_user_outlined),
                            label: const Text('Inspect QR Payload Safely'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),

              // 4. UPI PAYMENT REQUEST CHECKER
              ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Text(
                            'UPI Payment Request Checker',
                            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                          ),
                          const SizedBox(height: 12),
                          DropdownButtonFormField<String>(
                            initialValue: _upiType,
                            decoration: const InputDecoration(labelText: 'Request Type'),
                            items: const [
                              DropdownMenuItem(value: 'collect', child: Text('Collect Request (Approve to Pay)')),
                              DropdownMenuItem(value: 'pay', child: Text('Pay Request')),
                              DropdownMenuItem(value: 'unknown', child: Text('Unsure / Other')),
                            ],
                            onChanged: (v) => setState(() => _upiType = v ?? 'unknown'),
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            controller: _upiIdCtrl,
                            decoration: const InputDecoration(labelText: 'Sender / Payee UPI ID (masked before storage)'),
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            controller: _upiPayeeCtrl,
                            decoration: const InputDecoration(labelText: 'Display / Payee Name'),
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            controller: _upiAmountCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(labelText: 'Requested Amount (INR ₹)'),
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            controller: _upiNoteCtrl,
                            maxLines: 3,
                            decoration: const InputDecoration(labelText: 'Message / Reason / Note'),
                          ),
                          const SizedBox(height: 14),
                          FilledButton.icon(
                            onPressed: _scanning
                                ? null
                                : () => _runScan(
                                      () => api.scanUpi(
                                        upiId: _upiIdCtrl.text.trim(),
                                        payeeName: _upiPayeeCtrl.text.trim(),
                                        amount: double.tryParse(_upiAmountCtrl.text.trim()),
                                        note: _upiNoteCtrl.text.trim(),
                                        requestType: _upiType,
                                        rawText: _upiNoteCtrl.text.trim(),
                                        language: lang,
                                        demoMode: demoMode,
                                      ),
                                    ),
                            icon: const Icon(Icons.shield_rounded),
                            label: const Text('Analyze UPI Request'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),

              // 5. URL & PHISHING SCANNER
              ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Text(
                            'URL & Phishing Scanner',
                            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'Inspects domain structure, lookalikes, shorteners, and subdomains without ever visiting the submitted link.',
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _urlCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Suspicious URL',
                              hintText: 'http://sbi-kyc.verify-login.example.com/kyc',
                            ),
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            controller: _urlContextCtrl,
                            maxLines: 2,
                            decoration: const InputDecoration(labelText: 'Where did you receive this link? (optional)'),
                          ),
                          const SizedBox(height: 8),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: ActionChip(
                              label: const Text('Load Demo Phishing Link'),
                              onPressed: () => setState(() {
                                _urlCtrl.text = 'http://sbi-kyc.verify-login.example.com/kyc';
                                _urlContextCtrl.text = 'Received in SMS claiming KYC expiry.';
                              }),
                            ),
                          ),
                          const SizedBox(height: 14),
                          FilledButton.icon(
                            onPressed: _scanning || _urlCtrl.text.trim().length < 3
                                ? null
                                : () => _runScan(
                                      () => api.scanUrl(
                                        url: _urlCtrl.text.trim(),
                                        context: _urlContextCtrl.text.trim(),
                                        language: lang,
                                        demoMode: demoMode,
                                      ),
                                    ),
                            icon: const Icon(Icons.search_rounded),
                            label: const Text('Inspect URL Safely'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}
