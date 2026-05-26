import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svga/flutter_svga.dart';

/// A reusable avatar widget that renders an SVGA frame on top of the avatar.
/// If [frameUrl] is null or empty, shows a plain circular avatar.
/// The frame renders at [size] * 1.6 so it surrounds the avatar.
///
/// Usage:
///   FramedAvatar(avatarUrl: user.avatarUrl, frameUrl: user.frameUrl, size: 48)
///
class FramedAvatar extends StatefulWidget {
  final String? avatarUrl;
  final String? frameUrl;
  final double  size;
  final Widget? badge;   // optional badge (level, live pill etc.)

  const FramedAvatar({
    super.key,
    required this.avatarUrl,
    required this.frameUrl,
    this.size = 48,
    this.badge,
  });

  @override
  State<FramedAvatar> createState() => _FramedAvatarState();
}

class _FramedAvatarState extends State<FramedAvatar>
    with SingleTickerProviderStateMixin {
  SVGAAnimationController? _ctrl;
  bool _frameLoaded = false;

  @override
  void initState() {
    super.initState();
    if (_hasFrame) _loadFrame();
  }

  @override
  void didUpdateWidget(FramedAvatar old) {
    super.didUpdateWidget(old);
    if (old.frameUrl != widget.frameUrl) {
      _ctrl?.dispose();
      _ctrl = null;
      _frameLoaded = false;
      if (_hasFrame) _loadFrame();
    }
  }

  bool get _hasFrame =>
      widget.frameUrl != null && widget.frameUrl!.isNotEmpty;

  Future<void> _loadFrame() async {
    _ctrl = SVGAAnimationController(vsync: this);
    try {
      final item = await SVGAParser.shared.decodeFromURL(widget.frameUrl!);
      if (!mounted) return;
      _ctrl!.videoItem = item;
      _ctrl!.repeat();
      if (mounted) setState(() => _frameLoaded = true);
    } catch (_) {
      // Frame load failed — show avatar without frame
    }
  }

  @override
  void dispose() {
    _ctrl?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final avatarSize  = widget.size;
    final frameSize   = avatarSize * 1.6;
    final frameOffset = (frameSize - avatarSize) / 2;

    return SizedBox(
      width:  _hasFrame ? frameSize : avatarSize,
      height: _hasFrame ? frameSize : avatarSize,
      child: Stack(
        clipBehavior: Clip.none,
        alignment:    Alignment.center,
        children: [
          // ── Avatar ──────────────────────────────────────────────────────
          Positioned(
            top:  _hasFrame ? frameOffset * 0.2 : 0,
            left: _hasFrame ? frameOffset * 0.2 : 0,
            child: CircleAvatar(
              radius: avatarSize / 2,
              backgroundColor: const Color(0xFF2D1B4E),
              backgroundImage: widget.avatarUrl != null &&
                      widget.avatarUrl!.isNotEmpty
                  ? CachedNetworkImageProvider(widget.avatarUrl!)
                  : null,
              child: widget.avatarUrl == null || widget.avatarUrl!.isEmpty
                  ? Icon(Icons.person,
                      size: avatarSize * 0.5, color: Colors.white38)
                  : null,
            ),
          ),

          // ── SVGA Frame ──────────────────────────────────────────────────
          if (_hasFrame && _frameLoaded && _ctrl != null)
            Positioned(
              top: 0, left: 0,
              child: SizedBox(
                width:  frameSize,
                height: frameSize,
                child: SVGAImage(_ctrl!),
              ),
            ),

          // ── Loading placeholder for frame ───────────────────────────────
          if (_hasFrame && !_frameLoaded)
            Positioned(
              top: 0, left: 0,
              child: SizedBox(
                width:  frameSize,
                height: frameSize,
              ),
            ),

          // ── Badge (level, live pill etc.) ───────────────────────────────
          if (widget.badge != null)
            Positioned(
              bottom: 0,
              child: widget.badge!,
            ),
        ],
      ),
    );
  }
}
