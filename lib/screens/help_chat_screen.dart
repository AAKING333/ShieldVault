import 'package:flutter/material.dart';

import '../core/help_bot.dart';
import '../widgets/app_widgets.dart';

class HelpChatScreen extends StatefulWidget {
  const HelpChatScreen({super.key});

  @override
  State<HelpChatScreen> createState() => _HelpChatScreenState();
}

class _HelpChatScreenState extends State<HelpChatScreen> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final List<_ChatMessage> _messages = [
    _ChatMessage.bot(HelpBot.greeting, followUps: HelpBot.quickQuestions),
  ];
  bool _typing = false;

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _send(String text) async {
    final question = text.trim();
    if (question.isEmpty || _typing) return;
    _input.clear();
    setState(() {
      _messages.add(_ChatMessage.user(question));
      _typing = true;
    });
    _jumpToBottom();
    await Future<void>.delayed(const Duration(milliseconds: 420));
    if (!mounted) return;
    final reply = HelpBot.answer(question);
    setState(() {
      _typing = false;
      _messages.add(_ChatMessage.bot(reply.text, followUps: reply.followUps));
    });
    _jumpToBottom();
  }

  void _jumpToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Help & guide'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 14),
            child: StatusPill('OFFLINE', color: AppTheme.cyan),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView.builder(
              controller: _scroll,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              itemCount: _messages.length + (_typing ? 1 : 0),
              itemBuilder: (context, index) {
                if (_typing && index == _messages.length) {
                  return const _TypingBubble();
                }
                final message = _messages[index];
                return _MessageBubble(message: message, onFollowUp: _send);
              },
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _input,
                      textInputAction: TextInputAction.send,
                      onSubmitted: _send,
                      decoration: InputDecoration(
                        hintText: 'Sawal likhein… jaise "backup kaise?"',
                        prefixIcon: Icon(
                          Icons.chat_bubble_outline_rounded,
                          color: AppTheme.muted,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    onPressed: () => _send(_input.text),
                    style: IconButton.styleFrom(
                      backgroundColor: AppTheme.violet,
                      foregroundColor: Colors.white,
                      minimumSize: const Size(52, 52),
                    ),
                    icon: const Icon(Icons.send_rounded),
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

class _ChatMessage {
  _ChatMessage.bot(this.text, {this.followUps = const []}) : fromUser = false;
  _ChatMessage.user(this.text) : fromUser = true, followUps = const [];

  final String text;
  final bool fromUser;
  final List<String> followUps;
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({required this.message, required this.onFollowUp});

  final _ChatMessage message;
  final ValueChanged<String> onFollowUp;

  @override
  Widget build(BuildContext context) {
    final bubble = Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      constraints: const BoxConstraints(maxWidth: 320),
      decoration: BoxDecoration(
        color: message.fromUser ? AppTheme.violet : AppTheme.surfaceRaised,
        borderRadius: BorderRadius.only(
          topLeft: const Radius.circular(16),
          topRight: const Radius.circular(16),
          bottomLeft: Radius.circular(message.fromUser ? 16 : 4),
          bottomRight: Radius.circular(message.fromUser ? 4 : 16),
        ),
        border: message.fromUser ? null : Border.all(color: AppTheme.border),
      ),
      child: Text(
        message.text,
        style: TextStyle(
          color: message.fromUser ? Colors.white : AppTheme.text,
          height: 1.45,
          fontSize: 13.5,
        ),
      ),
    );
    return Column(
      crossAxisAlignment: message.fromUser
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: message.fromUser
              ? MainAxisAlignment.end
              : MainAxisAlignment.start,
          children: [
            if (!message.fromUser) ...[
              Container(
                width: 26,
                height: 26,
                margin: const EdgeInsets.only(right: 8, bottom: 10),
                decoration: BoxDecoration(
                  color: AppTheme.violet.withValues(alpha: 0.18),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.support_agent_rounded,
                  size: 16,
                  color: AppTheme.violet,
                ),
              ),
            ],
            Flexible(child: bubble),
          ],
        ),
        if (message.followUps.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(left: 34, bottom: 12),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final question in message.followUps)
                  ActionChip(
                    label: Text(
                      question,
                      style: TextStyle(fontSize: 12, color: AppTheme.text),
                    ),
                    avatar: Icon(
                      Icons.help_outline_rounded,
                      size: 16,
                      color: AppTheme.violet,
                    ),
                    onPressed: () => onFollowUp(question),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _TypingBubble extends StatelessWidget {
  const _TypingBubble();

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(left: 34, bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: AppTheme.surfaceRaised,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppTheme.border),
        ),
        child: SizedBox(
          width: 34,
          height: 12,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: List.generate(3, (index) => _Dot(delay: index * 180)),
          ),
        ),
      ),
    );
  }
}

class _Dot extends StatefulWidget {
  const _Dot({required this.delay});

  final int delay;

  @override
  State<_Dot> createState() => _DotState();
}

class _DotState extends State<_Dot> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
  );

  @override
  void initState() {
    super.initState();
    Future<void>.delayed(Duration(milliseconds: widget.delay), () {
      if (mounted) _controller.repeat(reverse: true);
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: Tween<double>(begin: 0.25, end: 1).animate(_controller),
      child: Container(
        width: 7,
        height: 7,
        decoration: BoxDecoration(
          color: AppTheme.muted,
          shape: BoxShape.circle,
        ),
      ),
    );
  }
}
