import 'package:flutter/material.dart';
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
  }

  @override
  void dispose() {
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

class _CoinsTab extends StatelessWidget {
  const _CoinsTab();

  static final _packages = [
    CoinPackage(id: 1, name: 'Starter',   coinAmount: 100,   bonusCoins: 0,    priceUsd: 0.99,  storeProductId: 'coins_100'),
    CoinPackage(id: 2, name: 'Basic',     coinAmount: 500,   bonusCoins: 50,   priceUsd: 4.99,  storeProductId: 'coins_500'),
    CoinPackage(id: 3, name: 'Popular',   coinAmount: 1000,  bonusCoins: 150,  priceUsd: 9.99,  storeProductId: 'coins_1000'),
    CoinPackage(id: 4, name: 'Value',     coinAmount: 2000,  bonusCoins: 400,  priceUsd: 19.99, storeProductId: 'coins_2000'),
    CoinPackage(id: 5, name: 'Premium',   coinAmount: 5000,  bonusCoins: 1200, priceUsd: 49.99, storeProductId: 'coins_5000'),
    CoinPackage(id: 6, name: 'King Pack', coinAmount: 10000, bonusCoins: 3000, priceUsd: 99.99, storeProductId: 'coins_10000'),
  ];

  static const _badges = <int, String>{3: 'POPULAR', 6: 'BEST VALUE'};
  static const _icons  = <int, String>{1: '🪙', 2: '💫', 3: '⭐', 4: '🌟', 5: '👑', 6: '💎'};

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      padding:     const EdgeInsets.all(16),
      itemCount:   _packages.length,
      itemBuilder: (_, i) {
        final pkg      = _packages[i];
        final badge    = _badges[pkg.id];
        final hasBadge = badge != null;
        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
            color:        const Color(0xFF1A1035),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: hasBadge
                  ? const Color(0xFFFFD700)
                  : const Color(0xFF2D1B4E),
              width: hasBadge ? 1.5 : 1,
            ),
          ),
          child: ListTile(
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            leading: Text(
              _icons[pkg.id] ?? '🪙',
              style: const TextStyle(fontSize: 32),
            ),
            title: Row(
              children: [
                Text(
                  pkg.name,
                  style: const TextStyle(
                    color:      Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                if (hasBadge) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color:        const Color(0xFFFFD700),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      badge,
                      style: const TextStyle(
                        color:      Colors.black,
                        fontSize:   9,
                        fontWeight: FontWeight.w300,
                      ),
                    ),
                  ),
                ],
              ],
            ),
            subtitle: RichText(
              text: TextSpan(
                children: [
                  TextSpan(
                    text:  '${pkg.coinAmount} coins',
                    style: const TextStyle(
                      color:      Color(0xFFFFD700),
                      fontSize:   14,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  if (pkg.bonusCoins > 0)
                    TextSpan(
                      text:  ' + ${pkg.bonusCoins} bonus',
                      style: const TextStyle(
                          color: Color(0xFF27AE60), fontSize: 12),
                    ),
                ],
              ),
            ),
            trailing: ElevatedButton(
              onPressed: () {},
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                    horizontal: 14, vertical: 10),
              ),
              child: Text(
                '\$${pkg.priceUsd.toStringAsFixed(2)}',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ),
        );
      },
    );
  }
}

// ── Diamonds tab ──────────────────────────────────────────────────────────────

class _DiamondsTab extends StatefulWidget {
  const _DiamondsTab();

  @override
  State<_DiamondsTab> createState() => _DiamondsTabState();
}

class _DiamondsTabState extends State<_DiamondsTab> {
  @override
  void initState() {
    super.initState();
    // Refresh user data to get latest diamond balance
    context.read<AuthBloc>().add(RefreshUserEvent());
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Balance card
        Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF2D1B4E), Color(0xFF1A0A2E)],
            ),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFF6C3483)),
          ),
          child: Column(
            children: [
              const Text('💎 Diamond Balance',
                  style: TextStyle(color: Colors.white70)),
              const SizedBox(height: 8),
              BlocBuilder<AuthBloc, AuthState>(
                builder: (ctx, authState) {
                  final balance = authState is AuthAuthenticated
                      ? authState.user.diamondBalance
                      : 0;
                  // Rate: 100,000 diamonds = 900 BDT ≈ \$8.18 USD
                  final usd = (balance / 100000) * 8.18;
                  return Column(
                    children: [
                      Text(
                        _fmt(balance),
                        style: const TextStyle(
                          color:      Color(0xFF3498DB),
                          fontSize:   40,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '≈ \$${usd.toStringAsFixed(2)} USD',
                        style: const TextStyle(
                            color: Colors.white54, fontSize: 13)),
                      const SizedBox(height: 2),
                      const Text(
                        '100K diamonds = \$8.18 USD',
                        style: TextStyle(
                            color: Colors.white24, fontSize: 11)),
                    ],
                  );
                },
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () => _showWithdraw(context),
                  child: const Text('Withdraw Diamonds'),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        const Text('How to earn Diamonds',
            style: TextStyle(
              color:      Colors.white,
              fontSize:   16,
              fontWeight: FontWeight.bold,
            )),
        const SizedBox(height: 12),
        for (final item in [
          ('🎁', 'Receive gifts',    'Viewers send gifts → you earn diamonds'),
          ('📺', 'Go live',          'Stream regularly to earn bonus diamonds'),
          ('👑', 'Top host bonus',   'Reach top rankings for weekly bonuses'),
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
              child: Row(
                children: [
                  Text(item.$1,
                      style: const TextStyle(fontSize: 24)),
                  const SizedBox(width: 14),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(item.$2,
                          style: const TextStyle(
                            color:      Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize:   14,
                          )),
                      Text(item.$3,
                          style: const TextStyle(
                              color: Colors.white54, fontSize: 12)),
                    ],
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  void _showWithdraw(BuildContext context) {
    String? method;
    showModalBottomSheet(
      context:            context,
      backgroundColor:    const Color(0xFF1A0A2E),
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(ctx).viewInsets.bottom,
          left:   20,
          right:  20,
          top:    20,
        ),
        child: StatefulBuilder(builder: (ctx, setSt) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Withdraw Diamonds',
                style: TextStyle(
                  color:      Colors.white,
                  fontSize:   18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                keyboardType: TextInputType.number,
                style:        const TextStyle(color: Colors.white),
                decoration:   const InputDecoration(
                  labelText: 'Diamond amount (min 1000)',
                ),
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<String>(
                value:         method,
                dropdownColor: const Color(0xFF1A1035),
                style:         const TextStyle(color: Colors.white),
                decoration:    const InputDecoration(
                  labelText: 'Payment method',
                ),
                items: const [
                  DropdownMenuItem(value: 'paypal',        child: Text('PayPal')),
                  DropdownMenuItem(value: 'bank_transfer', child: Text('Bank Transfer')),
                  DropdownMenuItem(value: 'crypto',        child: Text('Crypto')),
                ],
                onChanged: (v) => setSt(() => method = v),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Submit Request'),
                ),
              ),
              const SizedBox(height: 32),
            ],
          );
        }),
      ),
    );
  }
}
