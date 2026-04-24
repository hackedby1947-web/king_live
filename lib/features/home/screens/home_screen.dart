import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:king_live/features/home/widgets/home_banner_slider.dart';
//import 'widgets/home_banner_slider.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:shimmer/shimmer.dart';

import '../../../core/models/live_room.dart';
import '../../../core/services/realtime_service.dart';
import '../../chat/bloc/chat_bloc.dart';
import '../../chat/api/chat_api.dart';
import '../../../core/di/injection.dart';
import '../bloc/home_bloc.dart';
import '../../auth/bloc/auth_bloc.dart';
import '../../notifications/bloc/notification_bloc.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabs;
  final _scroll = ScrollController();

  static const _tabTypes = ['', 'video', 'audio', 'pk'];

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 4, vsync: this);
    _tabs.addListener(_onTabChange);
    _scroll.addListener(_onScroll);
    context.read<HomeBloc>().add(LoadHomeEvent());
    WakelockPlus.enable();
  }

  void _onTabChange() {
    if (_tabs.indexIsChanging) {
      context.read<HomeBloc>().add(
            FilterRoomsEvent(type: _tabTypes[_tabs.index]),
          );
    }
  }

  void _showSearch(BuildContext context) {
    showModalBottomSheet(
      context:            context,
      backgroundColor:    const Color(0xFF1A0A2E),
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => BlocProvider.value(
        value: context.read<HomeBloc>(),
        child: const _SearchSheet(),
      ),
    );
  }

  void _onScroll() {
    if (_scroll.position.pixels >=
        _scroll.position.maxScrollExtent - 300) {
      context.read<HomeBloc>().add(LoadMoreRoomsEvent());
    }
  }

  @override
  void dispose() {
    _tabs.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvoked: (didPop) async {
        if (didPop) return;
        final shouldQuit = await showDialog<bool>(
          context: context,
          builder: (_) => AlertDialog(
            backgroundColor: const Color(0xFF1A0A2E),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: const BorderSide(color: Color(0xFF2D1B4E))),
            title: const Text('Exit App?',
                style: TextStyle(color: Colors.white)),
            content: const Text('Do you want to quit King Live?',
                style: TextStyle(color: Colors.white60)),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel',
                    style: TextStyle(color: Colors.white54)),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(context, true),
                style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFE74C3C)),
                child: const Text('Quit'),
              ),
            ],
          ),
        );
        if (shouldQuit == true && context.mounted) {
          SystemNavigator.pop();
        }
      },
      child: Scaffold(
      backgroundColor: const Color(0xFF0F0A1A),
      body: NestedScrollView(
        headerSliverBuilder: (_, __) => [
          _AppBar(tabController: _tabs),
        ],
        body: TabBarView(
          controller: _tabs,
          children: List.generate(
            4,
            (_) => _RoomGrid(scrollController: _scroll),
          ),
        ),
      ),
      bottomNavigationBar: _BottomNav(),
      floatingActionButton: _GoLiveBtn(),
      floatingActionButtonLocation:
          FloatingActionButtonLocation.centerDocked,
    ),
    );
  }
}

// ── App bar ───────────────────────────────────────────────────────────────────

class _AppBar extends StatelessWidget {
  final TabController tabController;
  const _AppBar({required this.tabController});

  @override
  Widget build(BuildContext context) {
    return SliverAppBar(
      floating:       true,
      pinned:         true,
      expandedHeight: 110,
      backgroundColor: const Color(0xFF0F0A1A),
      flexibleSpace: FlexibleSpaceBar(
        background: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin:  Alignment.topCenter,
              end:    Alignment.bottomCenter,
              colors: [Color(0xFF1A0A2E), Color(0xFF0F0A1A)],
            ),
          ),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  ShaderMask(
                    shaderCallback: (b) => const LinearGradient(
                      colors: [Color(0xFFFFD700), Color(0xFFFFA500)],
                    ).createShader(b),
                    child: const Text(
                      '👑 KING LIVE',
                      style: TextStyle(
                        fontSize:    20,
                        fontWeight:  FontWeight.w900,
                        letterSpacing: 2,
                        color:       Colors.white,
                      ),
                    ),
                  ),
                  const Spacer(),
                  // Notification bell with badge
                  BlocBuilder<NotificationBloc, NotificationState>(
                    builder: (ctx, notifState) => Stack(
                      clipBehavior: Clip.none,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.notifications_outlined,
                              color: Colors.white70),
                          onPressed: () => ctx.push('/notifications'),
                        ),
                        if (notifState.unreadCount > 0)
                          Positioned(
                            right: 6,
                            top:   6,
                            child: Container(
                              padding: const EdgeInsets.all(3),
                              decoration: const BoxDecoration(
                                color: Color(0xFFE74C3C),
                                shape: BoxShape.circle,
                              ),
                              constraints: const BoxConstraints(
                                  minWidth: 16, minHeight: 16),
                              child: Text(
                                notifState.unreadCount > 99
                                    ? '99+'
                                    : notifState.unreadCount.toString(),
                                style: const TextStyle(
                                  color:      Colors.white,
                                  fontSize:   9,
                                  fontWeight: FontWeight.bold,
                                ),
                                textAlign: TextAlign.center,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  // Leaderboard icon in top bar
                  IconButton(
                    icon: const Icon(Icons.leaderboard_outlined,
                        color: Colors.white70),
                    onPressed: () => context.push('/leaderboard'),
                  ),
                  IconButton(
                    icon: const Icon(Icons.search, color: Colors.white70),
                    onPressed: () => showModalBottomSheet(
                      context:            context,
                      backgroundColor:    const Color(0xFF1A0A2E),
                      isScrollControlled: true,
                      shape: const RoundedRectangleBorder(
                        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
                      ),
                      builder: (_) => BlocProvider.value(
                        value: context.read<HomeBloc>(),
                        child: const _SearchSheet(),
                      ),
                    ),
                  ),
                  GestureDetector(
                    onTap: () => context.push('/profile/me'),
                    child: BlocBuilder<AuthBloc, AuthState>(
                      builder: (_, authState) {
                        final avatarUrl = authState is AuthAuthenticated
                            ? authState.user.avatarUrl
                            : null;
                        return CircleAvatar(
                          radius:          16,
                          backgroundColor: const Color(0xFF6C3483),
                          backgroundImage: avatarUrl != null
                              ? NetworkImage(avatarUrl)
                              : null,
                          child: avatarUrl == null
                              ? const Icon(Icons.person,
                                  size: 18, color: Colors.white)
                              : null,
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      bottom: TabBar(
        controller:           tabController,
        labelColor:           const Color(0xFFFFD700),
        unselectedLabelColor: Colors.white38,
        indicatorColor:       const Color(0xFFFFD700),
        indicatorWeight:      2,
        labelStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
        tabs: const [
          Tab(text: 'For You'),
          Tab(text: '📺 Video'),
          Tab(text: '🎤 Audio'),
          Tab(text: '⚔ PK'),
        ],
      ),
    );
  }
}

// ── Grid ──────────────────────────────────────────────────────────────────────

class _RoomGrid extends StatelessWidget {
  final ScrollController scrollController;
  const _RoomGrid({required this.scrollController});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<HomeBloc, HomeState>(
      builder: (context, state) {
        if (state.isLoading && state.rooms.isEmpty) {
          return _ShimmerGrid();
        }
        return RefreshIndicator(
          color:           const Color(0xFFFFD700),
          backgroundColor: const Color(0xFF1A0A2E),
          onRefresh: () async =>
              context.read<HomeBloc>().add(RefreshHomeEvent()),
          child: CustomScrollView(
            controller: scrollController,
            slivers: [
              // Banner slider
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.only(top: 8, bottom: 4),
                  child: HomeBannerSlider(),
                ),
              ),
              // Room grid
              SliverPadding(
                padding: const EdgeInsets.all(12),
                sliver: SliverGrid(
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount:   2,
                    childAspectRatio: 0.72,
                    crossAxisSpacing: 10,
                    mainAxisSpacing:  10,
                  ),
                  delegate: SliverChildBuilderDelegate(
                    (_, i) {
                      if (i >= state.rooms.length) return _ShimmerCard();
                      final room = state.rooms[i];
                      return _RoomCard(
                        room:  room,
                        onTap: () {
                          // Video rooms open in swipe feed
                          // Audio/party rooms open directly
                          if (room.type == 'video') {
                            final allRooms = context
                                .read<HomeBloc>()
                                .state
                                .rooms;
                            context.push(
                              '/feed/${room.id}',
                              extra: {'rooms': allRooms},
                            );
                          } else {
                            context.push('/live/${room.id}');
                          }
                        },
                      );
                    },
                    childCount: state.rooms.length + (state.hasMore ? 2 : 0),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

// ── Room card ─────────────────────────────────────────────────────────────────

class _RoomCard extends StatelessWidget {
  final LiveRoom room;
  final VoidCallback onTap;
  const _RoomCard({required this.room, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Thumbnail
            room.thumbnailUrl != null
                ? CachedNetworkImage(
                    imageUrl:    room.thumbnailUrl!,
                    fit:         BoxFit.cover,
                    placeholder: (_, __) => Container(
                        color: const Color(0xFF1A1035)),
                    errorWidget: (_, __, ___) => _PlaceholderThumb(),
                  )
                : _PlaceholderThumb(),

            // Gradient
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin:  Alignment.topCenter,
                  end:    Alignment.bottomCenter,
                  colors: [
                    Colors.transparent,
                    Colors.transparent,
                    Colors.black.withOpacity(0.8),
                  ],
                  stops: const [0.0, 0.4, 1.0],
                ),
              ),
            ),

            // LIVE badge
            Positioned(
              top:  8,
              left: 8,
              child: Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 6, vertical: 3),
                decoration: BoxDecoration(
                  color:        const Color(0xFFE74C3C),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.circle, color: Colors.white, size: 6),
                    SizedBox(width: 3),
                    Text(
                      'LIVE',
                      style: TextStyle(
                        color:      Colors.white,
                        fontSize:   9,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Type badge
            Positioned(
              top:   8,
              right: 8,
              child: _TypeBadge(type: room.type),
            ),

            // Viewer count
            Positioned(
              top:  28,
              left: 8,
              child: Row(
                children: [
                  const Icon(Icons.visibility,
                      color: Colors.white60, size: 11),
                  const SizedBox(width: 2),
                  Text(
                    _fmt(room.viewerCount),
                    style: const TextStyle(
                        color: Colors.white70, fontSize: 10),
                  ),
                ],
              ),
            ),

            // Host info
            Positioned(
              bottom: 0,
              left:   0,
              right:  0,
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 13,
                      backgroundImage:
                          room.host?.avatarUrl != null
                              ? CachedNetworkImageProvider(
                                  room.host!.avatarUrl!)
                              : null,
                      backgroundColor: const Color(0xFF2D1B4E),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  room.host?.displayName ?? room.host?.username ?? '',
                                  style: const TextStyle(
                                    color:      Colors.white,
                                    fontSize:   11,
                                    fontWeight: FontWeight.bold,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              if (room.host?.isVerified == true) ...[
                                const SizedBox(width: 2),
                                const Icon(Icons.verified,
                                    color: Color(0xFFFFD700), size: 11),
                              ],
                            ],
                          ),
                          Text(
                            room.title,
                            style: const TextStyle(
                                color: Colors.white60, fontSize: 10),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _fmt(int n) {
    if (n >= 1000) return '${(n / 1000).toStringAsFixed(1)}K';
    return '$n';
  }
}

class _PlaceholderThumb extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Container(
        color: const Color(0xFF1A1035),
        child: const Icon(Icons.live_tv,
            color: Color(0xFF6C3483), size: 40),
      );
}

class _TypeBadge extends StatelessWidget {
  final String type;
  const _TypeBadge({required this.type});

  @override
  Widget build(BuildContext context) {
    final (emoji, color) = switch (type) {
      'video'       => ('📺', const Color(0xFF3498DB)),
      'audio'       => ('🎤', const Color(0xFF9B59B6)),
      'audio_board' => ('🎙', const Color(0xFF1ABC9C)),
      'pk'          => ('⚔', const Color(0xFFE74C3C)),
      _             => ('▶', const Color(0xFF6C3483)),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
      decoration: BoxDecoration(
        color:        color.withOpacity(0.85),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(emoji, style: const TextStyle(fontSize: 10)),
    );
  }
}

// ── Shimmer ───────────────────────────────────────────────────────────────────

class _ShimmerGrid extends StatelessWidget {
  @override
  Widget build(BuildContext context) => GridView.builder(
        padding: const EdgeInsets.all(12),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount:   2,
          childAspectRatio: 0.72,
          crossAxisSpacing: 10,
          mainAxisSpacing:  10,
        ),
        itemCount: 8,
        itemBuilder: (_, __) => _ShimmerCard(),
      );
}

class _ShimmerCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Shimmer.fromColors(
        baseColor:      const Color(0xFF1A1035),
        highlightColor: const Color(0xFF2D1B4E),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Container(color: const Color(0xFF1A1035)),
        ),
      );
}

// ── Go Live ───────────────────────────────────────────────────────────────────

class _GoLiveBtn extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => context.push('/go-live'),
      child: Container(
        width:  64,
        height: 64,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: const LinearGradient(
            begin:  Alignment.topLeft,
            end:    Alignment.bottomRight,
            colors: [Color(0xFFFFD700), Color(0xFFFFA500)],
          ),
          boxShadow: [
            BoxShadow(
              color:       const Color(0xFFFFD700).withOpacity(0.4),
              blurRadius:  16,
              spreadRadius: 4,
            ),
          ],
        ),
        child: const Icon(Icons.videocam, color: Colors.black, size: 28),
      ),
    );
  }
}
class _BottomNav extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color:  Color(0xFF120820),
        border: Border(
            top: BorderSide(color: Color(0xFF2D1B4E), width: 0.5)),
      ),
      child: BottomAppBar(
        color:       Colors.transparent,
        elevation:   0,
        notchMargin: 8,
        shape:       const CircularNotchedRectangle(),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            _NavItem(
              icon:     Icons.home_rounded,
              label:    'Home',
              isActive: true,
              onTap:    () {},
            ),
            _ChatNavItem(),
            const SizedBox(width: 64),
            _NavItem(
              icon:  Icons.explore_outlined,
              label: 'Discover',
              onTap: () => context.push('/discover'),
            ),
            _NavItem(
              icon:  Icons.person_outline,
              label: 'Me',
              onTap: () => context.push('/profile/me'),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Chat nav item with unread badge ──────────────────────────────────────────

class _ChatNavItem extends StatefulWidget {
  @override
  State<_ChatNavItem> createState() => _ChatNavItemState();
}

class _ChatNavItemState extends State<_ChatNavItem> {
  int                  _unread  = 0;
  bool                 _loading = false;
  StreamSubscription?  _wsSub;

  @override
  void initState() {
    super.initState();
    _loadUnread();
    // Listen for DM messages to update badge instantly
    _wsSub = getIt<RealtimeService>().events.listen((event) {
      if (event.type == 'dm.message') _loadUnread();
    });
  }

  @override
  void dispose() {
    _wsSub?.cancel();
    super.dispose();
  }

  Future<void> _loadUnread() async {
    if (_loading) return;
    setState(() => _loading = true);
    try {
      final count = await ChatApi(client: getIt()).getUnreadCount();
      if (mounted) setState(() { _unread = count; _loading = false; });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () async {
        await context.push('/messages');
        _loadUnread(); // refresh badge when returning
      },
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                const Icon(Icons.chat_bubble_outline,
                    color: Colors.white38, size: 24),
                if (_unread > 0)
                  Positioned(
                    right: -4,
                    top:   -4,
                    child: Container(
                      padding: const EdgeInsets.all(3),
                      decoration: const BoxDecoration(
                        color: Color(0xFFE74C3C),
                        shape: BoxShape.circle,
                      ),
                      constraints: const BoxConstraints(
                          minWidth: 16, minHeight: 16),
                      child: Text(
                        _unread > 99 ? '99+' : '$_unread',
                        style: const TextStyle(
                          color:      Colors.white,
                          fontSize:   9,
                          fontWeight: FontWeight.bold,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 2),
            const Text('Chat',
                style: TextStyle(color: Colors.white38, fontSize: 10)),
          ],
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  final IconData icon;
  final String   label;
  final bool     isActive;
  final VoidCallback onTap;

  const _NavItem({
    required this.icon,
    required this.label,
    this.isActive = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap:     onTap,
      behavior:  HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              color: isActive
                  ? const Color(0xFFFFD700)
                  : Colors.white38,
              size: 24,
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                color: isActive
                    ? const Color(0xFFFFD700)
                    : Colors.white38,
                fontSize: 10,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Search Sheet ──────────────────────────────────────────────────────────────

class _SearchSheet extends StatefulWidget {
  const _SearchSheet();

  @override
  State<_SearchSheet> createState() => _SearchSheetState();
}

class _SearchSheetState extends State<_SearchSheet> {
  final _ctrl  = TextEditingController();
  final _debounce = Debouncer(milliseconds: 500);

  @override
  void dispose() {
    _ctrl.dispose();
    _debounce.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.9,
      minChildSize:     0.5,
      maxChildSize:     0.95,
      expand:           false,
      builder: (_, scrollCtrl) => Container(
        decoration: const BoxDecoration(
          color:        Color(0xFF1A0A2E),
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Column(
          children: [
            // Handle
            Container(
              width:  40,
              height: 4,
              margin: const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(
                color:        Colors.white24,
                borderRadius: BorderRadius.circular(2),
              ),
            ),

            // Search bar
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(
                controller: _ctrl,
                autofocus:  true,
                style:      const TextStyle(color: Colors.white),
                onChanged:  (q) => _debounce.run(() {
                  context.read<HomeBloc>().add(SearchRoomsEvent(q));
                }),
                decoration: InputDecoration(
                  hintText:  'Search live streams…',
                  prefixIcon: const Icon(Icons.search,
                      color: Color(0xFF6C3483)),
                  suffixIcon: BlocBuilder<HomeBloc, HomeState>(
                    builder: (_, state) => state.isSearching
                        ? IconButton(
                            icon: const Icon(Icons.close,
                                color: Colors.white38),
                            onPressed: () {
                              _ctrl.clear();
                              context.read<HomeBloc>()
                                  .add(ClearSearchEvent());
                            },
                          )
                        : const SizedBox.shrink(),
                  ),
                  filled:    true,
                  fillColor: Colors.white10,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide:   BorderSide.none,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),

            // Results
            Expanded(
              child: BlocBuilder<HomeBloc, HomeState>(
                builder: (_, state) {
                  if (state.isLoading) {
                    return const Center(
                      child: CircularProgressIndicator(
                          color: Color(0xFFFFD700)),
                    );
                  }

                  if (!state.isSearching) {
                    return const Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.search, color: Colors.white24, size: 64),
                          SizedBox(height: 12),
                          Text('Search for live streams',
                              style: TextStyle(
                                  color: Colors.white38, fontSize: 14)),
                        ],
                      ),
                    );
                  }

                  if (state.rooms.isEmpty) {
                    return Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.live_tv,
                              color: Colors.white24, size: 64),
                          const SizedBox(height: 12),
                          Text(
                            'No streams found for "${state.searchQuery}"',
                            style: const TextStyle(
                                color: Colors.white38, fontSize: 14),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    );
                  }

                  return ListView.builder(
                    controller:  scrollCtrl,
                    padding:     const EdgeInsets.symmetric(horizontal: 16),
                    itemCount:   state.rooms.length,
                    itemBuilder: (_, i) {
                      final room = state.rooms[i];
                      return GestureDetector(
                        onTap: () {
                          Navigator.pop(context);
                          context.push('/live/${room.id}');
                        },
                        child: Container(
                          margin:  const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color:        const Color(0xFF120820),
                            borderRadius: BorderRadius.circular(12),
                            border:       Border.all(
                                color: const Color(0xFF2D1B4E)),
                          ),
                          child: Row(
                            children: [
                              // Thumbnail
                              ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: room.thumbnailUrl != null
                                    ? CachedNetworkImage(
                                        imageUrl: room.thumbnailUrl!,
                                        width:  60,
                                        height: 60,
                                        fit:    BoxFit.cover,
                                        errorWidget: (_, __, ___) =>
                                            _placeholder(),
                                      )
                                    : _placeholder(),
                              ),
                              const SizedBox(width: 12),

                              // Info
                              Expanded(
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.start,
                                  children: [
                                    Text(room.title,
                                        style: const TextStyle(
                                          color:      Colors.white,
                                          fontSize:   14,
                                          fontWeight: FontWeight.bold,
                                        ),
                                        maxLines:  1,
                                        overflow:  TextOverflow.ellipsis),
                                    const SizedBox(height: 3),
                                    Text(
                                      room.host?.displayName ?? room.host?.username ?? '',
                                      style: const TextStyle(
                                          color:   Colors.white54,
                                          fontSize: 12),
                                    ),
                                  ],
                                ),
                              ),

                              // Live badge + viewer count
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color:        const Color(0xFFE74C3C),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: const Text('LIVE',
                                        style: TextStyle(
                                          color:      Colors.white,
                                          fontSize:   9,
                                          fontWeight: FontWeight.bold,
                                        )),
                                  ),
                                  const SizedBox(height: 4),
                                  Row(
                                    children: [
                                      const Icon(Icons.remove_red_eye,
                                          color: Colors.white38, size: 11),
                                      const SizedBox(width: 3),
                                      Text(
                                        '${room.viewerCount}',
                                        style: const TextStyle(
                                            color:   Colors.white38,
                                            fontSize: 11),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _placeholder() => Container(
        width:  60,
        height: 60,
        color: const Color(0xFF1A1035),
        child: const Icon(Icons.live_tv,
            color: Color(0xFF6C3483), size: 28),
      );
}

// ── Debouncer ─────────────────────────────────────────────────────────────────

class Debouncer {
  final int milliseconds;
  Timer? _timer;

  Debouncer({required this.milliseconds});

  void run(VoidCallback action) {
    _timer?.cancel();
    _timer = Timer(Duration(milliseconds: milliseconds), action);
  }

  void dispose() => _timer?.cancel();
}
