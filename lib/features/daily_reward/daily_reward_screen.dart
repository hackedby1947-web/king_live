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

  List<Map<String, dynamic>> _week       = [];
  bool                       _loading    = true;
  int                        _liveToday  = 0;
  int                        _minsNeeded = 40;
  bool                       _todayDone  = false;
  int                        _diamonds   = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await _client.get('/daily-reward') as Map<String, dynamic>;
      setState(() {
        _week       = List<Map<String, dynamic>>.from(res['week'] as List);
        _liveToday  = res['live_mins_today'] as int? ?? 0;
        _minsNeeded = res['mins_needed']     as int? ?? 40;
        _todayDone  = res['today_collected'] as bool? ?? false;
        _diamonds   = res['diamond_balance'] as int? ?? 0;
        _loading    = false;
      });
    } catch (_) {
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F0A1A),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0F0A1A),
        elevation:       0,
        leading: IconButton(
          icon:      const Icon(Icons.arrow_back_ios, color: Colors.white),
          onPressed: () => context.pop(),
        ),
        title: const Text('Daily Reward',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        centerTitle: true,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: Color(0xFFFFD700)))
          : RefreshIndicator(
              onRefresh: _load,
              color: const Color(0xFFFFD700),
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(20),
                child: Column(children: [
                  _DiamondBalance(diamonds: _diamonds),
                  const SizedBox(height: 24),
                  _ProgressCard(
                    liveToday:  _liveToday,
                    minsNeeded: _minsNeeded,
                    todayDone:  _todayDone,
                  ),
                  const SizedBox(height: 28),
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: Text('This Week',
                        style: TextStyle(color: Colors.white, fontSize: 16,
                            fontWeight: FontWeight.bold)),
                  ),
                  const SizedBox(height: 14),
                  _WeekGrid(week: _week),
                  const SizedBox(height: 28),
                  const _HowItWorks(),
                ]),
              ),
            ),
    );
  }
}

class _DiamondBalance extends StatelessWidget {
  final int diamonds;
  const _DiamondBalance({required this.diamonds});

  String _fmt(int n) {
    if (n >= 1000000) return '${(n / 1000000).toStringAsFixed(1)}M';
    if (n >= 1000)    return '${(n / 1000).toStringAsFixed(1)}K';
    return '$n';
  }

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        colors: [Color(0xFF1A0A2E), Color(0xFF2D1B4E)],
        begin:  Alignment.topLeft,
        end:    Alignment.bottomRight,
      ),
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: const Color(0xFF3498DB).withOpacity(0.3)),
    ),
    child: Row(children: [
      Container(
        padding: const EdgeInsets.all(14),
        decoration: const BoxDecoration(
          color: Color(0x263498DB), shape: BoxShape.circle),
        child: const Text('💎', style: TextStyle(fontSize: 28)),
      ),
      const SizedBox(width: 16),
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Diamond Balance',
            style: TextStyle(color: Colors.white54, fontSize: 13)),
        Text(_fmt(diamonds),
            style: const TextStyle(color: Color(0xFF3498DB),
                fontSize: 28, fontWeight: FontWeight.bold)),
      ]),
    ]),
  );
}

class _ProgressCard extends StatelessWidget {
  final int  liveToday;
  final int  minsNeeded;
  final bool todayDone;
  const _ProgressCard({
    required this.liveToday,
    required this.minsNeeded,
    required this.todayDone,
  });

  @override
  Widget build(BuildContext context) {
    final progress = (liveToday / 40).clamp(0.0, 1.0);
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color:        const Color(0xFF120820),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: todayDone
            ? const Color(0xFF27AE60).withOpacity(0.5)
            : const Color(0xFFFFD700).withOpacity(0.3)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(todayDone ? Icons.check_circle : Icons.videocam_outlined,
              color: todayDone ? const Color(0xFF27AE60) : const Color(0xFFFFD700),
              size: 20),
          const SizedBox(width: 8),
          Text(todayDone ? "Today's reward collected! 🎉" : "Today's Live Progress",
              style: TextStyle(
                color: todayDone ? const Color(0xFF27AE60) : Colors.white,
                fontWeight: FontWeight.bold, fontSize: 14)),
        ]),
        const SizedBox(height: 14),
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: LinearProgressIndicator(
            value:           progress, minHeight: 10,
            backgroundColor: Colors.white10,
            valueColor: AlwaysStoppedAnimation<Color>(
              todayDone ? const Color(0xFF27AE60) : const Color(0xFFFFD700)),
          ),
        ),
        const SizedBox(height: 10),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text('$liveToday / 40 mins',
              style: const TextStyle(color: Colors.white54, fontSize: 12)),
          todayDone
              ? const Text('+5,000 💎 earned',
                  style: TextStyle(color: Color(0xFF27AE60), fontSize: 12,
                      fontWeight: FontWeight.w600))
              : Text('$minsNeeded mins to go',
                  style: const TextStyle(color: Color(0xFFFFD700), fontSize: 12,
                      fontWeight: FontWeight.w600)),
        ]),
        if (!todayDone) ...[
          const SizedBox(height: 12),
          const Text('Go live for 40 minutes to earn your daily 5,000 💎 diamonds!',
              style: TextStyle(color: Colors.white38, fontSize: 11, height: 1.4)),
        ],
      ]),
    );
  }
}

class _WeekGrid extends StatelessWidget {
  final List<Map<String, dynamic>> week;
  const _WeekGrid({required this.week});

  static const _days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  String _fmt(int n) => n >= 1000 ? '${(n / 1000).toStringAsFixed(0)}K💎' : '$n💎';

  @override
  Widget build(BuildContext context) => Row(
    children: List.generate(week.length, (i) {
      final day       = week[i];
      final collected = day['collected'] as bool? ?? false;
      final isToday   = day['is_today']  as bool? ?? false;
      final isFuture  = day['is_future'] as bool? ?? false;
      final diamonds  = day['diamonds']  as int?  ?? 5000;

      final Color  bg, border, text;
      final Widget icon;

      if (collected) {
        bg = const Color(0xFF27AE60).withOpacity(0.15);
        border = const Color(0xFF27AE60);
        text = const Color(0xFF27AE60);
        icon = const Icon(Icons.check_circle, color: Color(0xFF27AE60), size: 22);
      } else if (isToday) {
        bg = const Color(0xFFFFD700).withOpacity(0.1);
        border = const Color(0xFFFFD700);
        text = const Color(0xFFFFD700);
        icon = const Text('💎', style: TextStyle(fontSize: 18));
      } else if (isFuture) {
        bg = Colors.white.withOpacity(0.03);
        border = Colors.white12;
        text = Colors.white24;
        icon = const Icon(Icons.lock_outline, color: Colors.white24, size: 18);
      } else {
        bg = const Color(0xFFE74C3C).withOpacity(0.08);
        border = const Color(0xFFE74C3C).withOpacity(0.3);
        text = const Color(0xFFE74C3C).withOpacity(0.5);
        icon = Icon(Icons.close, color: Colors.red.withOpacity(0.4), size: 18);
      }

      return Expanded(
        child: Padding(
          padding: EdgeInsets.only(right: i < week.length - 1 ? 6 : 0),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
            decoration: BoxDecoration(
              color: bg, borderRadius: BorderRadius.circular(12),
              border: Border.all(color: border, width: isToday ? 2 : 1),
            ),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(_days[i], style: TextStyle(color: text, fontSize: 10,
                  fontWeight: isToday ? FontWeight.bold : FontWeight.normal)),
              const SizedBox(height: 8),
              icon,
              const SizedBox(height: 6),
              Text(_fmt(diamonds), style: TextStyle(color: text, fontSize: 9,
                  fontWeight: FontWeight.bold), textAlign: TextAlign.center),
            ]),
          ),
        ),
      );
    }),
  );
}

class _HowItWorks extends StatelessWidget {
  const _HowItWorks();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(color: const Color(0xFF120820),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white10)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('How it works', style: TextStyle(color: Colors.white,
          fontSize: 14, fontWeight: FontWeight.bold)),
      const SizedBox(height: 12),
      _tip(Icons.videocam_outlined,     'Go live on video for at least 40 continuous minutes'),
      _tip(Icons.diamond_outlined,      'Earn 5,000 💎 diamonds automatically when your stream ends'),
      _tip(Icons.calendar_today,        'Only one reward per day — resets at midnight'),
      _tip(Icons.warning_amber_rounded, 'Must be video live — audio rooms do not count'),
    ]),
  );

  Widget _tip(IconData icon, String text) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Icon(icon, color: const Color(0xFFFFD700), size: 16),
      const SizedBox(width: 10),
      Expanded(child: Text(text, style: const TextStyle(
          color: Colors.white54, fontSize: 12, height: 1.4))),
    ]),
  );
}