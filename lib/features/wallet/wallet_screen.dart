import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/di/injection.dart';
import '../../core/api/api_client.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../auth/bloc/auth_bloc.dart';
//import '../auth/bloc/auth_event.dart';

import '../../core/models/coin_package.dart';

class WalletScreen extends StatefulWidget {
  const WalletScreen({super.key});

  @override
  State<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends State<WalletScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabs;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this);
    // Always refresh balance when wallet screen opens
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<AuthBloc>().add(RefreshUserEvent());
    });
  }

  @override
  void dispose() {
    // Refresh balance when leaving wallet screen so profile updates
    context.read<AuthBloc>().add(RefreshUserEvent());
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F0A1A),
      appBar: AppBar(
        title: const Text('My Wallet'),
        bottom: TabBar(
          controller:           _tabs,
          labelColor:           const Color(0xFFFFD700),
          unselectedLabelColor: Colors.white38,
          indicatorColor:       const Color(0xFFFFD700),
          tabs: const [
            Tab(text: '🪙 Buy Coins'),
            Tab(text: '💎 Diamonds'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabs,
        children: const [_CoinsTab(), _DiamondsTab()],
      ),
    );
  }
}

// ── Coins tab ─────────────────────────────────────────────────────────────────

String _fmt(int n) {
  if (n >= 1000000) return '${(n / 1000000).toStringAsFixed(1)}M';
  if (n >= 1000)    return '${(n / 1000).toStringAsFixed(1)}K';
  return '$n';
}

// ── Coin Market Tab ──────────────────────────────────────────────────────────

class _CoinsTab extends StatefulWidget {
  const _CoinsTab();
  @override
  State<_CoinsTab> createState() => _CoinsTabState();
}

class _CoinsTabState extends State<_CoinsTab> {
  List<Map<String, dynamic>> _sellers = [];
  bool   _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final res = await getIt<ApiClient>().get('/coin-sellers/public');
      final data = res as Map<String, dynamic>;
      if (mounted) {
        setState(() {
          _sellers = List<Map<String, dynamic>>.from(data['sellers'] as List);
          _loading  = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() { _error = e.toString(); _loading = false; });
    }
  }

  Future<void> _openWhatsApp(String phone, String sellerName) async {
    // Clean phone number — remove spaces, dashes
    final clean = phone.replaceAll(RegExp(r'[\s\-()]'), '');
    final message = Uri.encodeComponent('Hi, I want to buy coins from $sellerName on King Live Pro.');
    final url = Uri.parse('https://wa.me/$clean?text=$message');
    try {
      await launchUrl(url, mode: LaunchMode.externalApplication);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open WhatsApp')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator(color: Color(0xFFFFD700)));
    }

    if (_error != null) {
      return Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.error_outline, color: Colors.white38, size: 48),
        const SizedBox(height: 12),
        const Text('Could not load sellers', style: TextStyle(color: Colors.white54)),
        const SizedBox(height: 12),
        ElevatedButton(onPressed: () { setState(() { _loading = true; _error = null; }); _load(); },
            child: const Text('Retry')),
      ]));
    }

    if (_sellers.isEmpty) {
      return Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Text('🪙', style: TextStyle(fontSize: 48)),
        const SizedBox(height: 12),
        const Text('No sellers available', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
        const SizedBox(height: 6),
        const Text('Check back soon!', style: TextStyle(color: Colors.white54, fontSize: 13)),
      ]));
    }

    return RefreshIndicator(
      color: const Color(0xFFFFD700),
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // ── Header ──────────────────────────────────────────────────────
          Container(
            padding: const EdgeInsets.all(16),
            margin:  const EdgeInsets.only(bottom: 16),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF2D1B4E), Color(0xFF1A0A2E)],
              ),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFF9B59B6).withOpacity(0.4)),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Row(children: [
                Text('🪙', style: TextStyle(fontSize: 22)),
                SizedBox(width: 8),
                Text('Coin Market',
                    style: TextStyle(color: Colors.white, fontSize: 16,
                        fontWeight: FontWeight.bold)),
              ]),
              const SizedBox(height: 6),
              const Text(
                'Buy coins directly from verified sellers via WhatsApp. Sorted by best price.',
                style: TextStyle(color: Colors.white54, fontSize: 12, height: 1.5),
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0xFF27AE60).withOpacity(0.15),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFF27AE60).withOpacity(0.3)),
                ),
                child: const Row(children: [
                  Icon(Icons.verified_user, color: Color(0xFF27AE60), size: 14),
                  SizedBox(width: 6),
                  Text('All sellers are verified by King Live Pro',
                      style: TextStyle(color: Color(0xFF27AE60), fontSize: 11)),
                ]),
              ),
            ]),
          ),

          // ── Seller cards ─────────────────────────────────────────────────
          ...List.generate(_sellers.length, (i) {
            final seller        = _sellers[i];
            final name          = seller['name'] as String;
            final price         = (seller['price_per_100k'] as num).toDouble();
            final phone         = seller['whatsapp_number'] as String;
            final isLowest      = i == 0;

            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: const Color(0xFF1A1035),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: isLowest
                      ? const Color(0xFFFFD700)
                      : const Color(0xFF2D1B4E),
                  width: isLowest ? 1.5 : 1,
                ),
                boxShadow: isLowest ? [
                  BoxShadow(
                    color:      const Color(0xFFFFD700).withOpacity(0.1),
                    blurRadius: 12,
                    spreadRadius: 0,
                  ),
                ] : [],
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  // Top row — name + badge
                  Row(children: [
                    Container(
                      width: 40, height: 40,
                      decoration: BoxDecoration(
                        color: const Color(0xFF2D1B4E),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: isLowest
                              ? const Color(0xFFFFD700)
                              : const Color(0xFF9B59B6),
                          width: 1.5,
                        ),
                      ),
                      child: Center(
                        child: Text(
                          name.isNotEmpty ? name[0].toUpperCase() : '?',
                          style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 16),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [
                          Text(name,
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15)),
                          if (isLowest) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFFD700),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: const Text('BEST PRICE',
                                  style: TextStyle(color: Colors.black,
                                      fontSize: 9, fontWeight: FontWeight.bold)),
                            ),
                          ],
                        ]),
                        const SizedBox(height: 2),
                        Row(children: [
                          const Icon(Icons.verified, color: Color(0xFF27AE60), size: 12),
                          const SizedBox(width: 4),
                          const Text('Verified Seller',
                              style: TextStyle(color: Color(0xFF27AE60), fontSize: 11)),
                          const SizedBox(width: 8),
                          Text('Rank #${i + 1}',
                              style: const TextStyle(color: Colors.white38, fontSize: 11)),
                        ]),
                      ]),
                    ),
                  ]),

                  const SizedBox(height: 14),
                  const Divider(color: Colors.white10, height: 1),
                  const SizedBox(height: 14),

                  // Price row
                  Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const Text('Price per 100K Coins',
                            style: TextStyle(color: Colors.white38, fontSize: 11)),
                        const SizedBox(height: 4),
                        Row(children: [
                          Text('৳${price.toStringAsFixed(0)}',
                              style: TextStyle(
                                color: isLowest
                                    ? const Color(0xFFFFD700)
                                    : Colors.white,
                                fontSize: 22,
                                fontWeight: FontWeight.bold,
                              )),
                          const SizedBox(width: 6),
                          const Text('BDT',
                              style: TextStyle(color: Colors.white38, fontSize: 12)),
                        ]),
                      ]),
                    ),
                    // WhatsApp button
                    GestureDetector(
                      onTap: () => _openWhatsApp(phone, name),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 18, vertical: 12),
                        decoration: BoxDecoration(
                          color: const Color(0xFF25D366),
                          borderRadius: BorderRadius.circular(10),
                          boxShadow: [
                            BoxShadow(
                              color:      const Color(0xFF25D366).withOpacity(0.3),
                              blurRadius: 8,
                              spreadRadius: 0,
                            ),
                          ],
                        ),
                        child: const Row(mainAxisSize: MainAxisSize.min, children: [
                          Icon(Icons.chat, color: Colors.white, size: 18),
                          SizedBox(width: 6),
                          Text('WhatsApp',
                              style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13)),
                        ]),
                      ),
                    ),
                  ]),
                ]),
              ),
            );
          }),

          const SizedBox(height: 16),
          const Center(
            child: Text(
              '💡 Always pay after receiving coins in-app',
              style: TextStyle(color: Colors.white38, fontSize: 12),
            ),
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }
}

// ── Diamonds tab ─────────────────────────────────────────────────────────────

class _DiamondsTab extends StatefulWidget {
  const _DiamondsTab();

  @override
  State<_DiamondsTab> createState() => _DiamondsTabState();
}

class _DiamondsTabState extends State<_DiamondsTab> {
  // Exchange rate: 100 diamonds = 82 coins
  static const int _diamondsPerBatch = 100;
  static const int _coinsPerBatch    = 82;
  static const int _minExchange      = 50000;

  final _amountCtrl = TextEditingController();
  bool  _exchanging = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    context.read<AuthBloc>().add(RefreshUserEvent());
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    super.dispose();
  }

  int get _coinsPreview {
    final d = int.tryParse(_amountCtrl.text) ?? 0;
    if (d % _diamondsPerBatch != 0) return 0;
    return (d ~/ _diamondsPerBatch) * _coinsPerBatch;
  }

  Future<void> _exchange(int diamondBalance) async {
    final diamonds = int.tryParse(_amountCtrl.text) ?? 0;

    if (diamonds < _minExchange) {
      setState(() => _error = 'Minimum 50,000 diamonds required.');
      return;
    }
    if (diamonds % _diamondsPerBatch != 0) {
      setState(() => _error = 'Must be a multiple of $_diamondsPerBatch diamonds.');
      return;
    }
    if (diamonds > diamondBalance) {
      setState(() => _error = 'Insufficient diamond balance.');
      return;
    }

    setState(() { _exchanging = true; _error = null; });

    try {
      final res = await getIt<ApiClient>().post(
        '/exchange/diamonds',
        data: {'diamonds': diamonds},
      );
      if (!mounted) return;

      // Refresh user balance
      context.read<AuthBloc>().add(RefreshUserEvent());
      _amountCtrl.clear();

      final coins = res['coins_received'] as int? ?? _coinsPreview;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('✅ Exchanged $diamonds 💎 → $coins 🪙!'),
        backgroundColor: const Color(0xFF27AE60),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ));
    } catch (e) {
      if (mounted) {
        setState(() => _error = e.toString().contains('insufficient')
            ? 'Insufficient diamond balance.'
            : e.toString().contains('multiple')
                ? 'Amount must be a multiple of $_diamondsPerBatch.'
                : 'Exchange failed. Please try again.');
      }
    } finally {
      if (mounted) setState(() => _exchanging = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AuthBloc, AuthState>(
      builder: (ctx, authState) {
        final balance = authState is AuthAuthenticated
            ? authState.user.diamondBalance
            : 0;
        final bdt = (balance / 100000) * 900;

        return ListView(
          padding: const EdgeInsets.all(16),
          children: [

            // ── Balance card ──────────────────────────────────────────────
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF2D1B4E), Color(0xFF1A0A2E)],
                ),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFF6C3483)),
              ),
              child: Column(children: [
                const Text('💎 Diamond Balance',
                    style: TextStyle(color: Colors.white70, fontSize: 13)),
                const SizedBox(height: 8),
                Text(
                  _fmt(balance),
                  style: const TextStyle(
                    color:      Color(0xFF3498DB),
                    fontSize:   44,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '≈ ৳${bdt.toStringAsFixed(0)} BDT',
                  style: const TextStyle(color: Colors.white54, fontSize: 13),
                ),
                const SizedBox(height: 2),
                const Text(
                  '100K 💎 = ৳900 BDT',
                  style: TextStyle(color: Colors.white24, fontSize: 11),
                ),
              ]),
            ),

            const SizedBox(height: 20),

            // ── Exchange panel ─────────────────────────────────────────────
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: const Color(0xFF1A0A2E),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFF2D1B4E)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Header
                  Row(children: const [
                    Text('🔄', style: TextStyle(fontSize: 20)),
                    SizedBox(width: 8),
                    Text('Exchange Diamonds → Coins',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.bold)),
                  ]),
                  const SizedBox(height: 6),
                  const Text(
                    'Convert your earned diamonds into spendable coins.',
                    style: TextStyle(color: Colors.white54, fontSize: 12),
                  ),

                  const SizedBox(height: 16),

                  // Rate info
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: const Color(0xFF2D1B4E),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        Column(children: const [
                          Text('100 💎', style: TextStyle(
                              color: Color(0xFF3498DB),
                              fontWeight: FontWeight.bold,
                              fontSize: 16)),
                          Text('Diamonds', style: TextStyle(
                              color: Colors.white54, fontSize: 10)),
                        ]),
                        const Text('→', style: TextStyle(
                            color: Colors.white54, fontSize: 20)),
                        Column(children: const [
                          Text('82 🪙', style: TextStyle(
                              color: Color(0xFFFFD700),
                              fontWeight: FontWeight.bold,
                              fontSize: 16)),
                          Text('Coins', style: TextStyle(
                              color: Colors.white54, fontSize: 10)),
                        ]),
                      ],
                    ),
                  ),

                  const SizedBox(height: 16),

                  // Amount input
                  const Text('Diamonds to exchange',
                      style: TextStyle(color: Colors.white54, fontSize: 12)),
                  const SizedBox(height: 6),
                  TextField(
                    controller:   _amountCtrl,
                    keyboardType: TextInputType.number,
                    style:        const TextStyle(color: Colors.white),
                    onChanged:    (_) => setState(() => _error = null),
                    decoration: InputDecoration(
                      hintText:    'e.g. 50000 (multiples of 100)',
                      hintStyle:   const TextStyle(color: Colors.white24),
                      filled:      true,
                      fillColor:   const Color(0xFF2D1B4E),
                      border:      OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide:   BorderSide.none,
                      ),
                      suffixText: '💎',
                      suffixStyle: const TextStyle(
                          color: Color(0xFF3498DB), fontSize: 16),
                    ),
                  ),

                  // Preview
                  if (_amountCtrl.text.isNotEmpty && _coinsPreview > 0) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1A3A2A),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                            color: const Color(0xFF27AE60).withOpacity(0.3)),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            'You will receive: $_coinsPreview 🪙 coins',
                            style: const TextStyle(
                                color: Color(0xFF27AE60),
                                fontWeight: FontWeight.bold,
                                fontSize: 13),
                          ),
                        ],
                      ),
                    ),
                  ],

                  // Error
                  if (_error != null) ...[
                    const SizedBox(height: 8),
                    Text(_error!,
                        style: const TextStyle(
                            color: Color(0xFFE74C3C), fontSize: 12)),
                  ],

                  const SizedBox(height: 14),

                  // Quick amount buttons
                  Wrap(
                    spacing: 8,
                    children: [50000, 100000, 200000, 500000, 1000000].map((amt) {
                      return GestureDetector(
                        onTap: () => setState(() {
                          _amountCtrl.text = amt.toString();
                          _error = null;
                        }),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            color: const Color(0xFF2D1B4E),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                                color: const Color(0xFF6C3483), width: 1),
                          ),
                          child: Text('$amt 💎',
                              style: const TextStyle(
                                  color: Colors.white70, fontSize: 12)),
                        ),
                      );
                    }).toList(),
                  ),

                  const SizedBox(height: 14),

                  SizedBox(
                    width: double.infinity,
                    height: 46,
                    child: ElevatedButton(
                      onPressed: _exchanging
                          ? null
                          : () => _exchange(balance),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF9B59B6),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      child: _exchanging
                          ? const SizedBox(width: 20, height: 20,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: Colors.white))
                          : const Text('Exchange Now',
                              style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold)),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // ── How to earn ────────────────────────────────────────────────
            const Text('How to earn Diamonds',
                style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            for (final item in [
              ('🎁', 'Receive gifts',
                  'Viewers send gifts → you earn diamonds'),
              ('📺', 'Go live 40+ mins',
                  'Stream for 40+ minutes → earn 5,000 💎 daily bonus'),
              ('👑', 'Top host bonus',
                  'Reach top rankings for weekly bonuses'),
            ])
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color:        const Color(0xFF1A1035),
                    borderRadius: BorderRadius.circular(12),
                    border:       Border.all(color: const Color(0xFF2D1B4E)),
                  ),
                  child: Row(children: [
                    Text(item.$1,
                        style: const TextStyle(fontSize: 24)),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(item.$2,
                              style: const TextStyle(
                                  color:      Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize:   14)),
                          Text(item.$3,
                              style: const TextStyle(
                                  color: Colors.white54, fontSize: 12)),
                        ],
                      ),
                    ),
                  ]),
                ),
              ),

            const SizedBox(height: 20),
          ],
        );
      },
    );
  }
}