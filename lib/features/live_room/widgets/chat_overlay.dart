import 'package:flutter/material.dart';

import '../../../core/models/chat_message.dart';
import '../../profile/widgets/short_profile_sheet.dart';

class ChatOverlay extends StatefulWidget {
  final List<ChatMessage> messages;
  const ChatOverlay({super.key, required this.messages});

  @override
  State<ChatOverlay> createState() => _ChatOverlayState();
}

class _ChatOverlayState extends State<ChatOverlay> {
  final _scroll = ScrollController();

  @override
  void didUpdateWidget(ChatOverlay old) {
    super.didUpdateWidget(old);
    if (widget.messages.length != old.messages.length) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scroll.hasClients) {
          _scroll.animateTo(
            _scroll.position.maxScrollExtent,
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeOut,
          );
        }
      });
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      controller: _scroll,
      padding: EdgeInsets.zero,
      itemCount: widget.messages.length,
      itemBuilder: (_, i) => _Bubble(msg: widget.messages[i]),
    );
  }
}

class _Bubble extends StatelessWidget {
  final ChatMessage msg;
  const _Bubble({required this.msg});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          GestureDetector(
            onTap: () => ShortProfileSheet.show(context, msg.userId),
            child: CircleAvatar(
              radius: 12,
              backgroundImage:
                  msg.avatarUrl != null ? NetworkImage(msg.avatarUrl!) : null,
              backgroundColor: const Color(0xFF2D1B4E),
              child: msg.avatarUrl == null
                  ? Text(
                      msg.username.isNotEmpty
                          ? msg.username[0].toUpperCase()
                          : '?',
                      style: const TextStyle(fontSize: 10, color: Colors.white),
                    )
                  : null,
            ),
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.black.withOpacity(0.5),
                borderRadius: BorderRadius.circular(12),
              ),
              child: RichText(
                text: TextSpan(
                  children: [
                    TextSpan(
                      text: '${msg.username}  ',
                      style: TextStyle(
                        color:      _levelColor(msg.userLevel),
                        fontSize:   12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    TextSpan(
                      text:  msg.text,
                      style: const TextStyle(
                        color:   Colors.white,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Color _levelColor(int level) {
    if (level >= 50) return const Color(0xFFFFD700);
    if (level >= 30) return const Color(0xFF9B59B6);
    if (level >= 10) return const Color(0xFF3498DB);
    return const Color(0xFF27AE60);
  }
}
