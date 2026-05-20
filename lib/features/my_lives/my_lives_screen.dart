import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/api/api_client.dart';
import '../../core/di/injection.dart';

class MyLivesScreen extends StatefulWidget {
  const MyLivesScreen({super.key});
  @override
  State<MyLivesScreen> createState() => _MyLivesScreenState();
}

class _MyLivesScreenState extends State<MyLivesScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabs;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() { _tabs.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0415),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0A0415),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios, color: Colors.white, size: 20),
          onPressed: () => context.pop(),
        ),
        title: const Text('My Lives',
            style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 18)),
        centerTitle: true,
        bottom: TabBar(
          controller: _tabs,
          labelColor:           const Color(0xFFFFD700),
          unselectedLabelColor: Colors.white38,
          indicatorColor:       const Color(0xFFFFD700),
          indicatorSize:        TabBarIndicatorSize.label,
          indicatorWeight:      3,
          labelStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
          tabs: const [
            Tab(text: '📹 Video Lives'),
            Tab(text: '🎤 Audio Lives'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabs,
        children: const [
          _LivesList(type: 'video'),
          _LivesList(type: 'audio'),
        ],
      ),
    );
  }
}

// ── Lives List ────────────────────────────────────────────────────────────────

class _LivesList extends StatefulWidget {
  final String type; // 'video' | 'audio'
  const _LivesList({required this.type});
  @override
  State<_LivesList> createState() => _LivesListState();
}

class _LivesListState extends State<_LivesList>
    with AutomaticKeepAliveClientMixin {
  final _client = getIt<ApiClient>();
  final _scroll = ScrollController();

  List<Map<String, dynamic>> _lives      = [];
  Map<String, dynamic>?      _summary;
  bool  _loading     = true;
  bool  _loadingMore = false;
  bool  _hasMore     = true;
  int   _page        = 1;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _load();
    _scroll.addListener(() {
      if (_scroll.position.pixels >=
              _scroll.position.maxScrollExtent - 200 &&
          !_loadingMore &&
          _hasMore) {
        _loadMore();
      }
    });
  }

  @override
  void dispose() { _scroll.dispose(); super.dispose(); }

  Future<void> _load() async {
    setState(() { _loading = true; _page = 1; _lives = []; _hasMore = true; });
    try {
      final res = await _client.get('/my-lives',
          params: {'type': widget.type, 'page': 1}) as Map<String, dynamic>;
      setState(() {
        _lives   = List<Map<String, dynamic>>.from(res['data'] as List? ?? []);
        _summary = res['summary'] as Map<String, dynamic>?;
        _hasMore = res['has_more'] as bool? ?? _lives.length >= 20;
        _page    = 2;
        _loading = false;
      });
    } catch (_) { setState(() => _loading = false); }
  }

  Future<void> _loadMore() async {
    if (_loadingMore || !_hasMore) return;
    setState(() => _loadingMore = true);
    try {
      final res = await _client.get('/my-lives',
          params: {'type': widget.type, 'page': _page}) as Map<String, dynamic>;
      final data = List<Map<String, dynamic>>.from(res['data'] as List? ?? []);
      setState(() {
        _lives.addAll(data);
        _hasMore = res['has_more'] as bool? ?? data.length >= 20;
        _page++;
        _loadingMore = false;
      });
    } catch (_) { setState(() => _loadingMore = false); }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);

    if (_loading) {
      return const Center(
          child: CircularProgressIndicator(color: Color(0xFFFFD700)));
    }

    return RefreshIndicator(
      onRefresh: _load,
      color: const Color(0xFFFFD700),
      child: CustomScrollView(
        controller: _scroll,
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          // Summary header
          if (_summary != null)
            SliverToBoxAdapter(child: _SummaryCard(summary: _summary!)),

          if (_lives.isEmpty)
            const SliverFillRemaining(
              child: Center(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text('📺', style: TextStyle(fontSize: 48)),
                  SizedBox(height: 12),
                  Text('No lives this month',
                      style: TextStyle(color: Colors.white38, fontSize: 14)),
                ]),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate(
                  (_, i) {
                    if (i == _lives.length) {
                      return const Padding(
                        padding: EdgeInsets.symmetric(vertical: 16),
                        child: Center(child: SizedBox(
                          width: 24, height: 24,
                          child: CircularProgressIndicator(
                              color: Color(0xFFFFD700), strokeWidth: 2),
                        )),
                      );
                    }
                    return _LiveCard(live: _lives[i]);
                  },
                  childCount: _lives.length + (_loadingMore ? 1 : 0),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ── Summary card ──────────────────────────────────────────────────────────────

class _SummaryCard extends StatelessWidget {
  final Map<String, dynamic> summary;
  const _SummaryCard({required this.summary});

  @override
  Widget build(BuildContext context) {
    final totalSessions = summary['total_sessions']  as int? ?? 0;
    final totalMins     = summary['total_minutes']   as int? ?? 0;
    final totalDiamonds = summary['total_diamonds']  as int? ?? 0;
    final h = totalMins ~/ 60;
    final m = totalMins % 60;
    final timeStr = h > 0 ? '${h}h ${m}m' : '${m}m';

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF1A0A3E), Color(0xFF2D1060)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF9B59B6).withOpacity(0.3)),
      ),
      child: Row(children: [
        _StatPill(label: 'Sessions', value: '$totalSessions',
            color: const Color(0xFF9B59B6)),
        const SizedBox(width: 12),
        _StatPill(label: 'Time', value: timeStr,
            color: const Color(0xFF3498DB)),
        const SizedBox(width: 12),
        _StatPill(label: 'Diamonds', value: _fmt(totalDiamonds),
            color: const Color(0xFFFFD700)),
      ]),
    );
  }

  static String _fmt(int n) {
    if (n >= 1000000) return '${(n/1000000).toStringAsFixed(1)}M';
    if (n >= 1000)    return '${(n/1000).toStringAsFixed(1)}K';
    return '$n';
  }
}

class _StatPill extends StatelessWidget {
  final String label, value;
  final Color  color;
  const _StatPill({required this.label, required this.value, required this.color});

  @override
  Widget build(BuildContext context) => Expanded(
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withOpacity(0.25)),
      ),
      child: Column(children: [
        Text(value, style: TextStyle(
            color: color, fontSize: 16, fontWeight: FontWeight.bold)),
        const SizedBox(height: 2),
        Text(label, style: const TextStyle(
            color: Colors.white38, fontSize: 10)),
      ]),
    ),
  );
}

// ── Live Card ─────────────────────────────────────────────────────────────────

class _LiveCard extends StatelessWidget {
  final Map<String, dynamic> live;
  const _LiveCard({required this.live});

  @override
  Widget build(BuildContext context) {
    final title    = live['title']                as String? ?? 'Untitled';
    final date     = live['started_at']           as String? ?? '';
    final durationMins = live['duration_mins']    as int?    ?? 0;
    final diamonds = live['total_gifts_received'] as int?    ?? 0;
    final type     = live['type']                 as String? ?? 'video';

    final h = durationMins ~/ 60;
    final m = durationMins % 60;
    final durationStr = h > 0 ? '${h}h ${m}m' : '${m}m';
    final isVideo = type == 'video';

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color:        const Color(0xFF120820),
        borderRadius: BorderRadius.circular(14),
        border:       Border.all(color: Colors.white10),
      ),
      child: Row(children: [
        // Type icon
        Container(
          width: 42, height: 42,
          decoration: BoxDecoration(
            color: (isVideo
                    ? const Color(0xFF9B59B6)
                    : const Color(0xFF3498DB))
                .withOpacity(0.12),
            shape: BoxShape.circle,
          ),
          child: Center(
            child: Text(isVideo ? '📹' : '🎤',
                style: const TextStyle(fontSize: 20)),
          ),
        ),
        const SizedBox(width: 12),

        // Title + date
        Expanded(child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w600),
                maxLines: 1,
                overflow: TextOverflow.ellipsis),
            const SizedBox(height: 4),
            Text(_formatDate(date),
                style: const TextStyle(
                    color: Colors.white38, fontSize: 11)),
          ],
        )),

        const SizedBox(width: 8),

        // Duration
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Row(children: [
            const Icon(Icons.timer_outlined,
                color: Colors.white38, size: 12),
            const SizedBox(width: 3),
            Text(durationStr,
                style: TextStyle(
                  color: durationMins >= 40
                      ? const Color(0xFF27AE60)
                      : Colors.white54,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                )),
          ]),
          const SizedBox(height: 4),
          Row(children: [
            const Text('💎 ', style: TextStyle(fontSize: 11)),
            Text(_fmt(diamonds),
                style: const TextStyle(
                    color: Color(0xFFFFD700),
                    fontSize: 12,
                    fontWeight: FontWeight.w600)),
          ]),
        ]),
      ]),
    );
  }

  static String _fmt(int n) {
    if (n >= 1000000) return '${(n/1000000).toStringAsFixed(1)}M';
    if (n >= 1000)    return '${(n/1000).toStringAsFixed(1)}K';
    return '$n';
  }

  static String _formatDate(String iso) {
    try {
      final dt = DateTime.parse(iso).toLocal();
      final months = ['Jan','Feb','Mar','Apr','May','Jun',
                      'Jul','Aug','Sep','Oct','Nov','Dec'];
      final h = dt.hour.toString().padLeft(2, '0');
      final m = dt.minute.toString().padLeft(2, '0');
      return '${months[dt.month-1]} ${dt.day}  $h:$m';
    } catch (_) { return iso; }
  }
}
