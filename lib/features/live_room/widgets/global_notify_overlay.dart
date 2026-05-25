import 'dart:async';
import 'dart:collection';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

// ── Data model ────────────────────────────────────────────────────────────────

class GlobalNotifyData {
  final String  type;
  final String  senderName;
  final String  senderAvatar;
  final String? hostName;
  final String? hostAvatar;
  final String? giftName;
  final String? giftThumbnail;
  final String? gameName;
  final int     amount;

  const GlobalNotifyData({
    required this.type,
    required this.senderName,
    required this.senderAvatar,
    this.hostName,
    this.hostAvatar,
    this.giftName,
    this.giftThumbnail,
    this.gameName,
    required this.amount,
  });

  factory GlobalNotifyData.fromJson(Map<String, dynamic> j) =>
      GlobalNotifyData(
        type:          j['notify_type']    as String? ?? 'gift',
        senderName:    j['sender_name']    as String? ?? '',
        senderAvatar:  j['sender_avatar']  as String? ?? '',
        hostName:      j['host_name']      as String?,
        hostAvatar:    j['host_avatar']    as String?,
        giftName:      j['gift_name']      as String?,
        giftThumbnail: j['gift_thumbnail'] as String?,
        gameName:      j['game_name']      as String?,
        amount:        (j['amount'] as num?)?.toInt()
                       ?? (j['coins'] as num?)?.toInt()
                       ?? 0,
      );
}

// ── Queue manager (singleton) ─────────────────────────────────────────────────

class GlobalNotifyQueue {
  GlobalNotifyQueue._();
  static final instance = GlobalNotifyQueue._();

  final _queue     = Queue<GlobalNotifyData>();
  bool  _isShowing = false;

  OverlayEntry? _entry;
  BuildContext? _context;

  void attach(BuildContext ctx) => _context = ctx;
  void detach() {
    _context = null;
    _entry?.remove();
    _entry      = null;
    _isShowing  = false;
    _queue.clear();
  }

  void enqueue(GlobalNotifyData data) {
    _queue.add(data);
    _tryShow();
  }

  void _tryShow() {
    if (_isShowing || _queue.isEmpty || _context == null) return;
    _isShowing = true;
    final data = _queue.removeFirst();
    _showBanner(data);
  }

  void _showBanner(GlobalNotifyData data) {
    final ctx = _context;
    if (ctx == null) { _isShowing = false; return; }

    _entry = OverlayEntry(
      builder: (_) => _GlobalBanner(
        data:   data,
        onDone: _onDone,
      ),
    );

    Overlay.of(ctx).insert(_entry!);
  }

  void _onDone() {
    _entry?.remove();
    _entry     = null;
    _isShowing = false;
    // Gap between notifications
    Future.delayed(const Duration(milliseconds: 400), _tryShow);
  }
}

// ── Banner widget ─────────────────────────────────────────────────────────────

class _GlobalBanner extends StatefulWidget {
  final GlobalNotifyData data;
  final VoidCallback     onDone;

  const _GlobalBanner({required this.data, required this.onDone});

  @override
  State<_GlobalBanner> createState() => _GlobalBannerState();
}

class _GlobalBannerState extends State<_GlobalBanner>
    with TickerProviderStateMixin {

  // Separate controllers for slide-in and slide-out
  late AnimationController _inCtrl;
  late AnimationController _outCtrl;
  late Animation<Offset>   _inSlide;
  late Animation<Offset>   _outSlide;

  bool _slidingOut = false;
  bool _done       = false;

  @override
  void initState() {
    super.initState();

    // Slide IN: right → centre (600ms, ease out)
    _inCtrl = AnimationController(
      vsync:    this,
      duration: const Duration(milliseconds: 600),
    );
    _inSlide = Tween<Offset>(
      begin: const Offset(1.5, 0),
      end:   Offset.zero,
    ).animate(CurvedAnimation(parent: _inCtrl, curve: Curves.easeOutCubic));

    // Slide OUT: centre → left (700ms, ease in)
    _outCtrl = AnimationController(
      vsync:    this,
      duration: const Duration(milliseconds: 700),
    );
    _outSlide = Tween<Offset>(
      begin: Offset.zero,
      end:   const Offset(-1.5, 0),
    ).animate(CurvedAnimation(parent: _outCtrl, curve: Curves.easeInCubic));

    _startSequence();
  }

  Future<void> _startSequence() async {
    // 1. Slide in from right
    await _inCtrl.forward();
    if (!mounted) return;

    // 2. Pause 1.5 seconds at centre
    await Future.delayed(const Duration(milliseconds: 1500));
    if (!mounted) return;

    // 3. Slide out to left
    setState(() => _slidingOut = true);
    await _outCtrl.forward();
    if (!mounted) return;

    // 4. Done
    if (!_done) {
      _done = true;
      widget.onDone();
    }
  }

  @override
  void dispose() {
    _inCtrl.dispose();
    _outCtrl.dispose();
    super.dispose();
  }

  bool get _isGift => widget.data.type == 'gift';

  String _fmtAmount(int n) {
    if (n >= 1000000) return '${(n / 1000000).toStringAsFixed(1)}M';
    if (n >= 1000)    return '${(n / 1000).toStringAsFixed(1)}K';
    return '$n';
  }

  @override
  Widget build(BuildContext context) {
    final screenW = MediaQuery.of(context).size.width;
    final topPad  = MediaQuery.of(context).padding.top;
    final w       = screenW * 0.70;

    // Use slide-out animation once sliding out, otherwise slide-in
    final animation = _slidingOut ? _outSlide : _inSlide;

    return Positioned(
      top:   topPad + 10,
      left:  (screenW - w) / 2,
      width: w,
      child: SlideTransition(
        position: animation,
        child: Material(
          color: Colors.transparent,
          child: Container(
            height: 64,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(32),
              boxShadow: [
                BoxShadow(
                  color:      Colors.black.withOpacity(0.5),
                  blurRadius: 16,
                  offset:     const Offset(0, 4),
                ),
              ],
              image: DecorationImage(
                image: AssetImage(
                  _isGift
                      ? 'assets/images/notify_bg_gift.png'
                      : 'assets/images/notify_bg_game.png',
                ),
                fit:     BoxFit.cover,
                onError: (_, __) {},
              ),
            ),
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(32),
                gradient: LinearGradient(
                  colors: _isGift
                      ? [
                          const Color(0xFFE91E8C).withOpacity(0.85),
                          const Color(0xFF9B59B6).withOpacity(0.85),
                        ]
                      : [
                          const Color(0xFFFFD700).withOpacity(0.85),
                          const Color(0xFFE67E22).withOpacity(0.85),
                        ],
                  begin: Alignment.centerLeft,
                  end:   Alignment.centerRight,
                ),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: _isGift ? _buildGiftContent() : _buildGameContent(),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildGiftContent() {
    final d = widget.data;
    return Row(children: [
      _Avatar(url: d.senderAvatar),
      const SizedBox(width: 6),
      Expanded(child: Column(
        mainAxisAlignment:  MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Flexible(child: Text(d.senderName,
                style: const TextStyle(color: Colors.white,
                    fontSize: 11, fontWeight: FontWeight.bold),
                maxLines: 1, overflow: TextOverflow.ellipsis)),
            const Text(' → ',
                style: TextStyle(color: Colors.white70, fontSize: 10)),
            Flexible(child: Text(d.hostName ?? '',
                style: const TextStyle(color: Colors.white,
                    fontSize: 11, fontWeight: FontWeight.bold),
                maxLines: 1, overflow: TextOverflow.ellipsis)),
          ]),
          Text('🎁 ${d.giftName ?? ''} · 🪙 ${_fmtAmount(d.amount)}',
              style: const TextStyle(color: Colors.white70, fontSize: 10),
              maxLines: 1, overflow: TextOverflow.ellipsis),
        ],
      )),
      const SizedBox(width: 6),
      if (d.giftThumbnail != null && d.giftThumbnail!.isNotEmpty)
        CachedNetworkImage(
          imageUrl:    d.giftThumbnail!,
          width: 36,   height: 36,
          fit:         BoxFit.contain,
          errorWidget: (_, __, ___) => const SizedBox.shrink(),
        ),
      const SizedBox(width: 4),
      _Avatar(url: d.hostAvatar ?? ''),
    ]);
  }

  Widget _buildGameContent() {
    final d = widget.data;
    return Row(children: [
      _Avatar(url: d.senderAvatar),
      const SizedBox(width: 8),
      Expanded(child: Column(
        mainAxisAlignment:  MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(d.senderName,
              style: const TextStyle(color: Colors.white,
                  fontSize: 12, fontWeight: FontWeight.bold),
              maxLines: 1, overflow: TextOverflow.ellipsis),
          Text('🎰 Won 🪙 ${_fmtAmount(d.amount)} in ${d.gameName ?? 'Game'}',
              style: const TextStyle(color: Colors.white, fontSize: 10),
              maxLines: 1, overflow: TextOverflow.ellipsis),
        ],
      )),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color:        Colors.white.withOpacity(0.2),
          borderRadius: BorderRadius.circular(12),
          border:       Border.all(color: Colors.white30),
        ),
        child: Text('🪙 ${_fmtAmount(d.amount)}',
            style: const TextStyle(
                color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
      ),
    ]);
  }
}

// ── Avatar helper ─────────────────────────────────────────────────────────────

class _Avatar extends StatelessWidget {
  final String url;
  const _Avatar({required this.url});

  @override
  Widget build(BuildContext context) => Container(
    width: 38, height: 38,
    decoration: BoxDecoration(
      shape:  BoxShape.circle,
      border: Border.all(color: Colors.white, width: 1.5),
    ),
    child: ClipOval(
      child: url.isNotEmpty
          ? CachedNetworkImage(
              imageUrl:    url,
              fit:         BoxFit.cover,
              errorWidget: (_, __, ___) => _placeholder(),
            )
          : _placeholder(),
    ),
  );

  Widget _placeholder() => Container(
    color: const Color(0xFF2D1B4E),
    child: const Icon(Icons.person, color: Colors.white54, size: 20),
  );
}