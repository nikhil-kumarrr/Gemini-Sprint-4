import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/theme/app_theme.dart';
import '../state/app_providers.dart';
import '../widgets/advisory_banner.dart';
import '../widgets/risk_badge.dart';

class HomeDashboardScreen extends ConsumerWidget {
  const HomeDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authProvider);
    final lang = ref.watch(languageProvider);
    final demoMode = ref.watch(demoModeProvider);
    final analyticsAsync = ref.watch(dashboardAnalyticsProvider);
    final historyAsync = ref.watch(historyListProvider);

    final isHindi = lang == 'hi';

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(dashboardAnalyticsProvider);
        ref.invalidate(historyListProvider);
      },
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Greeting & Demo Mode Switch
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 22,
                        backgroundColor: FraudShieldTheme.primaryIndigo.withValues(alpha: 0.12),
                        child: Icon(Icons.person_rounded, color: FraudShieldTheme.primaryIndigo),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isHindi
                                  ? 'Namaste, ${auth.displayName}'
                                  : 'Hello, ${auth.displayName}',
                              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w800,
                                  ),
                            ),
                            Text(
                              auth.email ?? (auth.isGuest ? 'Guest Session · Local & Cloud Ready' : auth.uid),
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      Switch.adaptive(
                        value: demoMode,
                        onChanged: (v) => ref.read(demoModeProvider.notifier).state = v,
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        demoMode
                            ? 'Competition Demo Mode ON (Offline Scenarios Ready)'
                            : 'Live Mode (Gemini + Real ML Backend)',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: demoMode
                                  ? FraudShieldTheme.suspiciousAmber
                                  : FraudShieldTheme.mutedSlate,
                              fontWeight: FontWeight.w600,
                            ),
                      ),
                      TextButton.icon(
                        onPressed: () {
                          ref.read(languageProvider.notifier).state = isHindi ? 'en' : 'hi';
                        },
                        icon: const Icon(Icons.translate_rounded, size: 16),
                        label: Text(isHindi ? 'English' : 'हिंदी'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: () => context.go('/scan'),
                      icon: const Icon(Icons.shield_outlined),
                      label: Text(isHindi ? 'Abhi Scan Karein (Scan Now)' : 'Scan Now — Check Message, QR, URL or Screenshot'),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Real Statistics from stored scan history
          analyticsAsync.when(
            data: (stats) => Row(
              children: [
                Expanded(
                  child: _StatCard(
                    title: isHindi ? 'Total Scans' : 'Total Scans',
                    value: '${stats.totalScans}',
                    color: FraudShieldTheme.primaryIndigo,
                    icon: Icons.radar_rounded,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _StatCard(
                    title: 'High Risk',
                    value: '${stats.highRiskCount}',
                    color: FraudShieldTheme.highRiskRed,
                    icon: Icons.gpp_bad_rounded,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _StatCard(
                    title: 'Suspicious',
                    value: '${stats.suspiciousCount}',
                    color: FraudShieldTheme.suspiciousAmber,
                    icon: Icons.warning_amber_rounded,
                  ),
                ),
              ],
            ),
            loading: () => const LinearProgressIndicator(),
            error: (e, _) => Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    const Icon(Icons.cloud_off_rounded, color: FraudShieldTheme.suspiciousAmber),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Backend unreachable at ${ref.read(apiClientProvider).baseUrl}. Check backend server or enable Demo Mode.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                    TextButton(
                      onPressed: () => ref.invalidate(dashboardAnalyticsProvider),
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 18),

          // Quick Actions
          Text(
            isHindi ? 'Quick Actions' : 'Quick Actions',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 10),
          GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: MediaQuery.of(context).size.width > 700 ? 4 : 2,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            childAspectRatio: 1.55,
            children: [
              _QuickActionTile(
                icon: Icons.sms_failed_outlined,
                title: 'Message / SMS',
                subtitle: 'Gemini scam analysis',
                onTap: () => context.go('/scan?tab=0'),
              ),
              _QuickActionTile(
                icon: Icons.image_search_rounded,
                title: 'Screenshot AI',
                subtitle: 'Redact & Vision scan',
                onTap: () => context.go('/scan?tab=1'),
              ),
              _QuickActionTile(
                icon: Icons.qr_code_scanner_rounded,
                title: 'QR & UPI Check',
                subtitle: 'Decode safely first',
                onTap: () => context.go('/scan?tab=2'),
              ),
              _QuickActionTile(
                icon: Icons.science_rounded,
                title: 'ML Transaction Lab',
                subtitle: 'ULB Logistic Model',
                onTap: () => context.go('/ml-lab'),
              ),
              _QuickActionTile(
                icon: Icons.link_rounded,
                title: 'URL Phishing',
                subtitle: 'Domain & lookalike check',
                onTap: () => context.go('/scan?tab=4'),
              ),
              _QuickActionTile(
                icon: Icons.auto_awesome_rounded,
                title: 'FraudShield Assistant',
                subtitle: 'Ask in EN / Hindi',
                onTap: () => context.go('/assistant'),
              ),
              _QuickActionTile(
                icon: Icons.quiz_rounded,
                title: 'Scam Simulator',
                subtitle: 'Train with quizzes',
                onTap: () => context.push('/simulator'),
              ),
              _QuickActionTile(
                icon: Icons.bar_chart_rounded,
                title: 'Security Analytics',
                subtitle: 'Charts & trends',
                onTap: () => context.push('/analytics'),
              ),
            ],
          ),
          const SizedBox(height: 18),

          // Security Awareness Tip
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: FraudShieldTheme.aiLavenderSurface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: FraudShieldTheme.primaryIndigo.withValues(alpha: 0.25)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.lightbulb_outline_rounded, color: FraudShieldTheme.primaryIndigo),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isHindi ? 'Suraksha Tip' : 'Security Awareness Tip',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: FraudShieldTheme.deepNavy,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        isHindi
                            ? 'Paise ya refund receive karne ke liye kabhi bhi UPI PIN enter karne ya QR code scan karne ki zaroorat nahi hoti.'
                            : 'Receiving money or a refund via UPI never requires entering your UPI PIN or approving a collect request.',
                        style: const TextStyle(
                          fontSize: 13,
                          color: FraudShieldTheme.slateText,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          // Recent Activity
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Recent Activity',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
              ),
              TextButton(
                onPressed: () => context.go('/history'),
                child: const Text('View All'),
              ),
            ],
          ),
          historyAsync.when(
            data: (items) {
              if (items.isEmpty) {
                return const Card(
                  child: Padding(
                    padding: EdgeInsets.all(20),
                    child: Text(
                      'No scans recorded yet. Tap "Scan Now" or try a Competition Demo scenario to run your first analysis.',
                    ),
                  ),
                );
              }
              return Column(
                children: items.take(4).map((rec) {
                  return Card(
                    margin: const EdgeInsets.only(bottom: 10),
                    child: ListTile(
                      onTap: () {
                        ref.read(activeScanResultProvider.notifier).state = rec.result;
                        context.push('/result');
                      },
                      leading: CircleAvatar(
                        backgroundColor: FraudShieldTheme.riskColor(rec.riskLevel).withValues(alpha: 0.12),
                        child: Icon(
                          Icons.shield_rounded,
                          color: FraudShieldTheme.riskColor(rec.riskLevel),
                        ),
                      ),
                      title: Text(
                        rec.category,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        rec.summary,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: RiskBadge(riskLevel: rec.riskLevel),
                    ),
                  );
                }).toList(),
              );
            },
            loading: () => const SizedBox.shrink(),
            error: (_, _) => const SizedBox.shrink(),
          ),
          const SizedBox(height: 14),
          const AdvisoryBanner(),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.title,
    required this.value,
    required this.color,
    required this.icon,
  });

  final String title;
  final String value;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color, size: 20),
            const SizedBox(height: 8),
            Text(
              value,
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: color),
            ),
            Text(
              title,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickActionTile extends StatelessWidget {
  const _QuickActionTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: FraudShieldTheme.primaryIndigo, size: 24),
              const SizedBox(height: 8),
              Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
              const SizedBox(height: 2),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
