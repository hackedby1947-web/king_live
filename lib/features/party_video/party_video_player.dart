import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:video_player/video_player.dart';

import '../live_room/bloc/live_room_bloc.dart';

/// Synced video player for party rooms.
/// Host controls play/pause/seek — all events broadcast via WS.
/// Viewers receive events and their player syncs automatically.
class PartyVideoPlayer extends StatefulWidget {
  final String       videoUrl;
  final double       initialPosition;
  final bool         initiallyPlaying;
  final bool         isHost;
  final Offset       offset;
  final ValueChanged<Offset> onDrag;
  final VoidCallback onClose;

  const PartyVideoPlayer({
    super.key,
    required this.videoUrl,
    required this.initialPosition,
    required this.initiallyPlaying,
    required this.isHost,
    required this.offset,
    required this.onDrag,
    required this.onClose,
  });

  @override
  State<PartyVideoPlayer> createState() => _PartyVideoPlayerState();
}

class _PartyVideoPlayerState extends State<PartyVideoPlayer> {
  VideoPlayerController? _ctrl;
  bool   _initialized = false;
  bool   _showControls = true;
  Timer? _hideTimer;
  Timer? _positionTimer; // host: broadcasts position every 3s

  // Resizable box dimensions
  double _w = 240;
  double _h = 155;
  static const double _minW = 140, _minH = 90, _maxW = 420, _maxH = 300;

  @override
  void initState() {
    super.initState();
    _initPlayer();
  }

  Future<void> _initPlayer() async {
    _ctrl = VideoPlayerController.networkUrl(Uri.parse(widget.videoUrl));
    await _ctrl!.initialize();
    await _ctrl!.seekTo(Duration(milliseconds: (widget.initialPosition * 1000).toInt()));
    if (widget.initiallyPlaying) await _ctrl!.play();
    _ctrl!.addListener(_onVideoEvent);

    // Host broadcasts position every 3 seconds
    if (widget.isHost) {
      _positionTimer = Timer.periodic(const Duration(seconds: 3), (_) {
        final pos = _ctrl?.value.position.inMilliseconds ?? 0;
        if (!mounted) return;
        context.read<LiveRoomBloc>().add(
          VideoPositionUpdateEvent(pos / 1000),
        );
      });
    }

    if (mounted) setState(() => _initialized = true);
  }

  void _onVideoEvent() {
    if (!mounted) return;
    // Sync state to bloc
    final pos = _ctrl!.value.position.inMilliseconds / 1000;
    context.read<LiveRoomBloc>().add(VideoPositionUpdateEvent(pos));
  }

  @override
  void didUpdateWidget(PartyVideoPlayer old) {
    super.didUpdateWidget(old);

    // If URL changed — reinit
    if (old.videoUrl != widget.videoUrl) {
      _ctrl?.dispose();
      _initialized = false;
      _initPlayer();
      return;
    }

    // Sync play/pause from bloc state (viewer receives WS events)
    if (!widget.isHost && _ctrl != null && _initialized) {
      final isPlaying = _ctrl!.value.isPlaying;
      if (widget.initiallyPlaying && !isPlaying) {
        _ctrl!.play();
      } else if (!widget.initiallyPlaying && isPlaying) {
        _ctrl!.pause();
      }

      // Sync position if drift > 3 seconds
      final currentPos = _ctrl!.value.position.inSeconds.toDouble();
      final drift = (currentPos - widget.initialPosition).abs();
      if (drift > 3) {
        _ctrl!.seekTo(Duration(
          milliseconds: (widget.initialPosition * 1000).toInt(),
        ));
      }
    }
  }

  @override
  void dispose() {
    _ctrl?.removeListener(_onVideoEvent);
    _ctrl?.dispose();
    _hideTimer?.cancel();
    _positionTimer?.cancel();
    super.dispose();
  }

  void _toggleControls() {
    setState(() => _showControls = !_showControls);
    if (_showControls) _scheduleHide();
  }

  void _scheduleHide() {
    _hideTimer?.cancel();
    _hideTimer = Timer(const Duration(seconds: 3), () {
      if (mounted) setState(() => _showControls = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;

    return Positioned(
      left: widget.offset.dx,
      top:  widget.offset.dy,
      child: SizedBox(
        width: _w, height: _h,
        child: Stack(clipBehavior: Clip.none, children: [

          // ── Main draggable video box ──────────────────────────────────
          GestureDetector(
            onPanUpdate: (d) => widget.onDrag(Offset(
              (widget.offset.dx + d.delta.dx).clamp(0, size.width  - _w),
              (widget.offset.dy + d.delta.dy).clamp(0, size.height - _h),
            )),
            onTap: _toggleControls,
            child: Container(
              width:  _w,
              height: _h,
          decoration: BoxDecoration(
            color:        Colors.black,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: const Color(0xFF9B59B6),
              width: 1.5,
            ),
            boxShadow: [
              BoxShadow(
                color:      Colors.black.withOpacity(0.6),
                blurRadius: 16,
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(11),
            child: Stack(
              children: [
                // Video
                if (_initialized && _ctrl != null)
                  SizedBox.expand(
                    child: FittedBox(
                      fit:   BoxFit.contain,
                      child: SizedBox(
                        width:  _ctrl!.value.size.width,
                        height: _ctrl!.value.size.height,
                        child:  VideoPlayer(_ctrl!),
                      ),
                    ),
                  )
                else
                  const Center(child: CircularProgressIndicator(
                      color: Color(0xFF9B59B6))),

                // Controls overlay
                if (_showControls) ...[
                  // Top bar — drag + close
                  Positioned(
                    top: 0, left: 0, right: 0,
                    child: Container(
                      height: 28,
                      color:  Colors.black.withOpacity(0.7),
                      child:  Row(children: [
                        const SizedBox(width: 8),
                        const Icon(Icons.drag_indicator,
                            color: Colors.white38, size: 14),
                        const Spacer(),
                        if (widget.isHost)
                          GestureDetector(
                            onTap: () => context.read<LiveRoomBloc>()
                                .add(StopPartyVideoEvent()),
                            child: const Padding(
                              padding: EdgeInsets.all(4),
                              child: Icon(Icons.stop_circle_outlined,
                                  color: Color(0xFFE74C3C), size: 16),
                            ),
                          ),
                        GestureDetector(
                          onTap: widget.onClose,
                          child: const Padding(
                            padding: EdgeInsets.all(4),
                            child: Icon(Icons.close,
                                color: Colors.white54, size: 14),
                          ),
                        ),
                        const SizedBox(width: 4),
                      ]),
                    ),
                  ),

                  // Bottom controls (host only)
                  if (widget.isHost && _initialized && _ctrl != null)
                    Positioned(
                      bottom: 0, left: 0, right: 0,
                      child: Container(
                        color: Colors.black.withOpacity(0.7),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 4),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            // Progress bar
                            ValueListenableBuilder(
                              valueListenable: _ctrl!,
                              builder: (_, val, __) {
                                final total = val.duration.inMilliseconds;
                                final pos   = val.position.inMilliseconds;
                                return SliderTheme(
                                  data: SliderTheme.of(context).copyWith(
                                    trackHeight:      2,
                                    thumbShape:       const RoundSliderThumbShape(
                                        enabledThumbRadius: 5),
                                    overlayShape:     const RoundSliderOverlayShape(
                                        overlayRadius: 8),
                                    activeTrackColor: const Color(0xFF9B59B6),
                                    thumbColor:       const Color(0xFF9B59B6),
                                    inactiveTrackColor: Colors.white24,
                                  ),
                                  child: Slider(
                                    value:  total > 0 ? pos / total : 0,
                                    onChanged: (v) {
                                      final seek = v * total / 1000;
                                      _ctrl!.seekTo(Duration(
                                          milliseconds: (seek * 1000).toInt()));
                                      context.read<LiveRoomBloc>()
                                          .add(SeekPartyVideoEvent(seek));
                                    },
                                  ),
                                );
                              },
                            ),

                            // Play/pause + time
                            Row(children: [
                              GestureDetector(
                                onTap: () {
                                  if (_ctrl!.value.isPlaying) {
                                    _ctrl!.pause();
                                    context.read<LiveRoomBloc>()
                                        .add(PausePartyVideoEvent());
                                  } else {
                                    _ctrl!.play();
                                    context.read<LiveRoomBloc>()
                                        .add(ResumePartyVideoEvent());
                                  }
                                },
                                child: ValueListenableBuilder(
                                  valueListenable: _ctrl!,
                                  builder: (_, val, __) => Icon(
                                    val.isPlaying
                                        ? Icons.pause
                                        : Icons.play_arrow,
                                    color: Colors.white, size: 20,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              ValueListenableBuilder(
                                valueListenable: _ctrl!,
                                builder: (_, val, __) {
                                  String fmt(Duration d) =>
                                      '${d.inMinutes.toString().padLeft(2,'0')}:'
                                      '${(d.inSeconds % 60).toString().padLeft(2,'0')}';
                                  return Text(
                                    '${fmt(val.position)} / ${fmt(val.duration)}',
                                    style: const TextStyle(
                                        color: Colors.white54, fontSize: 9),
                                  );
                                },
                              ),
                            ]),
                          ],
                        ),
                      ),
                    ),
                ],
              ],
            ),
          ),
        ),
          ),

          // ── Bottom-right corner resize handle ─────────────────────────
          Positioned(
            right: -6, bottom: -6,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onPanUpdate: (d) {
                setState(() {
                  _w = (_w + d.delta.dx).clamp(_minW, _maxW);
                  _h = (_h + d.delta.dy).clamp(_minH, _maxH);
                });
              },
              child: Container(
                width: 22, height: 22,
                decoration: BoxDecoration(
                  color: const Color(0xFF9B59B6),
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(color: Colors.black.withOpacity(0.4),
                        blurRadius: 4),
                  ],
                ),
                child: const Icon(Icons.open_in_full,
                    color: Colors.white, size: 12),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}