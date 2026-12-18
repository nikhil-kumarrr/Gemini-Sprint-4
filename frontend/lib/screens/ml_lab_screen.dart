import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/theme/app_theme.dart';
import '../models/scan_models.dart';
import '../state/app_providers.dart';
import '../widgets/advisory_banner.dart';
import '../widgets/risk_badge.dart';

class MLLabScreen extends ConsumerStatefulWidget {
  const MLLabScreen({super.key, this.initialKind = 'random'});

  final String initialKind;

  @override
  ConsumerState<MLLabScreen> createState() => _MLLabScreenState();
}

class _MLLabScreenState extends ConsumerState<MLLabScreen> {
  ModelInfoData? _modelInfo;
  TransactionSample? _sample;
  MLPredictResult? _prediction;
  double _threshold = 0.50;
  final _amountCtrl = TextEditingController();
  int _hourOfDay = 12;
  bool _includeGemini = true;
  bool _loadingInfo = true;
  bool _predicting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _initLab();
  }

  Future<void> _initLab() async {
    setState(() {
      _loadingInfo = true;
      _error = null;
    });
    try {
      final api = ref.read(apiClientProvider);
      final info = await api.getModelInfo();
      final kind = widget.initialKind == 'fraud' || widget.initialKind == 'legit'
          ? widget.initialKind
          : 'all';
      final samples = await api.getTransactionSamples(kind: kind, limit: 1);
      if (mounted) {
        setState(() {
          _modelInfo = info;
          if (samples.isNotEmpty) {
            _applySample(samples.first);
          }
          _loadingInfo = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _loadingInfo = false;
        });
      }
    }
  }

  void _applySample(TransactionSample s) {
    _sample = s;
    _amountCtrl.text = (s.features['Amount'] ?? 0).toStringAsFixed(2);
    _hourOfDay = s.hourOfDay;
    _prediction = null;
  }

  Future<void> _loadSample(String kind) async {
    setState(() => _predicting = true);
    try {
      final samples = await ref.read(apiClientProvider).getTransactionSamples(kind: kind, limit: 1);
      if (samples.isNotEmpty && mounted) {
        setState(() => _applySample(samples.first));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed to load sample: $e')));
      }
    } finally {
      if (mounted) setState(() => _predicting = false);
    }
  }

  Future<void> _runInference() async {
    final sample = _sample;
    if (sample == null) return;
    setState(() => _predicting = true);
    try {
      final edited = Map<String, double>.from(sample.features);
      final parsedAmount = double.tryParse(_amountCtrl.text.trim());
      if (parsedAmount != null && parsedAmount >= 0) {
        edited['Amount'] = parsedAmount;
      }
      edited['Time'] = (_hourOfDay * 3600).toDouble();

      final res = await ref.read(apiClientProvider).predictTransaction(
            transaction: edited,
            threshold: _threshold,
            includeGeminiExplanation: _includeGemini,
            language: ref.read(languageProvider),
          );
      ref.invalidate(dashboardAnalyticsProvider);
      ref.invalidate(historyListProvider);
      if (mounted) setState(() => _prediction = res);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Inference error: $e')));
      }
    } finally {
      if (mounted) setState(() => _predicting = false);
    }
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_loadingInfo) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, size: 42, color: FraudShieldTheme.highRiskRed),
              const SizedBox(height: 10),
              Text('Unable to load ML Transaction Lab: $_error', textAlign: TextAlign.center),
              const SizedBox(height: 12),
              FilledButton(onPressed: _initLab, child: const Text('Retry')),
            ],
          ),
        ),
      );
    }

    final info = _modelInfo!;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    const AnalysisSourcePill(source: 'Live ML Prediction'),
                    Chip(label: Text('${info.datasetTransactions} ULB rows (${info.datasetFrauds} fraud)')),
                    Chip(label: Text('ROC-AUC ${info.rocAuc.toStringAsFixed(3)} · PR-AUC ${info.prAuc.toStringAsFixed(3)}')),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  'ML Transaction Lab (ULB Credit Card Model)',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                Text(
                  'Uses the preserved scikit-learn Logistic Regression pipeline with real V1-V28 PCA dataset rows. Never fabricates PCA features from UPI text.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),

        // Sample Picker & Editable Inputs
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('1. Load Genuine Dataset Transaction', style: TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton(
                      onPressed: _predicting ? null : () => _loadSample('all'),
                      child: const Text('Random Sample'),
                    ),
                    OutlinedButton(
                      onPressed: _predicting ? null : () => _loadSample('legit'),
                      child: const Text('Legitimate Sample'),
                    ),
                    OutlinedButton(
                      onPressed: _predicting ? null : () => _loadSample('fraud'),
                      child: const Text('Fraudulent Sample'),
                    ),
                  ],
                ),
                if (_sample != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    'Sample ID: ${_sample!.sampleId} · Ground Truth: ${_sample!.groundTruthLabel.toUpperCase()} (hidden from model)',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _amountCtrl,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: const InputDecoration(labelText: r'Amount (USD $)'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Hour of Day: $_hourOfDay:00', style: const TextStyle(fontWeight: FontWeight.w600)),
                            Slider(
                              value: _hourOfDay.toDouble(),
                              min: 0,
                              max: 23,
                              divisions: 23,
                              onChanged: (v) => setState(() => _hourOfDay = v.round()),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  Text('Decision Threshold: ${_threshold.toStringAsFixed(2)}', style: const TextStyle(fontWeight: FontWeight.w600)),
                  Slider(
                    value: _threshold,
                    min: 0.05,
                    max: 0.99,
                    divisions: 94,
                    onChanged: (v) => setState(() => _threshold = v),
                  ),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _includeGemini,
                    onChanged: (v) => setState(() => _includeGemini = v ?? true),
                    title: const Text('Include Gemini plain-language explanation'),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _predicting ? null : _runInference,
                      icon: const Icon(Icons.play_arrow_rounded),
                      label: Text(_predicting ? 'Running Inference...' : 'Run Actual ML Inference'),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),

        // Live ML Inference Output
        if (_prediction != null) ...[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      RiskBadge(riskLevel: _prediction!.riskLevel.toUpperCase(), large: true),
                      Text(
                        '${(_prediction!.fraudProbability * 100).toStringAsFixed(1)}% Fraud Prob.',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: FraudShieldTheme.riskColor(_prediction!.riskLevel),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Decision at threshold ${_prediction!.threshold.toStringAsFixed(2)}: ${_prediction!.isFraud ? "FLAGGED AS FRAUD" : "BELOW THRESHOLD (LEGIT)"}',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 12),
                  const Text('Top Feature Contributions', style: TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  ..._prediction!.topContributions.map((c) {
                    final isUp = c.direction == 'increases_risk';
                    final color = isUp ? FraudShieldTheme.highRiskRed : FraudShieldTheme.lowRiskGreen;
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          Icon(
                            isUp ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded,
                            size: 16,
                            color: color,
                          ),
                          const SizedBox(width: 8),
                          Expanded(child: Text(c.label)),
                          Text(
                            '${c.contribution >= 0 ? '+' : ''}${c.contribution.toStringAsFixed(3)}',
                            style: TextStyle(fontWeight: FontWeight.w700, color: color),
                          ),
                        ],
                      ),
                    );
                  }),
                  if (_prediction!.geminiExplanation != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: FraudShieldTheme.aiLavenderSurface,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Explanation (${_prediction!.geminiExplanationSource ?? 'AI'})',
                            style: const TextStyle(fontWeight: FontWeight.w700, color: FraudShieldTheme.deepNavy),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _prediction!.geminiExplanation!,
                            style: const TextStyle(color: FraudShieldTheme.deepNavy),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
        ],

        // Threshold Evaluation & Precision-Recall Curve
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Independent Holdout Threshold Evaluation',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                ),
                const SizedBox(height: 4),
                Text(
                  'Honest evaluation on 284,020 holdout rows (98 frauds). Explains why default threshold 0.50 has ~0.96% precision on imbalanced data.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 14),
                if (info.prCurve.isNotEmpty)
                  SizedBox(
                    height: 180,
                    child: LineChart(
                      LineChartData(
                        minX: 0,
                        maxX: 1,
                        minY: 0,
                        maxY: 1,
                        titlesData: const FlTitlesData(
                          topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                          rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                        ),
                        lineBarsData: [
                          LineChartBarData(
                            spots: info.prCurve
                                .map((p) => FlSpot(p['recall'] ?? 0, p['precision'] ?? 0))
                                .toList(),
                            isCurved: false,
                            color: FraudShieldTheme.primaryIndigo,
                            barWidth: 2.5,
                            dotData: const FlDotData(show: false),
                          ),
                        ],
                      ),
                    ),
                  ),
                const SizedBox(height: 12),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: DataTable(
                    columns: const [
                      DataColumn(label: Text('Thresh')),
                      DataColumn(label: Text('Precision')),
                      DataColumn(label: Text('Recall')),
                      DataColumn(label: Text('F1')),
                      DataColumn(label: Text('FPR')),
                      DataColumn(label: Text('TP/FP/FN/TN')),
                    ],
                    rows: info.thresholdRows
                        .map(
                          (r) => DataRow(
                            cells: [
                              DataCell(Text(r.threshold.toStringAsFixed(2))),
                              DataCell(Text('${(r.precision * 100).toStringAsFixed(2)}%')),
                              DataCell(Text('${(r.recall * 100).toStringAsFixed(1)}%')),
                              DataCell(Text(r.f1.toStringAsFixed(3))),
                              DataCell(Text('${(r.falsePositiveRate * 100).toStringAsFixed(2)}%')),
                              DataCell(Text('${r.tp}/${r.fp}/${r.fn}/${r.tn}')),
                            ],
                          ),
                        )
                        .toList(),
                  ),
                ),
                const SizedBox(height: 10),
                ...info.limitations.map((l) => Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text('• $l', style: Theme.of(context).textTheme.bodySmall),
                    )),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        const AdvisoryBanner(),
      ],
    );
  }
}
