import 'package:url_launcher/url_launcher.dart';
import 'dart:async';
import 'dart:io';
import 'package:carousel_slider/carousel_slider.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:just_audio/just_audio.dart';
import 'package:flutter_sound/flutter_sound.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:path_provider/path_provider.dart';
import 'package:timeago/timeago.dart' as timeago;

import '../../chat/api/chat_api.dart';
import '../../../../core/api/gift_api.dart';
import '../../../../core/di/injection.dart';
import '../../../../core/models/gift.dart';
import '../../../core/services/realtime_service.dart';
import '../models/dm_models.dart';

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
  final _recorder = FlutterSoundRecorder();
  bool _recorderReady = false;
  StreamSubscription? _wsSub;

  int?             _convId;
  List<DmMessage>  _messages   = [];
  bool             _loading    = true;
  bool             _loadingMore = false;
  bool             _hasMore    = true;
  int              _page       = 1;
  bool             _sending    = false;
  bool             _hasText    = false;
  String?          _error;
  List<File>       _pendingImages = []; // for multiple image selection

  // Voice recording state
  bool    _isRecording    = false;
  bool    _recordingReady = false;
  String? _recordingPath;
  int     _recordSeconds  = 0;
  Timer?  _recordTimer;

  @override
  void initState() {
    super.initState();
    _init();
    // Reactive send/mic button
    _ctrl.addListener(() {
      final hasText = _ctrl.text.trim().isNotEmpty;
      if (hasText != _hasText) setState(() => _hasText = hasText);
    });
    _scroll.addListener(() {
      // Load older messages when scrolled to top
      if (_scroll.position.pixels <= 80 && !_loadingMore && _hasMore) {
        _loadMore();
      }
    });
  }

  @override
  void dispose() {
    _wsSub?.cancel();
    _ctrl.dispose();
    _scroll.dispose();
    if (_recorderReady) _recorder.closeRecorder();
    _recordTimer?.cancel();
    super.dispose();
  }

  Future<void> _init() async {
    try {
      final data   = await _api.findOrCreate(widget.otherUser.id);
      final convId = data['conversation_id'] as int;
      final msgs   = await _api.getMessages(convId, page: 1);
      if (!mounted) return;
      setState(() {
        _convId   = convId;
        _messages = msgs.reversed.toList();
        _hasMore  = msgs.length >= 20;
        _page     = 2;
        _loading  = false;
      });
      _scrollToBottom();
      _listenWs();
    } catch (e) {
      if (!mounted) return;
      setState(() { _error = e.toString(); _loading = false; });
    }
  }

  Future<void> _loadMore() async {
    if (!_hasMore || _loadingMore || _convId == null) return;
    setState(() => _loadingMore = true);
    final prevLen = _messages.length;
    try {
      final msgs = await _api.getMessages(_convId!, page: _page);
      if (!mounted) return;
      final older = msgs.reversed.toList();
      setState(() {
        _messages    = [...older, ..._messages];
        _hasMore     = msgs.length >= 20;
        _page++;
        _loadingMore = false;
      });
      // Maintain scroll position (don't jump to top)
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scroll.hasClients) {
          final added = _messages.length - prevLen;
          // Approximate: keep user at same message
          _scroll.jumpTo((_scroll.position.pixels + added * 60).clamp(
              0, _scroll.position.maxScrollExtent));
        }
      });
    } catch (_) {
      if (mounted) setState(() => _loadingMore = false);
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
      final files = await _picker.pickMultiImage(imageQuality: 80);
      if (files.isEmpty || !mounted) return;
      setState(() => _sending = true);
      if (files.length == 1) {
        // Single image — send as before
        final url = await _api.uploadImage(File(files[0].path));
        final msg = await _api.sendImage(_convId!, url);
        if (!mounted) return;
        setState(() { _messages.add(msg); _sending = false; });
      } else {
        // Multiple images — upload all and send as one message
        final urls = <String>[];
        for (final f in files) {
          urls.add(await _api.uploadImage(File(f.path)));
        }
        // Send first image as main, attach rest as extra_urls
        final msg = await _api.sendImages(_convId!, urls);
        if (!mounted) return;
        setState(() { _messages.add(msg); _sending = false; });
      }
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

  // ── Voice recording ──────────────────────────────────────────────────────

  Future<void> _startRecording() async {
    final status = await Permission.microphone.request();
    if (!status.isGranted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Microphone permission denied'),
        backgroundColor: Color(0xFFE74C3C),
      ));
      return;
    }
    if (!_recorderReady) {
      await _recorder.openRecorder();
      _recorderReady = true;
    }
    final dir  = await getTemporaryDirectory();
    final path = '${dir.path}/voice_${DateTime.now().millisecondsSinceEpoch}.aac';
    await _recorder.startRecorder(toFile: path, codec: Codec.aacADTS);
    setState(() {
      _isRecording    = true;
      _recordingReady = false;
      _recordingPath  = path;
      _recordSeconds  = 0;
    });
    _recordTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _recordSeconds++);
    });
  }

  Future<void> _stopRecording() async {
    _recordTimer?.cancel();
    await _recorder.stopRecorder();
    setState(() {
      _isRecording    = false;
      _recordingReady = _recordSeconds >= 1; // min 1 second
    });
  }

  void _cancelRecording() {
    _recordTimer?.cancel();
    _recorder.stopRecorder();
    setState(() {
      _isRecording    = false;
      _recordingReady = false;
      _recordingPath  = null;
      _recordSeconds  = 0;
    });
  }

  Future<void> _sendVoice() async {
    if (_recordingPath == null || _convId == null) return;
    final path     = _recordingPath!;
    final duration = _recordSeconds;
    setState(() {
      _sending        = true;
      _recordingReady = false;
      _recordingPath  = null;
      _recordSeconds  = 0;
    });
    try {
      // rename to .aac for upload
      final url = await _api.uploadVoice(File(path), duration);
      final msg = await _api.sendVoice(_convId!, url, duration);
      if (!mounted) return;
      setState(() { _messages.add(msg); _sending = false; });
      _scrollToBottom();
    } catch (e) {
      if (!mounted) return;
      setState(() => _sending = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('Voice failed: $e'),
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
          }
        },
        receiverName: widget.otherUser.username,
      ),
    );
  }

  String _fmtDuration(int seconds) {
    final m = seconds ~/ 60;
    final s = seconds % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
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
      itemCount: _messages.length + (_loadingMore ? 1 : 0),
      itemBuilder: (_, i) {
        // Show spinner at top for loading older messages
        if (_loadingMore && i == 0) {
          return const Padding(
            padding: EdgeInsets.all(12),
            child: Center(child: SizedBox(
              width: 20, height: 20,
              child: CircularProgressIndicator(
                  color: Color(0xFF9B59B6), strokeWidth: 2),
            )),
          );
        }
        final msgIndex = _loadingMore ? i - 1 : i;
        final msg = _messages[msgIndex];
        return _MessageBubble(
          msg: msg,
          isMine: msg.senderId != widget.otherUser.id,
          other: widget.otherUser,
        );
      },
    );
  }

  Widget _buildInputBar() {
    // ── Recording active ──────────────────────────────────────────────────
    if (_isRecording) {
      return Container(
        padding: EdgeInsets.only(
            left: 12, right: 12, top: 8,
            bottom: MediaQuery.of(context).padding.bottom + 8),
        decoration: const BoxDecoration(
          color: Color(0xFF1A0A2E),
          border: Border(top: BorderSide(color: Colors.white12)),
        ),
        child: Row(children: [
          // Cancel
          GestureDetector(
            onTap: _cancelRecording,
            child: const Icon(Icons.delete_outline,
                color: Color(0xFFE74C3C), size: 28),
          ),
          const SizedBox(width: 12),
          // Waveform + timer
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFF2D1B4E),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: const Color(0xFF9B59B6)),
              ),
              child: Row(children: [
                const _PulsingDot(),
                const SizedBox(width: 10),
                Text(_fmtDuration(_recordSeconds),
                    style: const TextStyle(
                        color: Colors.white, fontSize: 14,
                        fontWeight: FontWeight.w600)),
                const SizedBox(width: 10),
                const Expanded(child: _WaveformAnimation()),
              ]),
            ),
          ),
          const SizedBox(width: 12),
          // Stop
          GestureDetector(
            onTap: _stopRecording,
            child: Container(
              width: 44, height: 44,
              decoration: const BoxDecoration(
                color: Color(0xFFE74C3C), shape: BoxShape.circle),
              child: const Icon(Icons.stop, color: Colors.white, size: 22),
            ),
          ),
        ]),
      );
    }

    // ── Recording ready to send ───────────────────────────────────────────
    if (_recordingReady) {
      return Container(
        padding: EdgeInsets.only(
            left: 12, right: 12, top: 8,
            bottom: MediaQuery.of(context).padding.bottom + 8),
        decoration: const BoxDecoration(
          color: Color(0xFF1A0A2E),
          border: Border(top: BorderSide(color: Colors.white12)),
        ),
        child: Row(children: [
          // Discard
          GestureDetector(
            onTap: _cancelRecording,
            child: const Icon(Icons.delete_outline,
                color: Colors.white38, size: 26),
          ),
          const SizedBox(width: 12),
          // Preview player
          Expanded(
            child: _VoicePreviewPlayer(
              path: _recordingPath!,
              duration: _recordSeconds,
            ),
          ),
          const SizedBox(width: 12),
          // Send
          GestureDetector(
            onTap: _sending ? null : _sendVoice,
            child: Container(
              width: 44, height: 44,
              decoration: BoxDecoration(
                color: _sending ? Colors.white12 : const Color(0xFF9B59B6),
                shape: BoxShape.circle,
              ),
              child: _sending
                  ? const Padding(padding: EdgeInsets.all(10),
                      child: CircularProgressIndicator(
                          color: Colors.white, strokeWidth: 2))
                  : const Icon(Icons.send, color: Colors.white, size: 20),
            ),
          ),
        ]),
      );
    }

    // ── Normal input ──────────────────────────────────────────────────────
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
          child: TextField(
            controller: _ctrl,
            style: const TextStyle(color: Colors.white, fontSize: 14),
            maxLines: 5, minLines: 1,
            textInputAction: TextInputAction.newline,
            decoration: InputDecoration(
              hintText: 'Message...',
              hintStyle: const TextStyle(color: Colors.white38, fontSize: 14),
              filled:    true,
              fillColor: const Color(0xFF2D1B4E),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(24),
                borderSide: BorderSide.none,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(24),
                borderSide: BorderSide.none,
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(24),
                borderSide: BorderSide.none,
              ),
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16, vertical: 10),
            ),
          ),
        ),
        const SizedBox(width: 8),
        // Mic or Send button
        GestureDetector(
          onTap: !_hasText
              ? _startRecording
              : (_sending ? null : _sendText),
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
                : Icon(
                    _hasText ? Icons.send : Icons.mic,
                    color: Colors.white, size: 20),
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
          if (msg.isGift)        _GiftBubble(msg: msg, isMine: isMine)
          else if (msg.isImage)  _ImageBubble(msg: msg, isMine: isMine)
          else if (msg.isVoice)  _VoiceBubble(msg: msg, isMine: isMine)
          else                   _TextBubble(msg: msg, isMine: isMine),
        ],
      ),
    );
  }
}

// ── Text Bubble ───────────────────────────────────────────────────────────────

class _TextBubble extends StatelessWidget {
  final DmMessage msg;
  final bool isMine;
  const _TextBubble({required this.msg, required this.isMine});

  // Detect URLs in text and split into parts
  List<_TextPart> _parseParts(String text) {
    final urlRegex = RegExp(
      r'(https?://[^\s]+)',
      caseSensitive: false,
    );
    final parts = <_TextPart>[];
    int last = 0;
    for (final match in urlRegex.allMatches(text)) {
      if (match.start > last) {
        parts.add(_TextPart(text.substring(last, match.start), false));
      }
      parts.add(_TextPart(match.group(0)!, true));
      last = match.end;
    }
    if (last < text.length) {
      parts.add(_TextPart(text.substring(last), false));
    }
    return parts.isEmpty ? [_TextPart(text, false)] : parts;
  }

  Future<void> _openUrl(String url) async {
    final uri = Uri.tryParse(url);
    if (uri != null && await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    final text  = msg.body ?? '';
    final parts = _parseParts(text);
    final hasLinks = parts.any((p) => p.isLink);

    return Column(
      crossAxisAlignment:
          isMine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
      children: [
        ConstrainedBox(
          constraints: BoxConstraints(
              maxWidth: MediaQuery.of(context).size.width * 0.72),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: isMine ? const Color(0xFF9B59B6) : const Color(0xFF2D1B4E),
              borderRadius: BorderRadius.only(
                topLeft:     const Radius.circular(16),
                topRight:    const Radius.circular(16),
                bottomLeft:  Radius.circular(isMine ? 16 : 4),
                bottomRight: Radius.circular(isMine ? 4 : 16),
              ),
            ),
            child: hasLinks
                ? RichText(
                    text: TextSpan(
                      children: parts.map((p) {
                        if (p.isLink) {
                          return WidgetSpan(
                            child: GestureDetector(
                              onTap: () => _openUrl(p.text),
                              child: Text(p.text,
                                  style: const TextStyle(
                                      color:      Color(0xFF5DADE2),
                                      fontSize:   14,
                                      height:     1.4,
                                      decoration: TextDecoration.underline,
                                      decorationColor: Color(0xFF5DADE2))),
                            ),
                          );
                        }
                        return TextSpan(
                          text: p.text,
                          style: const TextStyle(
                              color: Colors.white, fontSize: 14, height: 1.4),
                        );
                      }).toList(),
                    ),
                  )
                : Text(text,
                    style: const TextStyle(
                        color: Colors.white, fontSize: 14, height: 1.4),
                    softWrap: true),
          ),
        ),
        const SizedBox(height: 2),
        Text(timeago.format(msg.createdAt, locale: 'en_short'),
            style: const TextStyle(color: Colors.white38, fontSize: 10)),
      ],
    );
  }
}

class _TextPart {
  final String text;
  final bool   isLink;
  const _TextPart(this.text, this.isLink);
}

// ── Image Bubble ──────────────────────────────────────────────────────────────

class _ImageBubble extends StatelessWidget {
  final DmMessage msg;
  final bool      isMine;
  const _ImageBubble({required this.msg, required this.isMine});

  void _openFullScreen(BuildContext context, int startIndex) {
    final urls = msg.imageUrls.isNotEmpty
        ? msg.imageUrls
        : [msg.body ?? ''];
    Navigator.of(context).push(PageRouteBuilder(
      opaque:       false,
      barrierColor: Colors.black87,
      pageBuilder:  (_, __, ___) => _DmFullScreenGallery(
        urls: urls, startIndex: startIndex),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final urls = msg.imageUrls.isNotEmpty
        ? msg.imageUrls
        : [msg.body ?? ''];

    return Column(
      crossAxisAlignment: isMine
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: urls.length == 1
              ? GestureDetector(
                  onTap: () => _openFullScreen(context, 0),
                  child: CachedNetworkImage(
                    imageUrl: urls[0],
                    width: 200, height: 200, fit: BoxFit.cover,
                    placeholder: (_, __) => Container(
                      width: 200, height: 200,
                      color: const Color(0xFF2D1B4E),
                      child: const Center(
                        child: CircularProgressIndicator(
                            color: Color(0xFF9B59B6)))),
                    errorWidget: (_, __, ___) => Container(
                      width: 200, height: 200,
                      color: const Color(0xFF2D1B4E),
                      child: const Icon(Icons.broken_image,
                          color: Colors.white38, size: 40)),
                  ),
                )
              // Multi-image grid
              : SizedBox(
                  width: 200,
                  child: GridView.builder(
                    shrinkWrap: true,
                    physics:    const NeverScrollableScrollPhysics(),
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount:   urls.length >= 3 ? 3 : 2,
                      crossAxisSpacing: 2, mainAxisSpacing: 2,
                      childAspectRatio: 1,
                    ),
                    itemCount:   urls.length.clamp(0, 6),
                    itemBuilder: (_, i) => GestureDetector(
                      onTap: () => _openFullScreen(context, i),
                      child: Stack(fit: StackFit.expand, children: [
                        CachedNetworkImage(
                            imageUrl: urls[i], fit: BoxFit.cover),
                        if (i == 5 && urls.length > 6)
                          Container(
                            color: Colors.black54,
                            child: Center(
                              child: Text('+${urls.length - 6}',
                                  style: const TextStyle(
                                      color: Colors.white, fontSize: 18,
                                      fontWeight: FontWeight.bold)),
                            ),
                          ),
                      ]),
                    ),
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

// ── DM Full Screen Gallery ────────────────────────────────────────────────────

class _DmFullScreenGallery extends StatefulWidget {
  final List<String> urls;
  final int          startIndex;
  const _DmFullScreenGallery({required this.urls, required this.startIndex});
  @override State<_DmFullScreenGallery> createState() => _DmFullScreenGalleryState();
}

class _DmFullScreenGalleryState extends State<_DmFullScreenGallery> {
  late int _current;
  @override void initState() { super.initState(); _current = widget.startIndex; }

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: () => Navigator.pop(context),
    child: Scaffold(
      backgroundColor: Colors.black,
      body: Stack(children: [
        Center(
          child: widget.urls.length == 1
              ? InteractiveViewer(
                  child: CachedNetworkImage(
                      imageUrl: widget.urls[0], fit: BoxFit.contain))
              : CarouselSlider(
                  options: CarouselOptions(
                    height:              MediaQuery.of(context).size.height,
                    viewportFraction:    1.0,
                    initialPage:         widget.startIndex,
                    enableInfiniteScroll: false,
                    onPageChanged: (i, _) => setState(() => _current = i),
                  ),
                  items: widget.urls.map((url) => InteractiveViewer(
                    child: CachedNetworkImage(
                        imageUrl: url, fit: BoxFit.contain),
                  )).toList(),
                ),
        ),
        Positioned(
          top: MediaQuery.of(context).padding.top + 8, right: 12,
          child: GestureDetector(
            onTap: () => Navigator.pop(context),
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: const BoxDecoration(
                  color: Colors.black54, shape: BoxShape.circle),
              child: const Icon(Icons.close, color: Colors.white, size: 20),
            ),
          ),
        ),
        if (widget.urls.length > 1)
          Positioned(
            bottom: MediaQuery.of(context).padding.bottom + 20,
            left: 0, right: 0,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(widget.urls.length, (i) => Container(
                width: _current == i ? 16 : 6, height: 6,
                margin: const EdgeInsets.symmetric(horizontal: 3),
                decoration: BoxDecoration(
                  color: _current == i ? Colors.white : Colors.white38,
                  borderRadius: BorderRadius.circular(3),
                ),
              )),
            ),
          ),
      ]),
    ),
  );
}

// ── Voice Bubble ──────────────────────────────────────────────────────────────

class _VoiceBubble extends StatefulWidget {
  final DmMessage msg;
  final bool isMine;
  const _VoiceBubble({required this.msg, required this.isMine});

  @override
  State<_VoiceBubble> createState() => _VoiceBubbleState();
}

class _VoiceBubbleState extends State<_VoiceBubble> {
  final _player    = AudioPlayer();
  bool  _playing   = false;
  bool  _loading   = false;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;
  StreamSubscription? _posSub;
  StreamSubscription? _durSub;
  StreamSubscription? _playSub;

  @override
  void initState() {
    super.initState();
    _posSub  = _player.positionStream.listen((p) {
      if (mounted) setState(() => _position = p);
    });
    _durSub  = _player.durationStream.listen((d) {
      if (d != null && mounted) setState(() => _duration = d);
    });
    _playSub = _player.playerStateStream.listen((s) {
      if (mounted) {
        setState(() => _playing = s.playing);
        if (s.processingState == ProcessingState.completed) {
          _player.seek(Duration.zero);
          setState(() { _playing = false; _position = Duration.zero; });
        }
      }
    });
  }

  @override
  void dispose() {
    _posSub?.cancel();
    _durSub?.cancel();
    _playSub?.cancel();
    _player.dispose();
    super.dispose();
  }

  Future<void> _togglePlay() async {
    if (_playing) {
      await _player.pause();
      return;
    }
    setState(() => _loading = true);
    try {
      if (_player.processingState == ProcessingState.idle) {
        await _player.setUrl(widget.msg.body ?? '');
      }
      await _player.play();
    } catch (_) {}
    setState(() => _loading = false);
  }

  String _fmt(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final totalSecs = widget.msg.voiceDuration ?? _duration.inSeconds;
    final progress  = _duration.inMilliseconds > 0
        ? _position.inMilliseconds / _duration.inMilliseconds
        : 0.0;

    return Column(
      crossAxisAlignment: widget.isMine
          ? CrossAxisAlignment.end : CrossAxisAlignment.start,
      children: [
        Container(
          width: 220,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: widget.isMine
                ? const Color(0xFF9B59B6)
                : const Color(0xFF2D1B4E),
            borderRadius: BorderRadius.only(
              topLeft:     const Radius.circular(16),
              topRight:    const Radius.circular(16),
              bottomLeft:  Radius.circular(widget.isMine ? 16 : 4),
              bottomRight: Radius.circular(widget.isMine ? 4 : 16),
            ),
          ),
          child: Row(children: [
            // Play/Pause button
            GestureDetector(
              onTap: _togglePlay,
              child: Container(
                width: 36, height: 36,
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.2),
                  shape: BoxShape.circle,
                ),
                child: _loading
                    ? const Padding(padding: EdgeInsets.all(8),
                        child: CircularProgressIndicator(
                            color: Colors.white, strokeWidth: 2))
                    : Icon(
                        _playing ? Icons.pause : Icons.play_arrow,
                        color: Colors.white, size: 20),
              ),
            ),
            const SizedBox(width: 10),
            // Waveform + progress
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Progress bar
                  ClipRRect(
                    borderRadius: BorderRadius.circular(2),
                    child: LinearProgressIndicator(
                      value: progress.clamp(0.0, 1.0),
                      backgroundColor: Colors.white24,
                      valueColor: const AlwaysStoppedAnimation(Colors.white),
                      minHeight: 3,
                    ),
                  ),
                  const SizedBox(height: 4),
                  // Time
                  Text(
                    _playing
                        ? '${_fmt(_position)} / ${_fmt(_duration)}'
                        : _fmt(Duration(seconds: totalSecs)),
                    style: const TextStyle(
                        color: Colors.white70, fontSize: 10),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            const Icon(Icons.mic, color: Colors.white54, size: 14),
          ]),
        ),
        const SizedBox(height: 2),
        Text(timeago.format(widget.msg.createdAt, locale: 'en_short'),
            style: const TextStyle(color: Colors.white38, fontSize: 10)),
      ],
    );
  }
}

// ── Gift Bubble ───────────────────────────────────────────────────────────────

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

// ── Voice Preview Player (before sending) ─────────────────────────────────────

class _VoicePreviewPlayer extends StatefulWidget {
  final String path;
  final int    duration;
  const _VoicePreviewPlayer({required this.path, required this.duration});

  @override
  State<_VoicePreviewPlayer> createState() => _VoicePreviewPlayerState();
}

class _VoicePreviewPlayerState extends State<_VoicePreviewPlayer> {
  final _player = AudioPlayer();
  bool _playing = false;

  @override
  void initState() {
    super.initState();
    _player.playerStateStream.listen((s) {
      if (mounted) {
        setState(() => _playing = s.playing);
        if (s.processingState == ProcessingState.completed) {
          _player.seek(Duration.zero);
          setState(() => _playing = false);
        }
      }
    });
  }

  @override
  void dispose() { _player.dispose(); super.dispose(); }

  Future<void> _toggle() async {
    if (_playing) {
      await _player.pause();
    } else {
      if (_player.processingState == ProcessingState.idle) {
        await _player.setFilePath(widget.path);
      }
      await _player.play();
    }
  }

  String _fmt(int s) =>
      '${(s ~/ 60).toString().padLeft(2, '0')}:${(s % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
    decoration: BoxDecoration(
      color: const Color(0xFF2D1B4E),
      borderRadius: BorderRadius.circular(24),
      border: Border.all(color: const Color(0xFF9B59B6)),
    ),
    child: Row(children: [
      GestureDetector(
        onTap: _toggle,
        child: Icon(
          _playing ? Icons.pause : Icons.play_arrow,
          color: Colors.white, size: 22),
      ),
      const SizedBox(width: 10),
      const Icon(Icons.mic, color: Color(0xFF9B59B6), size: 14),
      const SizedBox(width: 6),
      Text(_fmt(widget.duration),
          style: const TextStyle(color: Colors.white70, fontSize: 13)),
    ]),
  );
}

// ── Pulsing Dot (recording indicator) ────────────────────────────────────────

class _PulsingDot extends StatefulWidget {
  const _PulsingDot();
  @override
  State<_PulsingDot> createState() => _PulsingDotState();
}

class _PulsingDotState extends State<_PulsingDot>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double>   _anim;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this,
        duration: const Duration(milliseconds: 600))
      ..repeat(reverse: true);
    _anim = Tween<double>(begin: 0.4, end: 1.0).animate(_ctrl);
  }

  @override
  void dispose() { _ctrl.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: _anim,
    child: Container(
      width: 10, height: 10,
      decoration: const BoxDecoration(
          color: Color(0xFFE74C3C), shape: BoxShape.circle),
    ),
  );
}

// ── Waveform Animation ────────────────────────────────────────────────────────

class _WaveformAnimation extends StatefulWidget {
  const _WaveformAnimation();
  @override
  State<_WaveformAnimation> createState() => _WaveformAnimationState();
}

class _WaveformAnimationState extends State<_WaveformAnimation>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this,
        duration: const Duration(milliseconds: 800))
      ..repeat();
  }

  @override
  void dispose() { _ctrl.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _ctrl,
    builder: (_, __) => CustomPaint(
      size: const Size(double.infinity, 24),
      painter: _WaveformPainter(_ctrl.value),
    ),
  );
}

class _WaveformPainter extends CustomPainter {
  final double t;
  _WaveformPainter(this.t);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF9B59B6)
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;

    const bars  = 20;
    final gap   = size.width / bars;
    final heights = [0.3, 0.6, 1.0, 0.7, 0.4, 0.8, 0.5, 0.9, 0.3, 0.7,
                     0.6, 1.0, 0.4, 0.8, 0.5, 0.3, 0.9, 0.6, 0.7, 0.4];

    for (var i = 0; i < bars; i++) {
      final phase  = (t + i / bars) % 1.0;
      final height = size.height * heights[i] *
          (0.5 + 0.5 * (1 + (phase * 2 * 3.14159).truncateToDouble() % 1));
      final x = gap * i + gap / 2;
      canvas.drawLine(
        Offset(x, size.height / 2 - height / 2),
        Offset(x, size.height / 2 + height / 2),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_WaveformPainter old) => old.t != t;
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
  void initState() { super.initState(); _load(); }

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