import 'dart:async';
import 'dart:io';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:timeago/timeago.dart' as timeago;

import '../../chat/api/chat_api.dart';
import '../../../../core/api/gift_api.dart';
import '../../../../core/di/injection.dart';
import '../../../../core/models/gift.dart';
import '../../../core/services/realtime_service.dart';
import '../models/dm_models.dart';

/// Fully self-contained chat screen.
/// Does NOT use ChatBloc at all — manages its own state internally.
class ChatScreen extends StatefulWidget {
  final DmUser otherUser;
  const ChatScreen({super.key, required this.otherUser});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _ctrl    = TextEditingController();
  final _scroll  = ScrollController();
  final _picker  = ImagePicker();
  final _api     = ChatApi(client: getIt());
  StreamSubscription? _wsSub;

  int?             _convId;
  List<DmMessage>  _messages  = [];
  bool             _loading   = true;
  bool             _sending   = false;
  String?          _error;

  @override
  void initState() {
    super.initState();
    _init();
  }

  @override
  void dispose() {
    _wsSub?.cancel();
    _ctrl.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _init() async {
    try {
      final data   = await _api.findOrCreate(widget.otherUser.id);
      final convId = data['conversation_id'] as int;
      final msgs   = await _api.getMessages(convId);
      if (!mounted) return;
      setState(() {
        _convId   = convId;
        _messages = msgs.reversed.toList();
        _loading  = false;
      });
      _scrollToBottom();
      _listenWs();
    } catch (e) {
      if (!mounted) return;
      setState(() { _error = e.toString(); _loading = false; });
    }
  }

  void _listenWs() {
    _wsSub = getIt<RealtimeService>().events.listen((event) {
      if (event.type == 'dm.message') {
        try {
          final msg = DmMessage.fromJson(
              event.data['message'] as Map<String, dynamic>);
          if (msg.conversationId == _convId && mounted) {
            setState(() => _messages.add(msg));
            _scrollToBottom();
          }
        } catch (_) {}
      }
    });
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(_scroll.position.maxScrollExtent,
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOut);
      }
    });
  }

  Future<void> _sendText() async {
    final text = _ctrl.text.trim();
    if (text.isEmpty || _convId == null || _sending) return;
    _ctrl.clear();
    setState(() => _sending = true);
    try {
      final msg = await _api.sendText(_convId!, text);
      if (!mounted) return;
      setState(() { _messages.add(msg); _sending = false; });
      _scrollToBottom();
    } catch (e) {
      if (!mounted) return;
      setState(() => _sending = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('Failed to send: $e'),
        backgroundColor: const Color(0xFFE74C3C),
      ));
    }
  }

  Future<void> _pickImage() async {
    if (_convId == null) return;
    try {
      final xFile = await _picker.pickImage(
          source: ImageSource.gallery, imageQuality: 80);
      if (xFile == null || !mounted) return;
      setState(() => _sending = true);
      final url = await _api.uploadImage(File(xFile.path));
      final msg = await _api.sendImage(_convId!, url);
      if (!mounted) return;
      setState(() { _messages.add(msg); _sending = false; });
      _scrollToBottom();
    } catch (e) {
      if (!mounted) return;
      setState(() => _sending = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('Image failed: $e'),
        backgroundColor: const Color(0xFFE74C3C),
      ));
    }
  }

  void _showGiftPicker() {
    if (_convId == null) return;
    final convId = _convId!;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _GiftPickerSheet(
        onGiftSent: (giftId, qty) async {
          Navigator.pop(context);
          setState(() => _sending = true);
          try {
            final res = await _api.sendGift(convId, giftId, qty);
            final msg = DmMessage.fromJson(
                res['message'] as Map<String, dynamic>);
            if (!mounted) return;
            setState(() { _messages.add(msg); _sending = false; });
            _scrollToBottom();
          } catch (e) {
            if (!mounted) return;
            setState(() => _sending = false);
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(
              content: Text('Gift failed: $e'),
              backgroundColor: const Color(0xFFE74C3C),
            ));
          }
        },
        receiverName: widget.otherUser.username,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F0A1A),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1A0A2E),
        iconTheme: const IconThemeData(color: Colors.white),
        titleSpacing: 0,
        title: Row(children: [
          CircleAvatar(
            radius: 18, backgroundColor: const Color(0xFF2D1B4E),
            backgroundImage: widget.otherUser.avatarUrl != null
                ? NetworkImage(widget.otherUser.avatarUrl!) : null,
            child: widget.otherUser.avatarUrl == null
                ? Text(widget.otherUser.username.isNotEmpty
                    ? widget.otherUser.username[0].toUpperCase() : '?',
                    style: const TextStyle(color: Colors.white, fontSize: 14))
                : null,
          ),
          const SizedBox(width: 10),
          Text(widget.otherUser.username,
              style: const TextStyle(color: Colors.white, fontSize: 15,
                  fontWeight: FontWeight.bold)),
          if (widget.otherUser.isVerified) ...[
            const SizedBox(width: 4),
            const Icon(Icons.verified, color: Color(0xFF3498DB), size: 14),
          ],
        ]),
      ),
      body: Column(children: [
        Expanded(child: _buildMessages()),
        _buildInputBar(),
      ]),
    );
  }

  Widget _buildMessages() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator(
          color: Color(0xFF9B59B6)));
    }
    if (_error != null) {
      return Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.error_outline, color: Colors.white38, size: 48),
        const SizedBox(height: 8),
        Text(_error!, style: const TextStyle(color: Colors.white54, fontSize: 13),
            textAlign: TextAlign.center),
        const SizedBox(height: 12),
        ElevatedButton(onPressed: _init, child: const Text('Retry')),
      ]));
    }
    if (_messages.isEmpty) {
      return Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Text('👋', style: TextStyle(fontSize: 48)),
        const SizedBox(height: 12),
        Text('Say hi to ${widget.otherUser.username}!',
            style: const TextStyle(color: Colors.white54, fontSize: 14)),
      ]));
    }
    return ListView.builder(
      controller: _scroll,
      padding: const EdgeInsets.all(12),
      itemCount: _messages.length,
      itemBuilder: (_, i) {
        final msg = _messages[i];
        return _MessageBubble(
          msg: msg,
          isMine: msg.senderId != widget.otherUser.id,
          other: widget.otherUser,
        );
      },
    );
  }

  Widget _buildInputBar() {
    return Container(
      padding: EdgeInsets.only(
          left: 12, right: 12, top: 8,
          bottom: MediaQuery.of(context).padding.bottom + 8),
      decoration: const BoxDecoration(
        color: Color(0xFF1A0A2E),
        border: Border(top: BorderSide(color: Colors.white12)),
      ),
      child: Row(children: [
        GestureDetector(
          onTap: _pickImage,
          child: const Padding(
            padding: EdgeInsets.all(8),
            child: Icon(Icons.image_outlined, color: Colors.white54, size: 24),
          ),
        ),
        const SizedBox(width: 4),
        GestureDetector(
          onTap: _showGiftPicker,
          child: const Padding(
            padding: EdgeInsets.all(8),
            child: Icon(Icons.card_giftcard,
                color: Color(0xFFFFD700), size: 24),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFF2D1B4E),
              borderRadius: BorderRadius.circular(24),
            ),
            child: TextField(
              controller: _ctrl,
              style: const TextStyle(color: Colors.white, fontSize: 14),
              maxLines: 5, minLines: 1,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => _sendText(),
              decoration: const InputDecoration(
                hintText: 'Message...',
                hintStyle: TextStyle(color: Colors.white38, fontSize: 14),
                border: InputBorder.none, isDense: true,
                contentPadding: EdgeInsets.zero,
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        GestureDetector(
          onTap: _sending ? null : _sendText,
          child: Container(
            width: 40, height: 40,
            decoration: BoxDecoration(
              color: _sending ? Colors.white12 : const Color(0xFF9B59B6),
              shape: BoxShape.circle,
            ),
            child: _sending
                ? const Padding(padding: EdgeInsets.all(10),
                    child: CircularProgressIndicator(
                        color: Colors.white, strokeWidth: 2))
                : const Icon(Icons.send, color: Colors.white, size: 18),
          ),
        ),
      ]),
    );
  }
}

// ── Message Bubble ────────────────────────────────────────────────────────────

class _MessageBubble extends StatelessWidget {
  final DmMessage msg;
  final bool isMine;
  final DmUser other;
  const _MessageBubble({required this.msg, required this.isMine, required this.other});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
          bottom: 8, left: isMine ? 60 : 0, right: isMine ? 0 : 60),
      child: Row(
        mainAxisAlignment:
            isMine ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (!isMine) ...[
            CircleAvatar(
              radius: 14, backgroundColor: const Color(0xFF2D1B4E),
              backgroundImage: other.avatarUrl != null
                  ? NetworkImage(other.avatarUrl!) : null,
              child: other.avatarUrl == null
                  ? Text(other.username.isNotEmpty
                      ? other.username[0].toUpperCase() : '?',
                      style: const TextStyle(color: Colors.white, fontSize: 10))
                  : null,
            ),
            const SizedBox(width: 6),
          ],
          if (msg.isGift)       _GiftBubble(msg: msg, isMine: isMine)
          else if (msg.isImage) _ImageBubble(msg: msg, isMine: isMine)
          else                  _TextBubble(msg: msg, isMine: isMine),
        ],
      ),
    );
  }
}

class _TextBubble extends StatelessWidget {
  final DmMessage msg;
  final bool isMine;
  const _TextBubble({required this.msg, required this.isMine});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment:
          isMine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
      children: [
        ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: MediaQuery.of(context).size.width * 0.72,
          ),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: isMine
                  ? const Color(0xFF9B59B6)
                  : const Color(0xFF2D1B4E),
              borderRadius: BorderRadius.only(
                topLeft:     const Radius.circular(16),
                topRight:    const Radius.circular(16),
                bottomLeft:  Radius.circular(isMine ? 16 : 4),
                bottomRight: Radius.circular(isMine ? 4 : 16),
              ),
            ),
            child: Text(
              msg.body ?? '',
              style: const TextStyle(
                  color: Colors.white, fontSize: 14, height: 1.4),
              softWrap: true,
            ),
          ),
        ),
        const SizedBox(height: 2),
        Text(timeago.format(msg.createdAt, locale: 'en_short'),
            style: const TextStyle(color: Colors.white38, fontSize: 10)),
      ],
    );
  }
}

class _ImageBubble extends StatelessWidget {
  final DmMessage msg; final bool isMine;
  const _ImageBubble({required this.msg, required this.isMine});
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: isMine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
    children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: CachedNetworkImage(
          imageUrl: msg.body ?? '', width: 200, height: 200, fit: BoxFit.cover,
          placeholder: (_, __) => Container(width: 200, height: 200,
              color: const Color(0xFF2D1B4E),
              child: const Center(child: CircularProgressIndicator(
                  color: Color(0xFF9B59B6)))),
          errorWidget: (_, __, ___) => Container(width: 200, height: 200,
              color: const Color(0xFF2D1B4E),
              child: const Icon(Icons.broken_image, color: Colors.white38, size: 40)),
        ),
      ),
      const SizedBox(height: 2),
      Text(timeago.format(msg.createdAt, locale: 'en_short'),
          style: const TextStyle(color: Colors.white38, fontSize: 10)),
    ],
  );
}

class _GiftBubble extends StatelessWidget {
  final DmMessage msg; final bool isMine;
  const _GiftBubble({required this.msg, required this.isMine});
  @override
  Widget build(BuildContext context) {
    final gift = msg.gift;
    return Column(
      crossAxisAlignment: isMine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: [
              const Color(0xFFFFD700).withOpacity(0.2),
              const Color(0xFF2D1B4E),
            ]),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFFFD700).withOpacity(0.4)),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (gift != null && gift.thumbnailUrl.isNotEmpty)
              CachedNetworkImage(imageUrl: gift.thumbnailUrl,
                  width: 48, height: 48, fit: BoxFit.contain,
                  errorWidget: (_, __, ___) =>
                      const Text('🎁', style: TextStyle(fontSize: 32)))
            else const Text('🎁', style: TextStyle(fontSize: 32)),
            const SizedBox(width: 10),
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(gift?.name ?? 'Gift', style: const TextStyle(
                  color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold)),
              if (msg.giftQuantity > 1)
                Text('x${msg.giftQuantity}', style: const TextStyle(
                    color: Color(0xFFFFD700), fontSize: 12)),
              Text('${msg.diamondValue} diamonds', style: const TextStyle(
                  color: Color(0xFF9B59B6), fontSize: 11)),
            ]),
          ]),
        ),
        const SizedBox(height: 2),
        Text(timeago.format(msg.createdAt, locale: 'en_short'),
            style: const TextStyle(color: Colors.white38, fontSize: 10)),
      ],
    );
  }
}

// ── Gift Picker ───────────────────────────────────────────────────────────────

class _GiftPickerSheet extends StatefulWidget {
  final Future<void> Function(int giftId, int qty) onGiftSent;
  final String receiverName;
  const _GiftPickerSheet({required this.onGiftSent, required this.receiverName});

  @override
  State<_GiftPickerSheet> createState() => _GiftPickerSheetState();
}

class _GiftPickerSheetState extends State<_GiftPickerSheet> {
  List<Gift> _gifts   = [];
  Gift?      _selected;
  int        _qty     = 1;
  bool       _loading = true;
  String?    _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final gifts = await GiftApi(client: getIt()).getGifts();
      if (mounted) setState(() { _gifts = gifts; _loading = false; });
    } catch (e) {
      if (mounted) setState(() { _error = e.toString(); _loading = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: MediaQuery.of(context).size.height * 0.5,
      decoration: const BoxDecoration(
        color: Color(0xFF1A0A2E),
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: Column(children: [
        Container(width: 40, height: 4,
            margin: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(color: Colors.white24,
                borderRadius: BorderRadius.circular(2))),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(children: [
            const Text('🎁 ', style: TextStyle(fontSize: 18)),
            Text('Send gift to ${widget.receiverName}',
                style: const TextStyle(color: Colors.white, fontSize: 16,
                    fontWeight: FontWeight.bold)),
          ]),
        ),
        const SizedBox(height: 8),
        const Divider(color: Colors.white12),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator(
                  color: Color(0xFF9B59B6)))
              : _error != null
                  ? Center(child: Text(_error!,
                      style: const TextStyle(color: Colors.white38)))
                  : GridView.builder(
                      padding: const EdgeInsets.all(12),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 4, crossAxisSpacing: 8,
                              mainAxisSpacing: 8, childAspectRatio: 0.75),
                      itemCount: _gifts.length,
                      itemBuilder: (_, i) {
                        final g   = _gifts[i];
                        final sel = _selected?.id == g.id;
                        return GestureDetector(
                          onTap: () => setState(() => _selected = g),
                          child: Container(
                            decoration: BoxDecoration(
                              color: sel
                                  ? const Color(0xFF9B59B6).withOpacity(0.3)
                                  : const Color(0xFF2D1B4E),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                  color: sel ? const Color(0xFF9B59B6)
                                      : Colors.transparent, width: 2),
                            ),
                            padding: const EdgeInsets.all(6),
                            child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                              CachedNetworkImage(imageUrl: g.thumbnailUrl,
                                  height: 44,
                                  errorWidget: (_, __, ___) => const Text('🎁',
                                      style: TextStyle(fontSize: 28))),
                              const SizedBox(height: 4),
                              Text(g.name, style: const TextStyle(
                                  color: Colors.white, fontSize: 10),
                                  textAlign: TextAlign.center, maxLines: 1,
                                  overflow: TextOverflow.ellipsis),
                              Text('${g.coinPrice}', style: const TextStyle(
                                  color: Color(0xFFFFD700), fontSize: 9)),
                            ]),
                          ),
                        );
                      },
                    ),
        ),
        if (_selected != null)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: const BoxDecoration(color: Color(0xFF0F0A1A),
                border: Border(top: BorderSide(color: Colors.white12))),
            child: Row(children: [
              GestureDetector(
                onTap: () => setState(() { if (_qty > 1) _qty--; }),
                child: Container(width: 28, height: 28,
                    decoration: const BoxDecoration(color: Color(0xFF2D1B4E),
                        shape: BoxShape.circle),
                    child: const Icon(Icons.remove, color: Colors.white, size: 16)),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text('$_qty', style: const TextStyle(
                    color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
              ),
              GestureDetector(
                onTap: () => setState(() { if (_qty < 99) _qty++; }),
                child: Container(width: 28, height: 28,
                    decoration: const BoxDecoration(color: Color(0xFF2D1B4E),
                        shape: BoxShape.circle),
                    child: const Icon(Icons.add, color: Colors.white, size: 16)),
              ),
              const SizedBox(width: 12),
              Text('${_selected!.coinPrice * _qty} coins',
                  style: const TextStyle(color: Color(0xFFFFD700),
                      fontSize: 14, fontWeight: FontWeight.bold)),
              const Spacer(),
              ElevatedButton(
                onPressed: () => widget.onGiftSent(_selected!.id, _qty),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF9B59B6),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20)),
                  padding: const EdgeInsets.symmetric(
                      horizontal: 24, vertical: 10),
                ),
                child: const Text('Send Gift',
                    style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            ]),
          ),
      ]),
    );
  }
}