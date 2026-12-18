import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/theme/app_theme.dart';
import '../state/app_providers.dart';
import '../widgets/advisory_banner.dart';

class AnalyticsScreen extends ConsumerWidget {
  const AnalyticsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final analyticsAsync = ref.watch(dashboardAnalyticsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Personal Security Analytics')),
      body: analyticsAsync.when(
        data: (data) => Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 920),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Risk Distribution (Computed from Your Actual Scans)',
                          style: TextStyle(fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 16),
                        if (data.totalScans == 0)
                          const Text('No scans recorded yet. Perform scans to view dynamic charts.')
                        else
                          SizedBox(
                            height: 200,
                            child: PieChart(
                              PieChartData(
                                sections: [
                                  if (data.highRiskCount > 0)
                                    PieChartSectionData(
                                      value: data.highRiskCount.toDouble(),
                                      color: FraudShieldTheme.highRiskRed,
                                      title: 'High (${data.highRiskCount})',
                                      titleStyle: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12),
                                    ),
                                  if (data.suspiciousCount > 0)
                                    PieChartSectionData(
                                      value: data.suspiciousCount.toDouble(),
                                      color: FraudShieldTheme.suspiciousAmber,
                                      title: 'Susp (${data.suspiciousCount})',
                                      titleStyle: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12),
                                    ),
                                  if (data.lowRiskCount > 0)
                                    PieChartSectionData(
                                      value: data.lowRiskCount.toDouble(),
                                      color: FraudShieldTheme.lowRiskGreen,
                                      title: 'Low (${data.lowRiskCount})',
                                      titleStyle: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12),
                                    ),
                                  if (data.inconclusiveCount > 0)
                                    PieChartSectionData(
                                      value: data.inconclusiveCount.toDouble(),
                                      color: FraudShieldTheme.inconclusiveGray,
                                      title: 'Inc (${data.inconclusiveCount})',
                                      titleStyle: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12),
                                    ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Weekly Scan Activity', style: TextStyle(fontWeight: FontWeight.w800)),
                        const SizedBox(height: 16),
                        if (data.weeklyActivity.isEmpty)
                          const Text('No daily activity yet.')
                        else
                          SizedBox(
                            height: 180,
                            child: BarChart(
                              BarChartData(
                                barGroups: List.generate(data.weeklyActivity.length, (i) {
                                  final cnt = (data.weeklyActivity[i]['count'] as num).toDouble();
                                  return BarChartGroupData(
                                    x: i,
                                    barRods: [
                                      BarChartRodData(
                                        toY: cnt,
                                        color: FraudShieldTheme.primaryIndigo,
                                        width: 18,
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                    ],
                                  );
                                }),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Most Frequent Warning Signs', style: TextStyle(fontWeight: FontWeight.w800)),
                        const SizedBox(height: 8),
                        if (data.topWarningSigns.isEmpty)
                          const Text('No warning signs logged yet.')
                        else
                          ...data.topWarningSigns.map(
                            (w) => ListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(w['reason'].toString()),
                              trailing: Chip(label: Text('${w['count']}')),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Personalised Recommendations', style: TextStyle(fontWeight: FontWeight.w800)),
                        const SizedBox(height: 8),
                        ...data.recommendations.map((r) => Padding(
                              padding: const EdgeInsets.only(bottom: 6),
                              child: Text('• $r'),
                            )),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                const AdvisoryBanner(
                  text: 'Analytics reflect your actual stored scans only. FraudShield never fabricates "money saved" or "fraud prevented" numbers.',
                ),
              ],
            ),
          ),
        ),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error loading analytics: $e')),
      ),
    );
  }
}
