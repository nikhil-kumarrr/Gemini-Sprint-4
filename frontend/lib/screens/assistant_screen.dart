import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_tts/flutter_tts.dart';

import '../core/theme/app_theme.dart';
import '../state/app_providers.dart';
import '../widgets/advisory_banner.dart';
import '../widgets/risk_badge.dart';

class _ChatBubble {
  const _ChatBubble({
    required this.isUser,
    required this.text,
    this.source,
  });

  final bool isUser;
  final String text;
  final String? source;
}

class AssistantScreen extends ConsumerStatefulWidget {
  const AssistantScreen({super.key});

  @override
  ConsumerState<AssistantScreen> createState() => _AssistantScreenState();
}

class _AssistantScreenState extends ConsumerState<AssistantScreen> {
  final _inputCtrl = TextEditingController();
  final _tts = FlutterTts();
  final List<_ChatBubble> _messages = [];
  String? _conversationId;
  bool _sending = false;
  List<String> _suggestions = const [
    'Why did you flag this message?',
    'Explain this in Hindi.',
    'What should I do if I already paid?',
    'How can I verify the sender?',
  ];

  @override
  void initState() {
    super.initState();
    _messages.add(
      const _ChatBubble(
        isUser: false,
        text:
            'Hi, I am FraudShield Assistant. Ask me about any flagged message, UPI collect request, screenshot, or what steps to take if you suspect fraud.',
        source: 'FraudShield Assistant',
      ),
    );
  }

  @override
  void dispose() {
    _inputCtrl.dispose();
    _tts.stop();
    super.dispose();
  }

  Future<void> _send(String text) async {
    final clean = text.trim();
    if (clean.isEmpty || _sending) return;
    _inputCtrl.clear();

    final seedCtx = ref.read(assistantSeedContextProvider);
    final lang = ref.read(languageProvider);
    final demoMode = ref.read(demoModeProvider);

    setState(() {
      _messages.add(_ChatBubble(isUser: true, text: clean));
      _sending = true;
    });

    try {
      final res = await ref.read(apiClientProvider).assistantChat(
            message: clean,
            conversationId: _conversationId,
            scanId: seedCtx?.scanId,
            scanContext: seedCtx == null
                ? null
                : {
                    'category': seedCtx.category,
                    'risk_level': seedCtx.riskLevel,
                    'summary': seedCtx.summary,
                  },
            language: lang,
            demoMode: demoMode,
          );
      _conversationId = res['conversation_id']?.toString();
      final sug = (res['suggested_questions'] as List<dynamic>? ?? []).map((e) => e.toString()).toList();
      if (mounted) {
        setState(() {
          if (sug.isNotEmpty) _suggestions = sug;
          _messages.add(
            _ChatBubble(
              isUser: false,
              text: res['reply']?.toString() ?? '',
              source: res['analysis_source']?.toString(),
            ),
          );
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _messages.add(
            _ChatBubble(
              isUser: false,
              text: 'Unable to reach FraudShield backend: $e',
              source: 'Offline Notice',
            ),
          );
        });
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _speak(String text) async {
    final lang = ref.read(languageProvider);
    await _tts.setLanguage(lang == 'hi' ? 'hi-IN' : 'en-IN');
    await _tts.speak(text);
  }

  @override
  Widget build(BuildContext context) {
    final seedCtx = ref.watch(assistantSeedContextProvider);

    return Column(
      children: [
        if (seedCtx != null)
          Container(
            width: double.infinity,
            margin: const EdgeInsets.fromLTRB(16, 10, 16, 0),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: FraudShieldTheme.aiLavenderSurface,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                RiskBadge(riskLevel: seedCtx.riskLevel),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Context: ${seedCtx.category}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w700, color: FraudShieldTheme.deepNavy),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close, size: 18),
                  onPressed: () => ref.read(assistantSeedContextProvider.notifier).state = null,
                ),
              ],
            ),
          ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: _messages.length,
            itemBuilder: (context, index) {
              final m = _messages[index];
              return Align(
                alignment: m.isUser ? Alignment.centerRight : Alignment.centerLeft,
                child: Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(14),
                  constraints: const BoxConstraints(maxWidth: 580),
                  decoration: BoxDecoration(
                    color: m.isUser
                        ? FraudShieldTheme.primaryIndigo
                        : Theme.of(context).cardTheme.color,
                    borderRadius: BorderRadius.circular(16),
                    border: m.isUser ? null : Border.all(color: FraudShieldTheme.cardBorder),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (!m.isUser && m.source != null) ...[
                        AnalysisSourcePill(source: m.source!),
                        const SizedBox(height: 6),
                      ],
                      SelectableText(
                        m.text,
                        style: TextStyle(
                          color: m.isUser ? Colors.white : null,
                          height: 1.45,
                        ),
                      ),
                      if (!m.isUser) ...[
                        const SizedBox(height: 6),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: 'Copy response',
                              icon: const Icon(Icons.copy_rounded, size: 16),
                              onPressed: () {
                                Clipboard.setData(ClipboardData(text: m.text));
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('Copied to clipboard')),
                                );
                              },
                            ),
                            IconButton(
                              tooltip: 'Read aloud',
                              icon: const Icon(Icons.volume_up_outlined, size: 18),
                              onPressed: () => _speak(m.text),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: Row(
            children: _suggestions
                .map(
                  (q) => Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ActionChip(
                      label: Text(q),
                      onPressed: () => _send(q),
                    ),
                  ),
                )
                .toList(),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
          child: Row(
            children: [
              IconButton(
                tooltip: 'Clear conversation',
                icon: const Icon(Icons.delete_sweep_outlined),
                onPressed: () => setState(() {
                  _messages.removeRange(1, _messages.length);
                  _conversationId = null;
                }),
              ),
              Expanded(
                child: TextField(
                  controller: _inputCtrl,
                  onSubmitted: _send,
                  decoration: const InputDecoration(
                    hintText: 'Ask FraudShield Assistant (English or Hindi)...',
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: _sending ? null : () => _send(_inputCtrl.text),
                child: _sending
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : const Icon(Icons.send_rounded),
              ),
            ],
          ),
        ),
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: AdvisoryBanner(
            text: 'India official cyber fraud helpline: 1930 · https://cybercrime.gov.in · RBI Sachet: https://sachet.rbi.org.in',
          ),
        ),
      ],
    );
  }
}
