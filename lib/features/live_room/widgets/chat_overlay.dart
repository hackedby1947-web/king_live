import 'package:cached_network_image/cached_network_image.dart';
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
      itemBuilder: (_, i) {
        final msg = widget.messages[i];
        if (msg.isSystem) {
          if (msg.systemType == 'gift') return _GiftBubble(msg: msg);
          return _SystemBubble(msg: msg);
        }
        return _Bubble(msg: msg);
      },
    );
  }
}

// ── Normal chat bubble ────────────────────────────────────────────────────────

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
              padding:
                  const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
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
                        color:    Colors.white,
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

// ── System bubble (join / leave) ──────────────────────────────────────────────

class _SystemBubble extends StatelessWidget {
  final ChatMessage msg;
  const _SystemBubble({required this.msg});

  @override
  Widget build(BuildContext context) {
    final isJoined = msg.systemType == 'joined';
    final icon     = isJoined ? '👋' : '🚶';
    final color    = isJoined
        ? const Color(0xFF27AE60)
        : Colors.white38;

    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          if (msg.avatarUrl != null)
            CircleAvatar(
              radius:          10,
              backgroundImage: NetworkImage(msg.avatarUrl!),
              backgroundColor: const Color(0xFF2D1B4E),
            )
          else
            CircleAvatar(
              radius:          10,
              backgroundColor: const Color(0xFF2D1B4E),
              child: Text(
                msg.username.isNotEmpty ? msg.username[0].toUpperCase() : '?',
                style: const TextStyle(fontSize: 8, color: Colors.white),
              ),
            ),
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color:        Colors.black.withOpacity(0.4),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Text(icon, style: const TextStyle(fontSize: 10)),
              const SizedBox(width: 4),
              Text(
                '${msg.username} ${msg.text}',
                style: TextStyle(color: color, fontSize: 11),
              ),
            ]),
          ),
        ],
      ),
    );
  }
}

// ── Gift bubble ───────────────────────────────────────────────────────────────

class _GiftBubble extends StatelessWidget {
  final ChatMessage msg;
  const _GiftBubble({required this.msg});

  @override
  Widget build(BuildContext context) {
    final meta         = msg.meta ?? {};
    final giftThumb    = meta['gift_thumbnail'] as String? ?? '';
    final giftName     = meta['gift_name']      as String? ?? '';
    final quantity     = meta['quantity']        as int?    ?? 1;
    final targetName   = meta['target_name']     as String? ?? '';

    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              const Color(0xFFFFD700).withOpacity(0.15),
              Colors.black.withOpacity(0.5),
            ],
          ),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
              color: const Color(0xFFFFD700).withOpacity(0.3), width: 1),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Sender avatar
            if (msg.avatarUrl != null)
              CircleAvatar(
                radius:          14,
                backgroundImage: NetworkImage(msg.avatarUrl!),
                backgroundColor: const Color(0xFF2D1B4E),
              )
            else
              CircleAvatar(
                radius:          14,
                backgroundColor: const Color(0xFF2D1B4E),
                child: Text(
                  msg.username.isNotEmpty ? msg.username[0].toUpperCase() : '?',
                  style: const TextStyle(fontSize: 10, color: Colors.white),
                ),
              ),
            const SizedBox(width: 6),

            // Text
            Flexible(
              child: RichText(
                text: TextSpan(children: [
                  TextSpan(
                    text: msg.username,
                    style: const TextStyle(
                        color: Color(0xFFFFD700),
                        fontSize: 11,
                        fontWeight: FontWeight.bold),
                  ),
                  const TextSpan(
                    text: ' → ',
                    style: TextStyle(color: Colors.white38, fontSize: 11),
                  ),
                  TextSpan(
                    text: targetName,
                    style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 11,
                        fontWeight: FontWeight.bold),
                  ),
                  const TextSpan(
                    text: ' sent ',
                    style: TextStyle(color: Colors.white54, fontSize: 11),
                  ),
                  TextSpan(
                    text: giftName,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.bold),
                  ),
                ]),
              ),
            ),
            const SizedBox(width: 6),

            // Gift thumbnail
            if (giftThumb.isNotEmpty)
              CachedNetworkImage(
                imageUrl: giftThumb,
                width:    28,
                height:   28,
                fit:      BoxFit.contain,
                errorWidget: (_, __, ___) =>
                    const Text('🎁', style: TextStyle(fontSize: 18)),
              )
            else
              const Text('🎁', style: TextStyle(fontSize: 18)),

            // Quantity
            if (quantity > 1) ...[
              const SizedBox(width: 4),
              Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 5, vertical: 2),
                decoration: BoxDecoration(
                  color:        const Color(0xFFFFD700),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '×$quantity',
                  style: const TextStyle(
                      color:      Colors.black,
                      fontSize:   9,
                      fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
