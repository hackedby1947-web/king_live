import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/api/api_client.dart';
import '../../core/di/injection.dart';

class DailyRewardScreen extends StatefulWidget {
  const DailyRewardScreen({super.key});
  @override
  State<DailyRewardScreen> createState() => _DailyRewardScreenState();
}

class _DailyRewardScreenState extends State<DailyRewardScreen> {
  final _client = getIt<ApiClient>();
  List<Map<String, dynamic>> _week = [];
  bool _loading = true;

  static const _dayNames = [
    'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'
  ];

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await _client.get('/daily-reward') as Map<String, dynamic>;
      setState(() {
        _week    = List<Map<String, dynamic>>.from(res['week'] as List? ?? []);
        _loading = false;
      });
    } catch (_) { setState(() => _loading = false); }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0415),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios, color: Colors.white, size: 20),
          onPressed: () => context.pop(),
        ),
        title: const Text('Daily Reward',
            style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 18)),
        centerTitle: true,
      ),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: Color(0xFFFFD700)))
          : RefreshIndicator(
              onRefresh: _load,
              color: const Color(0xFFFFD700),
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('This Week',
                        style: TextStyle(
                            color: Colors.white70,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.4)),
                    const SizedBox(height: 14),

                    // Week — vertical list so all 7 days are clearly visible
                    ..._buildDayList(),

                    const SizedBox(height: 24),

                    // Note
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.04),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.white10),
                      ),
                      child: const Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('💡', style: TextStyle(fontSize: 15)),
                          SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Go live on video for 40+ continuous minutes to automatically earn 5,000 💎 diamonds. One reward per day.',
                              style: TextStyle(
                                  color: Colors.white54,
                                  fontSize: 12,
                                  height: 1.5),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }

  List<Widget> _buildDayList() {
    // Ensure we have 7 days — pad with empty if API returned fewer
    final days = List<Map<String, dynamic>>.from(_week);
    while (days.length < 7) {
      days.add({'collected': false, 'is_today': false, 'is_future': true});
    }

    return List.generate(7, (i) {
      final day       = days[i];
      final collected = day['collected'] as bool? ?? false;
      final isToday   = day['is_today']  as bool? ?? false;
      final isFuture  = day['is_future'] as bool? ?? false;
      final dayName   = _dayNames[i];

      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: _DayRow(
          dayName:   dayName,
          collected: collected,
          isToday:   isToday,
          isFuture:  isFuture,
        ),
      );
    });
  }
}

// ── Day Row ───────────────────────────────────────────────────────────────────

class _DayRow extends StatelessWidget {
  final String dayName;
  final bool   collected;
  final bool   isToday;
  final bool   isFuture;

  const _DayRow({
    required this.dayName,
    required this.collected,
    required this.isToday,
    required this.isFuture,
  });

  @override
  Widget build(BuildContext context) {
    final Color bg, border, labelColor;

    if (collected) {
      bg         = const Color(0xFF27AE60).withOpacity(0.12);
      border     = const Color(0xFF27AE60).withOpacity(0.5);
      labelColor = const Color(0xFF27AE60);
    } else if (isToday) {
      bg         = const Color(0xFFFFD700).withOpacity(0.08);
      border     = const Color(0xFFFFD700).withOpacity(0.7);
      labelColor = const Color(0xFFFFD700);
    } else if (isFuture) {
      bg         = Colors.white.withOpacity(0.03);
      border     = Colors.white10;
      labelColor = Colors.white24;
    } else {
      // Past, not collected
      bg         = Colors.transparent;
      border     = Colors.white10;
      labelColor = Colors.white38;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color:        bg,
        borderRadius: BorderRadius.circular(14),
        border:       Border.all(color: border, width: isToday ? 1.5 : 1),
        boxShadow: isToday
            ? [BoxShadow(
                color:      const Color(0xFFFFD700).withOpacity(0.1),
                blurRadius: 8)]
            : null,
      ),
      child: Row(
        children: [
          // Day name
          SizedBox(
            width: 100,
            child: Text(
              dayName,
              style: TextStyle(
                color:      labelColor,
                fontSize:   15,
                fontWeight: isToday ? FontWeight.bold : FontWeight.w500,
              ),
            ),
          ),

          // Today badge
          if (isToday)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color:        const Color(0xFFFFD700).withOpacity(0.15),
                borderRadius: BorderRadius.circular(8),
                border:       Border.all(
                    color: const Color(0xFFFFD700).withOpacity(0.4)),
              ),
              child: const Text('Today',
                  style: TextStyle(
                      color: Color(0xFFFFD700),
                      fontSize: 10,
                      fontWeight: FontWeight.bold)),
            ),

          const Spacer(),

          // Reward amount
          Text('5,000 💎',
              style: TextStyle(
                  color:      labelColor,
                  fontSize:   13,
                  fontWeight: FontWeight.w600)),

          const SizedBox(width: 14),

          // Status icon
          if (collected)
            Container(
              width: 28, height: 28,
              decoration: BoxDecoration(
                color:  const Color(0xFF27AE60).withOpacity(0.15),
                shape:  BoxShape.circle,
                border: Border.all(
                    color: const Color(0xFF27AE60).withOpacity(0.5)),
              ),
              child: const Icon(Icons.check,
                  color: Color(0xFF27AE60), size: 16),
            )
          else if (isFuture)
            const Icon(Icons.lock_outline,
                color: Colors.white12, size: 22)
          else if (isToday)
            const Text('💎', style: TextStyle(fontSize: 22))
          else
            // Past not collected
            const Icon(Icons.remove_circle_outline,
                color: Colors.white24, size: 22),
        ],
      ),
    );
  }
}