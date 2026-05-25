import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/api/room_api.dart';
import '../../../core/di/injection.dart';
import '../../../core/models/live_room.dart';
import '../bloc/live_room_bloc.dart';
import 'live_room_screen.dart';

class LiveRoomFeedScreen extends StatefulWidget {
  final String         initialRoomId;
  final List<LiveRoom> preloadedRooms;

  const LiveRoomFeedScreen({
    super.key,
    required this.initialRoomId,
    required this.preloadedRooms,
  });

  @override
  State<LiveRoomFeedScreen> createState() => _LiveRoomFeedScreenState();
}

class _LiveRoomFeedScreenState extends State<LiveRoomFeedScreen> {
  final _api         = getIt<RoomApi>();
  late PageController _pageCtrl;

  List<LiveRoom> _rooms   = [];
  int  _current           = 0;
  bool _loadMore          = false;
  bool _hasMore           = true;
  int  _page              = 1;
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _rooms = widget.preloadedRooms.where((r) => r.type == 'video').toList();
    final idx = _rooms.indexWhere((r) => r.id == widget.initialRoomId);
    _current = idx >= 0 ? idx : 0;

    if (idx < 0) {
      final initial = widget.preloadedRooms.firstWhere(
        (r) => r.id == widget.initialRoomId,
        orElse: () => LiveRoom(
          id: widget.initialRoomId, title: '',
          type: 'video', status: 'live', viewerCount: 0),
      );
      _rooms.insert(0, initial);
      _current = 0;
    }

    _pageCtrl = PageController(initialPage: _current);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _precache(_current);
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _pageCtrl.dispose();
    super.dispose();
  }

  void _onPageChanged(int index) {
    _precache(index);
    if (index >= _rooms.length - 3) _fetchMore();
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      if (mounted) setState(() => _current = index);
    });
  }

  Future<void> _fetchMore() async {
    if (_loadMore || !_hasMore) return;
    setState(() => _loadMore = true);
    try {
      final result = await _api.getRooms(page: ++_page, type: 'video');
      if (mounted) setState(() {
        _rooms.addAll(result.data);
        _hasMore  = result.hasMore;
        _loadMore = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loadMore = false);
    }
  }

  void _precache(int index) {
    for (final i in [index - 1, index, index + 1]) {
      if (i < 0 || i >= _rooms.length) continue;
      final url = _rooms[i].thumbnailUrl;
      if (url != null && url.isNotEmpty) {
        precacheImage(NetworkImage(url), context);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_rooms.isEmpty) {
      return const Scaffold(
        backgroundColor: Colors.black,
        body: Center(child: CircularProgressIndicator(color: Color(0xFFFFD700))),
      );
    }

    return Scaffold(
      backgroundColor: Colors.black,
      body: PageView.builder(
        controller:      _pageCtrl,
        scrollDirection: Axis.vertical,
        onPageChanged:   _onPageChanged,
        itemCount:       _rooms.length + (_hasMore ? 1 : 0),
        itemBuilder:     (_, index) {
          if (index == _rooms.length) {
            return const Center(
              child: CircularProgressIndicator(
                  color: Color(0xFFFFD700), strokeWidth: 2));
          }
          final room = _rooms[index];
          return BlocProvider(
            key:    ValueKey(room.id),
            create: (_) => getIt<LiveRoomBloc>(),
            child:  _FeedRoomPage(
              room:     room,
              isActive: index == _current,
            ),
          );
        },
      ),
    );
  }
}

// ── Feed room page ─────────────────────────────────────────────────────────

class _FeedRoomPage extends StatefulWidget {
  final LiveRoom room;
  final bool     isActive;

  const _FeedRoomPage({
    super.key,
    required this.room,
    required this.isActive,
  });

  @override
  State<_FeedRoomPage> createState() => _FeedRoomPageState();
}

class _FeedRoomPageState extends State<_FeedRoomPage> {
  bool _joined = false;

  @override
  void initState() {
    super.initState();
    if (widget.isActive) _join();
  }

  @override
  void didUpdateWidget(_FeedRoomPage old) {
    super.didUpdateWidget(old);
    if (widget.isActive && !old.isActive && !_joined) {
      _join();
    } else if (!widget.isActive && old.isActive && _joined) {
      _leave();
    }
  }

  void _join() {
    _joined = true;
    context.read<LiveRoomBloc>().add(JoinRoomEvent(
      widget.room.id,
      false,
    ));
  }

  void _leave() {
    _joined = false;
    context.read<LiveRoomBloc>().add(LeaveRoomEvent(widget.room.id));
  }

  @override
  void dispose() {
    if (_joined) {
      context.read<LiveRoomBloc>().add(LeaveRoomEvent(widget.room.id));
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LiveRoomScreen(
      roomId:           widget.room.id,
      isHost:           false,
      feedMode:         true,
      hostThumbnailUrl: widget.room.thumbnailUrl,
    );
  }
}