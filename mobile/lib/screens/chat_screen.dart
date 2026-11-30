import 'package:flutter/material.dart';

import '../models/chat_message.dart';
import '../models/citation.dart';
import '../services/api_client.dart';

/// شاشة المحادثة: اسأل بالعربية واحصل على إجابة موثّقة بالاقتباس.
/// Chat screen: ask in Arabic, get an answer with citations/quotes.
class ChatScreen extends StatefulWidget {
  final ApiClient apiClient;

  const ChatScreen({super.key, required this.apiClient});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final List<ChatMessage> _messages = [];
  final TextEditingController _controller = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  bool _sending = false;
  bool _demoMode = false;

  @override
  void initState() {
    super.initState();
    _loadMode();
    _messages.add(
      ChatMessage.answer(
        'السلام عليكم! اسألني عن مستندات الفريق بالعربية، وسأجيبك مع ذكر المصدر والصفحة والاقتباس.\nمثال: «ما هي شروط فسخ العقد؟»',
        mode: 'demo',
      ),
    );
  }

  Future<void> _loadMode() async {
    final demo = await widget.apiClient.isDemoMode();
    if (mounted) setState(() => _demoMode = demo);
  }

  @override
  void dispose() {
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _sending) return;
    _controller.clear();
    setState(() {
      _messages.add(ChatMessage.user(text));
      _sending = true;
    });
    _scrollToBottom();
    try {
      final answer = await widget.apiClient.askQuestion(text);
      if (!mounted) return;
      setState(() {
        _messages.add(answer);
        _sending = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _messages.add(
          ChatMessage.answer('حدث خطأ: ${e.toString()}', mode: 'demo'),
        );
        _sending = false;
      });
    }
    _scrollToBottom();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('اسأل مستنداتك'),
        actions: [
          IconButton(
            icon: const Icon(Icons.delete_outline),
            tooltip: 'مسح المحادثة',
            onPressed: () => setState(_messages.clear),
          ),
        ],
      ),
      body: Column(
        children: [
          if (_demoMode)
            Container(
              width: double.infinity,
              color: Colors.amber.shade100,
              padding: const EdgeInsets.all(10),
              child: const Text(
                'وضع تجريبي — الإجابات من مستند العيّنة فقط. أدخل عنوان الخادم في الإعدادات لتسأل مستنداتك.',
                textDirection: TextDirection.rtl,
              ),
            ),
          Expanded(
            child: ListView.builder(
              controller: _scrollController,
              padding: const EdgeInsets.all(12),
              itemCount: _messages.length + (_sending ? 1 : 0),
              itemBuilder: (context, index) {
                if (index == _messages.length) {
                  return const Align(
                    alignment: Alignment.centerRight,
                    child: Padding(
                      padding: EdgeInsets.symmetric(vertical: 8),
                      child: CircularProgressIndicator(),
                    ),
                  );
                }
                return _MessageBubble(message: _messages[index]);
              },
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      textDirection: TextDirection.rtl,
                      textAlign: TextAlign.right,
                      decoration: const InputDecoration(
                        hintText: 'اكتب سؤالك بالعربية…',
                        border: OutlineInputBorder(),
                      ),
                      onSubmitted: (_) => _send(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    icon: const Icon(Icons.send),
                    tooltip: 'إرسال',
                    onPressed: _send,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  final ChatMessage message;

  const _MessageBubble({required this.message});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isUser = message.isUser;
    return Align(
      alignment: isUser ? Alignment.centerLeft : Alignment.centerRight,
      child: Container(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.85,
        ),
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isUser
              ? theme.colorScheme.primaryContainer
              : theme.colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              message.text,
              textDirection: TextDirection.rtl,
              style: theme.textTheme.bodyMedium,
            ),
            if (!isUser && message.modeLabel.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                message.modeLabel,
                style: theme.textTheme.labelSmall,
                textDirection: TextDirection.rtl,
              ),
            ],
            if (message.citations.isNotEmpty) ...[
              const SizedBox(height: 8),
              const Text(
                'المصادر:',
                style: TextStyle(fontWeight: FontWeight.bold),
                textDirection: TextDirection.rtl,
              ),
              ...message.citations.map(_CitationCard.new),
            ],
          ],
        ),
      ),
    );
  }
}

class _CitationCard extends StatelessWidget {
  final Citation citation;

  const _CitationCard(this.citation);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(top: 6),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '📄 ${citation.label}',
              style: const TextStyle(fontWeight: FontWeight.bold),
              textDirection: TextDirection.rtl,
            ),
            if (citation.quote.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                '«${citation.quote}»',
                textDirection: TextDirection.rtl,
                style: theme.textTheme.bodySmall,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
