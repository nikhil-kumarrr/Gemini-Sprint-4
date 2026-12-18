import 'package:material_ui/material_ui.dart';

import '../core/theme/app_theme.dart';

class RiskBadge extends StatelessWidget {
  const RiskBadge({
    super.key,
    required this.riskLevel,
    this.large = false,
  });

  final String riskLevel;
  final bool large;

  String get _label {
    switch (riskLevel.toUpperCase()) {
      case 'HIGH':
        return 'HIGH RISK';
      case 'SUSPICIOUS':
      case 'MEDIUM':
        return 'SUSPICIOUS';
      case 'LOW':
        return 'LOW RISK';
      default:
        return 'INCONCLUSIVE';
    }
  }

  IconData get _icon {
    switch (riskLevel.toUpperCase()) {
      case 'HIGH':
        return Icons.gpp_bad_rounded;
      case 'SUSPICIOUS':
      case 'MEDIUM':
        return Icons.warning_amber_rounded;
      case 'LOW':
        return Icons.verified_user_rounded;
      default:
        return Icons.help_outline_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final fg = FraudShieldTheme.riskColor(riskLevel);
    final bg = FraudShieldTheme.riskBackground(riskLevel, isDark);

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: large ? 14 : 10,
        vertical: large ? 8 : 5,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: fg.withValues(alpha: 0.45)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(_icon, size: large ? 18 : 14, color: fg),
          const SizedBox(width: 6),
          Text(
            _label,
            style: TextStyle(
              color: fg,
              fontWeight: FontWeight.w700,
              fontSize: large ? 13 : 11,
              letterSpacing: 0.4,
            ),
          ),
        ],
      ),
    );
  }
}

class AnalysisSourcePill extends StatelessWidget {
  const AnalysisSourcePill({super.key, required this.source});

  final String source;

  @override
  Widget build(BuildContext context) {
    final isLive = source.toLowerCase().contains('live');
    final color = isLive ? FraudShieldTheme.primaryIndigo : FraudShieldTheme.mutedSlate;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isLive ? Icons.auto_awesome : Icons.shield_outlined,
            size: 13,
            color: color,
          ),
          const SizedBox(width: 5),
          Text(
            source,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
