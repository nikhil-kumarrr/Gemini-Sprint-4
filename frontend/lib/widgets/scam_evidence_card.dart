import 'package:material_ui/material_ui.dart';

import '../core/theme/app_theme.dart';
import '../models/scan_models.dart';

/// Highlights suspicious phrases inside submitted text and lets users tap any
/// phrase or evidence card to inspect why it was flagged.
class HighlightedEvidenceText extends StatelessWidget {
  const HighlightedEvidenceText({
    super.key,
    required this.content,
    required this.warningSigns,
    required this.onTapEvidence,
  });

  final String content;
  final List<WarningSign> warningSigns;
  final void Function(WarningSign sign) onTapEvidence;

  @override
  Widget build(BuildContext context) {
    if (content.trim().isEmpty) {
      return const Text('No text preview available.');
    }

    final spans = <InlineSpan>[];
    final lowerContent = content.toLowerCase();
    final matches = <_HighlightMatch>[];

    for (final ws in warningSigns) {
      final ev = ws.evidence.trim();
      if (ev.length < 3) continue;
      final idx = lowerContent.indexOf(ev.toLowerCase());
      if (idx != -1) {
        matches.add(_HighlightMatch(start: idx, end: idx + ev.length, sign: ws));
      }
    }
    matches.sort((a, b) => a.start.compareTo(b.start));

    int cursor = 0;
    for (final m in matches) {
      if (m.start < cursor) continue;
      if (m.start > cursor) {
        spans.add(TextSpan(text: content.substring(cursor, m.start)));
      }
      final color = FraudShieldTheme.riskColor(
        m.sign.severity == 'high' ? 'HIGH' : 'SUSPICIOUS',
      );
      spans.add(
        WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: InkWell(
            onTap: () => onTapEvidence(m.sign),
            borderRadius: BorderRadius.circular(6),
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 2, vertical: 1),
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: color.withValues(alpha: 0.55)),
              ),
              child: Text(
                content.substring(m.start, m.end),
                style: TextStyle(
                  color: color,
                  fontWeight: FontWeight.w700,
                  fontSize: 13.5,
                ),
              ),
            ),
          ),
        ),
      );
      cursor = m.end;
    }

    if (cursor < content.length) {
      spans.add(TextSpan(text: content.substring(cursor)));
    }

    return SelectableText.rich(
      TextSpan(
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(height: 1.5),
        children: spans,
      ),
    );
  }
}

class _HighlightMatch {
  const _HighlightMatch({required this.start, required this.end, required this.sign});
  final int start;
  final int end;
  final WarningSign sign;
}

class ScamEvidenceCard extends StatelessWidget {
  const ScamEvidenceCard({
    super.key,
    required this.index,
    required this.sign,
    required this.onTap,
  });

  final int index;
  final WarningSign sign;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final severityColor = FraudShieldTheme.riskColor(
      sign.severity == 'high' ? 'HIGH' : (sign.severity == 'medium' ? 'SUSPICIOUS' : 'LOW'),
    );
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                radius: 14,
                backgroundColor: severityColor.withValues(alpha: 0.14),
                child: Text(
                  '$index',
                  style: TextStyle(
                    color: severityColor,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '"${sign.evidence}"',
                      style: TextStyle(
                        color: severityColor,
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      sign.reason,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                    if (sign.explanation.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        sign.explanation,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, size: 18),
            ],
          ),
        ),
      ),
    );
  }
}
