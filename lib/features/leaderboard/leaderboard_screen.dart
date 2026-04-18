import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../core/api/leaderboard_api.dart';
import '../../core/di/injection.dart';

class LeaderboardScreen extends StatefulWidget {
  const LeaderboardScreen({super.key});

  @override
  State<LeaderboardScreen> createState() => _LeaderboardScreenState();
}

class _LeaderboardScreenState extends State<LeaderboardScreen>
    with TickerProviderStateMixin {
  final _api = getIt<LeaderboardApi>();

  late TabController _typeTab;
  late TabController _periodTab;

  static const _types   = ['gifting', 'agency', 'income'];
  static const _periods = ['daily', 'weekly', 'monthly'];
  static const _typeLabels   = ['🎁 Gifting', '🏢 Agency', '💎 Income'];
  static const _periodLabels = ['Today', 'This Week', 'This Month'];

  List<Map<String, dynamic>> _data    = [];
  bool                       _loading = true;
  String?                    _error;

  @override
  void initState() {
    super.initState();
    _typeTab   = TabController(length: 3, vsync: this);
    _periodTab = TabController(length: 3, vsync: this);
    _typeTab.addListener(_onTabChange);
    _periodTab.addListener(_onTabChange);
    _load();
  }

  @override
  void dispose() {
    _typeTab.dispose();
    _periodTab.dispose();
    super.dispose();
  }

  void _onTabChange() {
    if (!_typeTab.indexIsChanging && !_periodTab.indexIsChanging) return;
    _load();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      final data = await _api.getLeaderboard(
        type:   _types[_typeTab.index],
        period: _periods[_periodTab.index],
      );
      setState(() { _data = data; _loading = false; });
    } catch (e) {
      setState(() { _error = e.toString(); _loading = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0515),
      body: Column(
        children: [
          // ── Header ─────────────────────────────────────────────────────────
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin:  Alignment.topLeft,
                end:    Alignment.bottomRight,
                colors: [Color(0xFF1A0A2E), Color(0xFF2D1B4E)],
              ),
            ),
            child: SafeArea(
              bottom: false,
              child: Column(
                children: [
                  const Padding(
                    padding: EdgeInsets.fromLTRB(16, 16, 16, 8),
                    child: Row(
                      children: [
                        Text('🏆',
                            style: TextStyle(fontSize: 28)),
                        SizedBox(width: 10),
                        Text('Leaderboard',
                            style: TextStyle(
                              color:      Colors.white,
                              fontSize:   22,
                              fontWeight: FontWeight.w300,
                            )),
                      ],
                    ),
                  ),

                  // Period tabs
                  TabBar(
                    controller:           _periodTab,
                    indicatorColor:       const Color(0xFFFFD700),
                    indicatorWeight:      3,
                    labelColor:           const Color(0xFFFFD700),
                    unselectedLabelColor: Colors.white38,
                    labelStyle: const TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 13),
                    tabs: _periodLabels
                        .map((l) => Tab(text: l))
                        .toList(),
                  ),

                  // Type tabs
                  TabBar(
                    controller:           _typeTab,
                    indicatorColor:       const Color(0xFF9B59B6),
                    indicatorWeight:      2,
                    labelColor:           Colors.white,
                    unselectedLabelColor: Colors.white38,
                    labelStyle: const TextStyle(fontSize: 12),
                    tabs: _typeLabels
                        .map((l) => Tab(text: l))
                        .toList(),
                  ),
                ],
              ),
            ),
          ),

          // ── Content ─────────────────────────────────────────────────────────
          Expanded(
            child: _loading
                ? const Center(
                    child: CircularProgressIndicator(
                        color: Color(0xFFFFD700)))
                : _error != null
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.error_outline,
                                color: Colors.white38, size: 48),
                            const SizedBox(height: 8),
                            Text(_error!,
                                style: const TextStyle(
                                    color: Colors.white38)),
                            const SizedBox(height: 12),
                            ElevatedButton(
                                onPressed: _load,
                                child: const Text('Retry')),
                          ],
                        ))
                    : _data.isEmpty
                        ? const Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text('🏆',
                                    style: TextStyle(fontSize: 64)),
                                SizedBox(height: 12),
                                Text('No data yet',
                                    style: TextStyle(
                                        color:    Colors.white38,
                                        fontSize: 16)),
                              ],
                            ))
                        : RefreshIndicator(
                            onRefresh: _load,
                            color:     const Color(0xFFFFD700),
                            child: ListView(
                              padding: const EdgeInsets.only(bottom: 20),
                              children: [
                                // Top 3 podium
                                if (_data.length >= 1)
                                  _Podium(
                                    items:  _data.take(3).toList(),
                                    isAgency: _typeTab.index == 1,
                                  ),
                                const SizedBox(height: 8),
                                const Divider(color: Colors.white12),

                                // Rank 4-50
                                ..._data.skip(3).toList().asMap().entries.map(
                                  (e) => _RankRow(
                                    rank:     e.key + 4,
                                    item:     e.value,
                                    isAgency: _typeTab.index == 1,
                                  ),
                                ),
                              ],
                            ),
                          ),
          ),
        ],
      ),
    );
  }
}

// ── Podium (top 3) ────────────────────────────────────────────────────────────

class _Podium extends StatelessWidget {
  final List<Map<String, dynamic>> items;
  final bool                       isAgency;
  const _Podium({required this.items, required this.isAgency});

  @override
  Widget build(BuildContext context) {
    final first  = items.isNotEmpty ? items[0] : null;
    final second = items.length > 1 ? items[1] : null;
    final third  = items.length > 2 ? items[2] : null;

    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.fromLTRB(8, 20, 8, 16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin:  Alignment.topCenter,
          end:    Alignment.bottomCenter,
          colors: [Color(0xFF1A0A2E), Color(0xFF120820)],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white10),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          // 2nd place
          Expanded(
            child: second != null
                ? _PodiumCard(
                    rank:     2,
                    item:     second,
                    isAgency: isAgency,
                    height:   120,
                    color:    const Color(0xFFC0C0C0),
                  )
                : const SizedBox(),
          ),

          // 1st place — taller
          Expanded(
            child: first != null
                ? _PodiumCard(
                    rank:     1,
                    item:     first,
                    isAgency: isAgency,
                    height:   150,
                    color:    const Color(0xFFFFD700),
                  )
                : const SizedBox(),
          ),

          // 3rd place
          Expanded(
            child: third != null
                ? _PodiumCard(
                    rank:     3,
                    item:     third,
                    isAgency: isAgency,
                    height:   100,
                    color:    const Color(0xFFCD7F32),
                  )
                : const SizedBox(),
          ),
        ],
      ),
    );
  }
}

class _PodiumCard extends StatelessWidget {
  final int                  rank;
  final Map<String, dynamic> item;
  final bool                 isAgency;
  final double               height;
  final Color                color;

  const _PodiumCard({
    required this.rank,
    required this.item,
    required this.isAgency,
    required this.height,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final name     = isAgency
        ? item['name'] as String? ?? ''
        : item['display_name'] as String? ?? item['username'] as String? ?? '';
    final avatar   = isAgency
        ? item['logo_url'] as String?
        : item['avatar_url'] as String?;
    final score    = item['score'] as int? ??
                     item['total_diamonds'] as int? ?? 0;
    final avatarR  = rank == 1 ? 36.0 : 28.0;

    return Column(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        // Crown for #1
        if (rank == 1)
          const Text('👑', style: TextStyle(fontSize: 22)),

        // Avatar
        Container(
          decoration: BoxDecoration(
            shape:  BoxShape.circle,
            border: Border.all(color: color, width: rank == 1 ? 3 : 2),
            boxShadow: [
              BoxShadow(color: color.withOpacity(0.4), blurRadius: 12),
            ],
          ),
          child: CircleAvatar(
            radius:          avatarR,
            backgroundColor: const Color(0xFF2D1B4E),
            backgroundImage: avatar != null && avatar.isNotEmpty
                ? CachedNetworkImageProvider(avatar)
                : null,
            child: avatar == null || avatar.isEmpty
                ? Text(
                    name.isNotEmpty ? name[0].toUpperCase() : '?',
                    style: TextStyle(
                        color:    Colors.white,
                        fontSize: avatarR * 0.7,
                        fontWeight: FontWeight.bold),
                  )
                : null,
          ),
        ),
        const SizedBox(height: 6),

        // Name
        Text(
          name,
          style: TextStyle(
            color:      Colors.white,
            fontSize:   rank == 1 ? 13 : 11,
            fontWeight: FontWeight.bold,
          ),
          textAlign: TextAlign.center,
          overflow:  TextOverflow.ellipsis,
          maxLines:  1,
        ),
        const SizedBox(height: 2),

        // Score
        Text(
          _fmt(score),
          style: TextStyle(
            color:      color,
            fontSize:   rank == 1 ? 14 : 12,
            fontWeight: FontWeight.w400,
          ),
        ),
        const SizedBox(height: 6),

        // Podium block
        Container(
          height:     height,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin:  Alignment.topCenter,
              end:    Alignment.bottomCenter,
              colors: [color.withOpacity(0.3), color.withOpacity(0.1)],
            ),
            borderRadius: const BorderRadius.vertical(
                top: Radius.circular(8)),
            border: Border.all(color: color.withOpacity(0.4)),
          ),
          child: Center(
            child: Text(
              '#$rank',
              style: TextStyle(
                color:      color,
                fontSize:   rank == 1 ? 24 : 18,
                fontWeight: FontWeight.w400,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// ── Rank row (4-50) ────────────────────────────────────────────────────────────

class _RankRow extends StatelessWidget {
  final int                  rank;
  final Map<String, dynamic> item;
  final bool                 isAgency;

  const _RankRow({
    required this.rank,
    required this.item,
    required this.isAgency,
  });

  @override
  Widget build(BuildContext context) {
    final name   = isAgency
        ? item['name'] as String? ?? ''
        : item['display_name'] as String? ?? item['username'] as String? ?? '';
    final avatar = isAgency
        ? item['logo_url'] as String?
        : item['avatar_url'] as String?;
    final score  = item['score'] as int? ??
                   item['total_diamonds'] as int? ?? 0;
    final sub    = isAgency
        ? '${item['member_count'] ?? 0} members'
        : 'Lv. ${item['level'] ?? 1}';

    return Container(
      margin:  const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color:        const Color(0xFF120820),
        borderRadius: BorderRadius.circular(12),
        border:       Border.all(color: Colors.white10),
      ),
      child: Row(
        children: [
          // Rank number
          SizedBox(
            width: 32,
            child: Text(
              '#$rank',
              style: const TextStyle(
                color:      Colors.white38,
                fontSize:   13,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),

          // Avatar
          CircleAvatar(
            radius:          20,
            backgroundColor: const Color(0xFF2D1B4E),
            backgroundImage: avatar != null && avatar.isNotEmpty
                ? CachedNetworkImageProvider(avatar)
                : null,
            child: avatar == null || avatar.isEmpty
                ? Text(
                    name.isNotEmpty ? name[0].toUpperCase() : '?',
                    style: const TextStyle(
                        color: Colors.white, fontSize: 14),
                  )
                : null,
          ),
          const SizedBox(width: 10),

          // Name + sub
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name,
                    style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 13),
                    overflow: TextOverflow.ellipsis),
                Text(sub,
                    style: const TextStyle(
                        color: Colors.white38, fontSize: 11)),
              ],
            ),
          ),

          // Score
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                _fmt(score),
                style: const TextStyle(
                  color:      Color(0xFFFFD700),
                  fontWeight: FontWeight.w400,
                  fontSize:   14,
                ),
              ),
              Text(
                isAgency ? '💎 diamonds' : '🪙 points',
                style: const TextStyle(
                    color: Colors.white24, fontSize: 10),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

String _fmt(int n) {
  if (n >= 1000000) return '${(n / 1000000).toStringAsFixed(1)}M';
  if (n >= 1000)    return '${(n / 1000).toStringAsFixed(1)}K';
  return '$n';
}
