import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../core/theme/app_theme.dart';
import '../state/app_providers.dart';
import '../widgets/risk_badge.dart';

class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key});

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  String _search = '';
  String _riskFilter = '';
  String _typeFilter = '';

  @override
  Widget build(BuildContext context) {
    final historyAsync = ref.watch(historyListProvider);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      onChanged: (v) => setState(() => _search = v.trim().toLowerCase()),
                      decoration: const InputDecoration(
                        hintText: 'Search scan history...',
                        prefixIcon: Icon(Icons.search_rounded),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    tooltip: 'Clear all history',
                    icon: const Icon(Icons.delete_forever_outlined),
                    onPressed: () async {
                      final ok = await showDialog<bool>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          title: const Text('Clear Scan History?'),
                          content: const Text('This deletes all stored scan records for your account.'),
                          actions: [
                            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
                            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Clear')),
                          ],
                        ),
                      );
                      if (ok == true) {
                        await ref.read(apiClientProvider).clearHistory();
                        ref.invalidate(historyListProvider);
                        ref.invalidate(dashboardAnalyticsProvider);
                      }
                    },
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final rl in ['', 'HIGH', 'SUSPICIOUS', 'LOW'])
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: FilterChip(
                          selected: _riskFilter == rl,
                          label: Text(rl.isEmpty ? 'All Risks' : rl),
                          onSelected: (_) => setState(() => _riskFilter = rl),
                        ),
                      ),
                    const SizedBox(width: 8),
                    for (final st in ['', 'message', 'screenshot', 'qr', 'upi', 'url', 'ml_transaction'])
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: FilterChip(
                          selected: _typeFilter == st,
                          label: Text(st.isEmpty ? 'All Types' : st.toUpperCase()),
                          onSelected: (_) => setState(() => _typeFilter = st),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: historyAsync.when(
            data: (items) {
              final filtered = items.where((rec) {
                if (_riskFilter.isNotEmpty && rec.riskLevel.toUpperCase() != _riskFilter) return false;
                if (_typeFilter.isNotEmpty && rec.scanType.toLowerCase() != _typeFilter) return false;
                if (_search.isNotEmpty &&
                    !rec.summary.toLowerCase().contains(_search) &&
                    !rec.category.toLowerCase().contains(_search) &&
                    !rec.redactedInputPreview.toLowerCase().contains(_search)) {
                  return false;
                }
                return true;
              }).toList();

              if (filtered.isEmpty) {
                return const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text('No matching scans found. Run a scan or adjust your filters.'),
                  ),
                );
              }

              return RefreshIndicator(
                onRefresh: () async => ref.invalidate(historyListProvider),
                child: ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: filtered.length,
                  itemBuilder: (context, index) {
                    final rec = filtered[index];
                    return Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      child: ListTile(
                        onTap: () {
                          ref.read(activeScanResultProvider.notifier).state = rec.result;
                          context.push('/result');
                        },
                        leading: CircleAvatar(
                          backgroundColor: FraudShieldTheme.riskColor(rec.riskLevel).withValues(alpha: 0.14),
                          child: Icon(
                            Icons.shield_outlined,
                            color: FraudShieldTheme.riskColor(rec.riskLevel),
                          ),
                        ),
                        title: Text(rec.category, style: const TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(rec.summary, maxLines: 2, overflow: TextOverflow.ellipsis),
                            const SizedBox(height: 4),
                            Text(
                              '${rec.scanType.toUpperCase()} · ${DateFormat('dd MMM, HH:mm').format(rec.createdAt.toLocal())}',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            RiskBadge(riskLevel: rec.riskLevel),
                            IconButton(
                              icon: const Icon(Icons.delete_outline, size: 20),
                              onPressed: () async {
                                await ref.read(apiClientProvider).deleteHistoryItem(rec.scanId);
                                ref.invalidate(historyListProvider);
                                ref.invalidate(dashboardAnalyticsProvider);
                              },
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              );
            },
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Center(child: Text('Error loading history: $e')),
          ),
        ),
      ],
    );
  }
}
