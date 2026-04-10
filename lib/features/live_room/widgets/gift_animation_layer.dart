import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svga/flutter_svga.dart';

import '../../../core/models/gift_animation.dart';

/// Plays an SVGA gift animation full-screen.
/// Uses flutter_svga which has built-in caching automatically.
class GiftAnimationLayer extends StatefulWidget {
  final GiftAnimation gift;
  final VoidCallback  onComplete;

  const GiftAnimationLayer({
    super.key,
    required this.gift,
    required this.onComplete,
  });

  @override
  State<GiftAnimationLayer> createState() => _GiftAnimationLayerState();
}

class _GiftAnimationLayerState extends State<GiftAnimationLayer>
    with SingleTickerProviderStateMixin {
  SVGAAnimationController? _ctrl;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _ctrl = SVGAAnimationController(vsync: this);
    _loadSvga();
  }

  Future<void> _loadSvga() async {
    if (widget.gift.svgaUrl.isEmpty) {
      widget.onComplete();
      return;
    }

    try {
      // decodeFromURL is a simple await — no callbacks, no SVGAVideoEntity
      // flutter_svga caches automatically (no manual caching needed)
      final videoItem =
          await SVGAParser.shared.decodeFromURL(widget.gift.svgaUrl);

      if (!mounted) return;

      _ctrl!.videoItem = videoItem;

      // Play once then call onComplete
      _ctrl!.forward().whenComplete(() {
        if (mounted) widget.onComplete();
      });

      setState(() => _loaded = true);
    } catch (_) {
      // If SVGA fails, show the banner for 3 seconds then complete
      if (mounted) {
        setState(() => _loaded = true);
        Future.delayed(const Duration(seconds: 3), () {
          if (mounted) widget.onComplete();
        });
      }
    }
  }

  @override
  void dispose() {
    _ctrl?.videoItem = null;
    _ctrl?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Stack(
        fit: StackFit.expand,
        children: [
          // SVGA animation
          if (_loaded && _ctrl?.videoItem != null)
            Positioned(
              bottom: 160,
              left:   0,
              right:  0,
              height: 300,
              child:  SVGAImage(_ctrl!),
            ),

          // Sender banner — always show when loaded
          if (_loaded)
            Positioned(
              bottom: 140,
              left:   16,
              child:  _GiftBanner(gift: widget.gift),
            ),
        ],
      ),
    );
  }
}

// ── Sender banner ──────────────────────────────────────────────────────────────

class _GiftBanner extends StatefulWidget {
  final GiftAnimation gift;
  const _GiftBanner({required this.gift});

  @override
  State<_GiftBanner> createState() => _GiftBannerState();
}

class _GiftBannerState extends State<_GiftBanner>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<Offset>   _slide;
  late Animation<double>   _fade;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 400));
    _slide = Tween<Offset>(
      begin: const Offset(-1.0, 0),
      end:   Offset.zero,
    ).animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeOutCubic));
    _fade = CurvedAnimation(parent: _ctrl, curve: Curves.easeIn);
    _ctrl.forward();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SlideTransition(
      position: _slide,
      child: FadeTransition(
        opacity: _fade,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [Colors.black87, Colors.black.withOpacity(0.3)],
            ),
            borderRadius: BorderRadius.circular(30),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Sender avatar
              CircleAvatar(
                radius: 18,
                backgroundImage: widget.gift.senderAvatar.isNotEmpty
                    ? NetworkImage(widget.gift.senderAvatar)
                    : null,
                backgroundColor: const Color(0xFF2D1B4E),
                child: widget.gift.senderAvatar.isEmpty
                    ? Text(
                        widget.gift.senderName.isNotEmpty
                            ? widget.gift.senderName[0].toUpperCase()
                            : '?',
                        style: const TextStyle(color: Colors.white),
                      )
                    : null,
              ),
              const SizedBox(width: 8),

              // Name + gift label
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    widget.gift.senderName,
                    style: const TextStyle(
                      color:      Colors.white,
                      fontSize:   12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    'sent ${widget.gift.giftName}',
                    style: TextStyle(
                        color:   Colors.white.withOpacity(0.7),
                        fontSize: 11),
                  ),
                ],
              ),
              const SizedBox(width: 8),

              // Gift thumbnail
              if (widget.gift.giftThumbnail.isNotEmpty)
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: CachedNetworkImage(
                    imageUrl:    widget.gift.giftThumbnail,
                    width:       36,
                    height:      36,
                    fit:         BoxFit.cover,
                    errorWidget: (_, __, ___) => const Icon(
                      Icons.card_giftcard,
                      color: Color(0xFFFFD700),
                      size:  28,
                    ),
                  ),
                ),

              // Quantity badge
              if (widget.gift.quantity > 1) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                        colors: [Color(0xFFFFD700), Color(0xFFFFA500)]),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '×${widget.gift.quantity}',
                    style: const TextStyle(
                      color:      Colors.black,
                      fontWeight: FontWeight.w400,
                      fontSize:   13,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
