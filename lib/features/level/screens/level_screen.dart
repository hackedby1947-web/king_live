import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svga/flutter_svga.dart';

import '../../../core/api/api_client.dart';
import '../../../core/di/injection.dart';

class LevelScreen extends StatefulWidget {
  const LevelScreen({super.key});

  @override
  State<LevelScreen> createState() => _LevelScreenState();
}

class _LevelScreenState extends State<LevelScreen> {
  final _client = getIt<ApiClient>();
  Map<String, dynamic>? _data;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final data = await _client.get('/level/info');
      if (mounted) setState(() { _data = Map<String, dynamic>.from(data); _loading = false; });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F0A1A),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1A0A2E),
        iconTheme: const IconThemeData(color: Colors.white),
        title: const Text('My Level',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: Color(0xFFFFD700)))
          : _data == null
              ? const Center(child: Text('Failed to load', style: TextStyle(color: Colors.white54)))
              : RefreshIndicator(
                  onRefresh: _load,
                  color: const Color(0xFFFFD700),
                  child: SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        _CurrentLevelCard(data: _data!),
                        const SizedBox(height: 20),
                        _ProgressCard(data: _data!),
                        const SizedBox(height: 20),
                        _MilestonesGrid(data: _data!),
                      ],
                    ),
                  ),
                ),
    );
  }
}

// ── Current level card ────────────────────────────────────────────────────────

class _CurrentLevelCard extends StatefulWidget {
  final Map<String, dynamic> data;
  const _CurrentLevelCard({required this.data});

  @override
  State<_CurrentLevelCard> createState() => _CurrentLevelCardState();
}

class _CurrentLevelCardState extends State<_CurrentLevelCard>
    with SingleTickerProviderStateMixin {
  SVGAAnimationController? _ctrl;

  @override
  void initState() {
    super.initState();
    final svga = widget.data['level_frame']?['svga_url'] as String?;
    if (svga != null && svga.isNotEmpty) _loadSvga(svga);
  }

  Future<void> _loadSvga(String url) async {
    _ctrl = SVGAAnimationController(vsync: this);
    try {
      final item = await SVGAParser.shared.decodeFromURL(url);
      if (!mounted) return;
      _ctrl!.videoItem = item;
      _ctrl!.repeat();
      if (mounted) setState(() {});
    } catch (_) {}
  }

  @override
  void dispose() {
    _ctrl?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final level    = widget.data['current_level'] as int? ?? 1;
    final milestones = (widget.data['milestones'] as List?)?.cast<Map>();
    final tier     = milestones?.firstWhere(
      (m) => (m['current'] as bool? ?? false),
      orElse: () => milestones?.first ?? {},
    ) ?? {};
    final color    = Color(int.parse(
        (tier['color'] as String? ?? '#27AE60').replaceFirst('#', '0xFF')));
    final emoji    = tier['emoji'] as String? ?? '🌱';
    final label    = tier['label'] as String? ?? 'Seedling';

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [color.withOpacity(0.3), const Color(0xFF1A0A2E)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withOpacity(0.5), width: 1.5),
      ),
      child: Row(
        children: [
          // Level badge with frame
          Stack(
            alignment: Alignment.center,
            children: [
              Container(
                width: 80, height: 80,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: color.withOpacity(0.2),
                  border: Border.all(color: color, width: 2.5),
                ),
                child: Center(
                  child: Text(emoji, style: const TextStyle(fontSize: 36)),
                ),
              ),
              if (_ctrl != null)
                SizedBox(
                  width: 110, height: 110,
                  child: SVGAImage(_ctrl!),
                ),
            ],
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    style: TextStyle(
                        color: color,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        letterSpacing: .5)),
                const SizedBox(height: 4),
                Text('Level $level',
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 28,
                        fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                Text(
                  _fmt(widget.data['total_coins_sent'] as int? ?? 0) + ' coins sent',
                  style: const TextStyle(color: Colors.white54, fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _fmt(int n) {
    if (n >= 1000000) return '${(n / 1000000).toStringAsFixed(1)}M';
    if (n >= 1000)    return '${(n / 1000).toStringAsFixed(1)}K';
    return n.toString();
  }
}

// ── Progress card ─────────────────────────────────────────────────────────────

class _ProgressCard extends StatelessWidget {
  final Map<String, dynamic> data;
  const _ProgressCard({required this.data});

  String _fmt(int n) {
    if (n >= 1000000) return '${(n / 1000000).toStringAsFixed(2)}M';
    if (n >= 1000)    return '${(n / 1000).toStringAsFixed(1)}K';
    return n.toString();
  }

  @override
  Widget build(BuildContext context) {
    final currentLevel = data['current_level'] as int? ?? 1;
    final nextLevel    = data['next_level']    as int? ?? 2;
    final progress     = (data['progress']     as num?)?.toDouble() ?? 0.0;
    final coinsToNext  = data['coins_to_next'] as int?;
    final coinsInto    = data['coins_into_level'] as int? ?? 0;
    final coinsFor     = data['coins_for_level']  as int? ?? 1;
    final maxLevel     = data['max_level']         as int? ?? 178;
    final isMax        = currentLevel >= maxLevel;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFF1A0A2E),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Level $currentLevel',
                  style: const TextStyle(
                      color: Colors.white54, fontSize: 12)),
              Text(isMax ? 'MAX' : 'Level $nextLevel',
                  style: const TextStyle(
                      color: Colors.white54, fontSize: 12)),
            ],
          ),
          const SizedBox(height: 10),

          // Progress bar
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value:            progress,
              minHeight:        12,
              backgroundColor:  Colors.white10,
              valueColor: AlwaysStoppedAnimation<Color>(
                isMax ? const Color(0xFFFF0000) : const Color(0xFFFFD700),
              ),
            ),
          ),
          const SizedBox(height: 10),

          if (isMax)
            const Center(
              child: Text('🔥 Maximum Level Reached!',
                  style: TextStyle(
                      color: Color(0xFFFF0000),
                      fontWeight: FontWeight.bold)),
            )
          else ...[
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '${_fmt(coinsInto)} / ${_fmt(coinsFor)}',
                  style: const TextStyle(color: Colors.white70, fontSize: 13),
                ),
                Text(
                  '${(progress * 100).toStringAsFixed(1)}%',
                  style: const TextStyle(
                      color: Color(0xFFFFD700),
                      fontWeight: FontWeight.bold,
                      fontSize: 13),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF2D1B4E),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  const Text('🪙', style: TextStyle(fontSize: 20)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Coins needed for next level',
                            style: TextStyle(
                                color: Colors.white54, fontSize: 11)),
                        Text(
                          _fmt(coinsToNext ?? 0),
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.w800),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ── Milestones grid ───────────────────────────────────────────────────────────

class _MilestonesGrid extends StatelessWidget {
  final Map<String, dynamic> data;
  const _MilestonesGrid({required this.data});

  @override
  Widget build(BuildContext context) {
    final milestones = (data['milestones'] as List?)?.cast<Map>() ?? [];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Level Tiers',
            style: TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.bold)),
        const SizedBox(height: 12),
        GridView.builder(
          shrinkWrap:    true,
          physics:       const NeverScrollableScrollPhysics(),
          gridDelegate:  const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount:   3,
            mainAxisSpacing:  10,
            crossAxisSpacing: 10,
            childAspectRatio: 0.82,
          ),
          itemCount: milestones.length,
          itemBuilder: (_, i) {
            final m        = milestones[i];
            final unlocked = m['unlocked'] as bool? ?? false;
            final current  = m['current']  as bool? ?? false;
            final color    = Color(int.parse(
                (m['color'] as String? ?? '#27AE60')
                    .replaceFirst('#', '0xFF')));
            final emoji    = m['emoji']    as String? ?? '🌱';
            final label    = m['label']    as String? ?? '';
            final minLevel = m['min_level'] as int? ?? 0;
            final maxLevel = m['max_level'] as int? ?? 0;
            final thumb    = m['frame_thumb'] as String?;

            return Container(
              decoration: BoxDecoration(
                color: current
                    ? color.withOpacity(0.2)
                    : unlocked
                        ? const Color(0xFF1A0A2E)
                        : const Color(0xFF0F0A1A),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: current
                      ? color
                      : unlocked
                          ? color.withOpacity(0.4)
                          : Colors.white12,
                  width: current ? 2 : 1,
                ),
              ),
              child: Stack(
                children: [
                  Padding(
                    padding: const EdgeInsets.all(10),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        // Frame thumbnail or emoji
                        if (thumb != null && unlocked)
                          CachedNetworkImage(
                            imageUrl: thumb,
                            width: 44, height: 44,
                            fit: BoxFit.contain,
                          )
                        else
                          Text(emoji,
                              style: TextStyle(
                                  fontSize: 36,
                                  color: unlocked ? null : Colors.white24)),
                        const SizedBox(height: 6),
                        Text(label,
                            style: TextStyle(
                                color: unlocked ? color : Colors.white24,
                                fontSize: 11,
                                fontWeight: FontWeight.bold),
                            textAlign: TextAlign.center),
                        const SizedBox(height: 2),
                        Text(
                          maxLevel > 0 ? 'Lv.$minLevel–$maxLevel' : 'Lv.$minLevel+',
                          style: TextStyle(
                              color: unlocked
                                  ? Colors.white54
                                  : Colors.white24,
                              fontSize: 10),
                        ),
                      ],
                    ),
                  ),
                  // Lock icon for locked tiers
                  if (!unlocked)
                    Positioned(
                      top: 6, right: 6,
                      child: Icon(Icons.lock,
                          color: Colors.white24, size: 14),
                    ),
                  // Current badge
                  if (current)
                    Positioned(
                      top: 6, right: 6,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 4, vertical: 2),
                        decoration: BoxDecoration(
                          color: color,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: const Text('NOW',
                            style: TextStyle(
                                color: Colors.white,
                                fontSize: 8,
                                fontWeight: FontWeight.bold)),
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}
