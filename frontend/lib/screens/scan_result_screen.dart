import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';

import '../core/theme/app_theme.dart';
import '../models/scan_models.dart';
import '../state/app_providers.dart';
import '../widgets/advisory_banner.dart';
import '../widgets/risk_badge.dart';
import '../widgets/scam_evidence_card.dart';

class ScanResultScreen extends ConsumerStatefulWidget {
  const ScanResultScreen({super.key});

  @override
  ConsumerState<ScanResultScreen> createState() => _ScanResultScreenState();
}

class _ScanResultScreenState extends ConsumerState<ScanResultScreen> {
  bool _showHindi = false;
  bool _simpleWords = false;
  bool _comparing = false;
  CompareScansResult? _compareResult;

  void _showEvidenceDetail(WarningSign sign) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Evidence Breakdown',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: FraudShieldTheme.highRiskBg,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                '"${sign.evidence}"',
                style: const TextStyle(
                  color: FraudShieldTheme.highRiskRed,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Why it was flagged: ${sign.reason}',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            if (sign.explanation.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(sign.explanation),
            ],
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  void _showVerificationChecklist(ScanResult res) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            'Safer Way to Verify',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          const Text('Follow these independent verification steps before taking any action:'),
          const SizedBox(height: 12),
          ...(res.verificationChecklist.isNotEmpty
                  ? res.verificationChecklist
                  : [
                      'Open your official bank or UPI app directly from your home screen.',
                      'Never tap links or install remote-support apps requested by callers.',
                      'Never enter an OTP or UPI PIN to receive money or a refund.',
                    ])
              .map(
            (step) => ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.check_circle_outline_rounded, color: FraudShieldTheme.lowRiskGreen),
              title: Text(step),
            ),
          ),
        ],
      ),
    );
  }

  void _openWhatChangedDialog(ScanResult res) {
    final ctrl = TextEditingController(text: res.redactedInputPreview);
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('What Changed? — Edit & Compare'),
        content: SizedBox(
          width: 460,
          child: TextField(
            controller: ctrl,
            maxLines: 5,
            decoration: const InputDecoration(
              labelText: 'Modify message text to test how warning signs change',
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            onPressed: () async {
              Navigator.pop(ctx);
              setState(() => _comparing = true);
              try {
                final cmp = await ref.read(apiClientProvider).compareScans(
                      originalContent: res.redactedInputPreview,
                      modifiedContent: ctrl.text.trim(),
                      language: ref.read(languageProvider),
                    );
                if (mounted) setState(() => _compareResult = cmp);
              } finally {
                if (mounted) setState(() => _comparing = false);
              }
            },
            child: const Text('Compare Assessments'),
          ),
        ],
      ),
    );
  }

  Future<void> _downloadOrPrintPdf(ScanResult res) async {
    try {
      Uint8List bytes;
      if (res.scanId != null && res.scanId!.isNotEmpty) {
        bytes = await ref.read(apiClientProvider).downloadReportPdf(res.scanId!);
      } else {
        bytes = await _buildLocalPdf(res);
      }
      await Printing.layoutPdf(onLayout: (_) async => bytes);
    } catch (_) {
      final fallbackBytes = await _buildLocalPdf(res);
      await Printing.layoutPdf(onLayout: (_) async => fallbackBytes);
    }
  }

  Future<Uint8List> _buildLocalPdf(ScanResult res) async {
    final doc = pw.Document();
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        build: (_) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text('FraudShield AI — Security Assessment Report',
                style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold)),
            pw.SizedBox(height: 6),
            pw.Text('Risk Level: ${res.riskLevel} | Category: ${res.category}'),
            pw.Text('Analysis Source: ${res.analysisSource}'),
            pw.SizedBox(height: 12),
            pw.Text('Masked Evidence: ${res.redactedInputPreview}'),
            pw.SizedBox(height: 10),
            pw.Text('Explanation: ${res.explanation}'),
            pw.SizedBox(height: 10),
            pw.Text('Disclaimer: ${res.advisoryDisclaimer}', style: const pw.TextStyle(fontSize: 9)),
          ],
        ),
      ),
    );
    return doc.save();
  }

  @override
  Widget build(BuildContext context) {
    final res = ref.watch(activeScanResultProvider);
    if (res == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Scan Result')),
        body: Center(
          child: FilledButton(
            onPressed: () => context.go('/scan'),
            child: const Text('Go to Scanner'),
          ),
        ),
      );
    }

    final displayExplanation = _showHindi
        ? (res.hindiExplanation ?? res.explanation)
        : (_simpleWords ? res.summary : res.explanation);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Explainable AI Result'),
        actions: [
          IconButton(
            tooltip: 'Download / Print PDF Report',
            icon: const Icon(Icons.picture_as_pdf_outlined),
            onPressed: () => _downloadOrPrintPdf(res),
          ),
          IconButton(
            tooltip: 'Share Redacted Report',
            icon: const Icon(Icons.share_outlined),
            onPressed: () {
              Share.share(
                'FraudShield AI (${res.riskLevel} - ${res.category})\n'
                'Source: ${res.analysisSource}\n'
                'Summary: ${res.summary}\n'
                'Evidence Preview: ${res.redactedInputPreview}\n'
                'Advisory only.',
              );
            },
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 880),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Risk Header Card
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          RiskBadge(riskLevel: res.riskLevel, large: true),
                          AnalysisSourcePill(source: res.analysisSource),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        res.category,
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 6),
                      Text(res.summary, style: Theme.of(context).textTheme.bodyMedium),
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          FilterChip(
                            selected: _showHindi,
                            label: const Text('Explain in Hindi'),
                            onSelected: (v) => setState(() => _showHindi = v),
                          ),
                          FilterChip(
                            selected: _simpleWords,
                            label: const Text('Simple Words'),
                            onSelected: (v) => setState(() => _simpleWords = v),
                          ),
                          ActionChip(
                            avatar: const Icon(Icons.verified_user_outlined, size: 16),
                            label: const Text('Show me a safer way to verify'),
                            onPressed: () => _showVerificationChecklist(res),
                          ),
                          if (res.scanType == 'message')
                            ActionChip(
                              avatar: const Icon(Icons.compare_arrows_rounded, size: 16),
                              label: const Text('What changed?'),
                              onPressed: () => _openWhatChangedDialog(res),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // Highlighted Submitted Content
              if (res.redactedInputPreview.isNotEmpty) ...[
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Submitted Evidence (Tap highlighted phrases)',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 8),
                        HighlightedEvidenceText(
                          content: res.redactedInputPreview,
                          warningSigns: res.warningSigns,
                          onTapEvidence: _showEvidenceDetail,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
              ],

              // Scam Evidence Breakdown
              Text(
                'Scam Evidence Breakdown (${res.warningSigns.length})',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              if (res.warningSigns.isEmpty)
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(14),
                    child: Text('No specific warning phrases were flagged. Continue exercising caution.'),
                  ),
                )
              else
                ...List.generate(
                  res.warningSigns.length,
                  (i) => ScamEvidenceCard(
                    index: i + 1,
                    sign: res.warningSigns[i],
                    onTap: () => _showEvidenceDetail(res.warningSigns[i]),
                  ),
                ),
              const SizedBox(height: 10),

              // AI Explanation
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: FraudShieldTheme.aiLavenderSurface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: FraudShieldTheme.primaryIndigo.withValues(alpha: 0.25)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.auto_awesome_rounded, color: FraudShieldTheme.primaryIndigo, size: 18),
                        const SizedBox(width: 8),
                        Text(
                          _showHindi ? 'Hindi Explanation' : 'AI Explanation',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            color: FraudShieldTheme.deepNavy,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      displayExplanation,
                      style: const TextStyle(color: FraudShieldTheme.deepNavy, height: 1.45),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // What Changed Comparison Result
              if (_comparing) const LinearProgressIndicator(),
              if (_compareResult != null) ...[
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'What Changed? (${_compareResult!.riskShift})',
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 8),
                        Text('Removed warning signs: ${_compareResult!.removedWarningSigns.length}'),
                        Text('Added warning signs: ${_compareResult!.addedWarningSigns.length}'),
                        Text('Persisting warning signs: ${_compareResult!.persistingWarningSigns.length}'),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
              ],

              // Recommended Actions & Uncertainties
              if (res.recommendedActions.isNotEmpty) ...[
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Recommended Actions', style: TextStyle(fontWeight: FontWeight.w800)),
                        const SizedBox(height: 8),
                        ...res.recommendedActions.map(
                          (a) => Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('• ', style: TextStyle(fontWeight: FontWeight.w800)),
                                Expanded(child: Text(a)),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
              ],

              if (res.uncertainties.isNotEmpty) ...[
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Uncertainties & Limitations', style: TextStyle(fontWeight: FontWeight.w800)),
                        const SizedBox(height: 8),
                        ...res.uncertainties.map((u) => Text('• $u')),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
              ],

              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () {
                        ref.read(assistantSeedContextProvider.notifier).state = res;
                        context.go('/assistant');
                      },
                      icon: const Icon(Icons.chat_bubble_outline_rounded),
                      label: const Text('Ask FraudShield Assistant'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => context.go('/scan'),
                      icon: const Icon(Icons.document_scanner_outlined),
                      label: const Text('Scan Another'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              AdvisoryBanner(text: res.advisoryDisclaimer),
            ],
          ),
        ),
      ),
    );
  }
}
