import 'package:dexo_live/core/api/api_client.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
//import '../../core/api/base_api_client.dart';
import '../../core/di/injection.dart';

class TransactionsScreen extends StatefulWidget {
  const TransactionsScreen({super.key});
  @override
  State<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends State<TransactionsScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabs;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 3, vsync: this);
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
        title: const Text('Transactions',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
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
            Tab(text: '🪙 Recharge'),
            Tab(text: '🎁 Gifts'),
            Tab(text: '🎮 Games'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabs,
        children: const [
          _TxnList(type: 'recharge'),
          _TxnList(type: 'gift'),
          _TxnList(type: 'game'),
        ],
      ),
    );
  }
}

class _TxnList extends StatefulWidget {
  final String type;
  const _TxnList({required this.type});
  @override
  State<_TxnList> createState() => _TxnListState();
}

class _TxnListState extends State<_TxnList> with AutomaticKeepAliveClientMixin {
  final _client  = getIt<ApiClient>();
  final _scroll  = ScrollController();
  List<Map<String, dynamic>> _items     = [];
  bool   _loading     = true;
  bool   _loadingMore = false;
  bool   _hasMore     = true;
  int    _page        = 1;

  @override bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _load();
    _scroll.addListener(() {
      if (_scroll.position.pixels >= _scroll.position.maxScrollExtent - 200 &&
          !_loadingMore && _hasMore) _loadMore();
    });
  }

  @override void dispose() { _scroll.dispose(); super.dispose(); }

  Future<void> _load() async {
    setState(() { _loading = true; _page = 1; _items = []; _hasMore = true; });
    try {
      final res = await _client.get('/transactions',
        params: {'type': widget.type, 'page': 1}) as Map<String, dynamic>;
      final data = List<Map<String, dynamic>>.from(res['data'] as List? ?? []);
      setState(() {
        _items   = data;
        _hasMore = res['has_more'] as bool? ?? data.length >= 20;
        _page    = 2;
        _loading = false;
      });
    } catch (_) { setState(() => _loading = false); }
  }

  Future<void> _loadMore() async {
    if (_loadingMore || !_hasMore) return;
    setState(() => _loadingMore = true);
    try {
      final res = await _client.get('/transactions',
        params: {'type': widget.type, 'page': _page}) as Map<String, dynamic>;
      final data = List<Map<String, dynamic>>.from(res['data'] as List? ?? []);
      setState(() {
        _items.addAll(data);
        _hasMore = res['has_more'] as bool? ?? data.length >= 20;
        _page++;
        _loadingMore = false;
      });
    } catch (_) { setState(() => _loadingMore = false); }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    if (_loading) return const Center(child: CircularProgressIndicator(color: Color(0xFFFFD700)));
    if (_items.isEmpty) return Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
      Text(_emptyIcon(), style: const TextStyle(fontSize: 48)),
      const SizedBox(height: 16),
      Text('No ${widget.type} transactions yet',
          style: const TextStyle(color: Colors.white38, fontSize: 14)),
    ]));

    return RefreshIndicator(
      onRefresh: _load,
      color: const Color(0xFFFFD700),
      child: ListView.builder(
        controller: _scroll,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        itemCount: _items.length + (_loadingMore ? 1 : 0),
        itemBuilder: (_, i) {
          if (i == _items.length) return const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Center(child: SizedBox(width: 24, height: 24,
              child: CircularProgressIndicator(color: Color(0xFFFFD700), strokeWidth: 2))),
          );
          return _TxnCard(txn: _items[i], type: widget.type);
        },
      ),
    );
  }

  String _emptyIcon() {
    switch (widget.type) {
      case 'recharge': return '💳';
      case 'gift':     return '🎁';
      case 'game':     return '🎮';
      default:         return '📋';
    }
  }
}

class _TxnCard extends StatelessWidget {
  final Map<String, dynamic> txn;
  final String               type;
  const _TxnCard({required this.txn, required this.type});

  @override
  Widget build(BuildContext context) {
    final amount    = txn['amount']     as int?    ?? 0;
    final ref       = txn['reference']  as String? ?? '';
    final createdAt = txn['created_at'] as String? ?? '';
    final isCredit  = amount > 0;

    final Color  accentColor;
    final String iconEmoji;
    final String label;

    switch (type) {
      case 'recharge': accentColor = const Color(0xFF27AE60); iconEmoji = '💳'; label = 'Coin Recharge';
      case 'gift':     accentColor = const Color(0xFF9B59B6); iconEmoji = '🎁'; label = amount < 0 ? 'Gift Sent' : 'Gift Received';
      case 'game':     accentColor = const Color(0xFF3498DB); iconEmoji = '🎮'; label = amount < 0 ? 'Game Spent' : 'Game Won';
      default:         accentColor = Colors.white38;           iconEmoji = '📋'; label = 'Transaction';
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF120820),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: accentColor.withOpacity(0.2)),
      ),
      child: Row(children: [
        Container(
          width: 44, height: 44,
          decoration: BoxDecoration(
            color: accentColor.withOpacity(0.12), shape: BoxShape.circle,
            border: Border.all(color: accentColor.withOpacity(0.25)),
          ),
          child: Center(child: Text(iconEmoji, style: const TextStyle(fontSize: 20))),
        ),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600)),
          const SizedBox(height: 3),
          Text(_formatDate(createdAt), style: const TextStyle(color: Colors.white38, fontSize: 11)),
          if (ref.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(ref, style: const TextStyle(color: Colors.white24, fontSize: 10),
                maxLines: 1, overflow: TextOverflow.ellipsis),
          ],
        ])),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text(
            '${isCredit ? '+' : ''}${_fmtNum(amount)} 🪙',
            style: TextStyle(
              color: isCredit ? const Color(0xFF27AE60) : const Color(0xFFE74C3C),
              fontSize: 15, fontWeight: FontWeight.bold,
            ),
          ),
          if (txn['balance_after'] != null) ...[
            const SizedBox(height: 3),
            Text('Bal: ${_fmtNum(txn['balance_after'] as int? ?? 0)}',
                style: const TextStyle(color: Colors.white24, fontSize: 10)),
          ],
        ]),
      ]),
    );
  }

  String _fmtNum(int n) {
    final abs    = n.abs();
    final prefix = n < 0 ? '-' : '';
    if (abs >= 1000000) return '$prefix${(abs / 1000000).toStringAsFixed(1)}M';
    if (abs >= 1000)    return '$prefix${(abs / 1000).toStringAsFixed(1)}K';
    return '$n';
  }

  String _formatDate(String iso) {
    try {
      final dt = DateTime.parse(iso).toLocal();
      final months = ['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'];
      final h = dt.hour.toString().padLeft(2, '0');
      final m = dt.minute.toString().padLeft(2, '0');
      return '${months[dt.month-1]} ${dt.day}, ${dt.year}  $h:$m';
    } catch (_) { return iso; }
  }
}