import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../bloc/live_room_bloc.dart';
import '../../../core/services/realtime_service.dart';

/// Floating overlay shown at the top-right when this user receives a PK invite
/// while they are inside a live room. Has a 30s countdown.
class PkInviteOverlay extends StatefulWidget {
  final String pkSessionId;
  final String challengerName;
  final String? challengerAvatar;
  final String challengerRoomId;
  final VoidCallback onDismiss;

  const PkInviteOverlay({
    super.key,
    required this.pkSessionId,
    required this.challengerName,
    this.challengerAvatar,
    required this.challengerRoomId,
    required this.onDismiss,
  });

  @override
  State<PkInviteOverlay> createState() => _PkInviteOverlayState();
}

class _PkInviteOverlayState extends State<PkInviteOverlay>
    with SingleTickerProviderStateMixin {
  late AnimationController _anim;
  late Animation<Offset>   _slide;
  Timer? _countdown;
  int    _remaining = 30;

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 400));
    _slide = Tween<Offset>(
      begin: const Offset(1.2, 0),
      end:   Offset.zero,
    ).animate(CurvedAnimation(parent: _anim, curve: Curves.easeOutCubic));
    _anim.forward();

    _countdown = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() => _remaining--);
      if (_remaining <= 0) _dismiss();
    });
  }

  @override
  void dispose() {
    _anim.dispose();
    _countdown?.cancel();
    super.dispose();
  }

  void _dismiss() {
    _countdown?.cancel();
    _anim.reverse().then((_) => widget.onDismiss());
  }

  void _accept() {
    _countdown?.cancel();
    context.read<LiveRoomBloc>().realtime.respondPk(widget.pkSessionId, true);
    _dismiss();
  }

  void _decline() {
    context.read<LiveRoomBloc>().realtime.respondPk(widget.pkSessionId, false);
    _dismiss();
  }

  @override
  Widget build(BuildContext context) {
    return Positioned(
      top:   MediaQuery.of(context).padding.top + 70,
      right: 8,
      child: SlideTransition(
        position: _slide,
        child: Container(
          width:      220,
          padding:    const EdgeInsets.all(12),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF1A0A2E), Color(0xFF2D1B4E)],
            ),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE74C3C), width: 1.5),
            boxShadow: [
              BoxShadow(
                color:      Colors.black.withOpacity(0.5),
                blurRadius: 12,
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize:       MainAxisSize.min,
            children: [
              // Header
              Row(
                children: [
                  const Icon(Icons.sports_kabaddi,
                      color: Color(0xFFE74C3C), size: 16),
                  const SizedBox(width: 6),
                  const Text('PK Challenge!',
                      style: TextStyle(
                        color:      Color(0xFFE74C3C),
                        fontSize:   12,
                        fontWeight: FontWeight.bold,
                      )),
                  const Spacer(),
                  // Countdown
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color:        Colors.black38,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '${_remaining}s',
                      style: TextStyle(
                        color: _remaining <= 10
                            ? const Color(0xFFE74C3C)
                            : Colors.white60,
                        fontSize: 11,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  GestureDetector(
                    onTap: _dismiss,
                    child: const Icon(Icons.close,
                        color: Colors.white38, size: 14),
                  ),
                ],
              ),
              const SizedBox(height: 8),

              // Challenger info
              Row(
                children: [
                  CircleAvatar(
                    radius: 18,
                    backgroundImage: widget.challengerAvatar != null
                        ? CachedNetworkImageProvider(
                            widget.challengerAvatar!)
                        : null,
                    backgroundColor: const Color(0xFF6C3483),
                    child: widget.challengerAvatar == null
                        ? const Icon(Icons.person,
                            color: Colors.white, size: 16)
                        : null,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(widget.challengerName,
                            style: const TextStyle(
                              color:      Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize:   13,
                            ),
                            overflow: TextOverflow.ellipsis),
                        const Text('wants to PK battle',
                            style: TextStyle(
                                color: Colors.white54, fontSize: 11)),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              // Action buttons
              Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      onTap: _decline,
                      child: Container(
                        padding:    const EdgeInsets.symmetric(vertical: 7),
                        decoration: BoxDecoration(
                          color:        Colors.white10,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.white24),
                        ),
                        child: const Center(
                          child: Text('Decline',
                              style: TextStyle(
                                  color: Colors.white54, fontSize: 12)),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: GestureDetector(
                      onTap: _accept,
                      child: Container(
                        padding:    const EdgeInsets.symmetric(vertical: 7),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [
                              Color(0xFFE74C3C),
                              Color(0xFF9B59B6),
                            ],
                          ),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Center(
                          child: Text('Accept ⚔',
                              style: TextStyle(
                                color:      Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize:   12,
                              )),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
