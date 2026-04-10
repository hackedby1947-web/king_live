import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../bloc/live_room_bloc.dart';

class GiftPanel extends StatefulWidget {
  final String roomId;
  final int hostUserId;

  const GiftPanel({
    super.key,
    required this.roomId,
    required this.hostUserId,
  });

  @override
  State<GiftPanel> createState() => _GiftPanelState();
}

class _GiftPanelState extends State<GiftPanel> {
  String _category = 'all';
  int    _giftId   = -1;
  int    _qty      = 1;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<LiveRoomBloc, LiveRoomState>(
      builder: (context, state) {
        final gifts = state.availableGifts;
        final filtered = _category == 'all'
            ? gifts
            : gifts.where((g) => g.category == _category).toList();

        final categories = <String>{
          'all',
          ...gifts.map((g) => g.category),
        };

        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Handle
            Container(
              width:  40,
              height: 4,
              margin: const EdgeInsets.symmetric(vertical: 10),
              decoration: BoxDecoration(
                color:        Colors.white24,
                borderRadius: BorderRadius.circular(2),
              ),
            ),

            // Category tabs
            SizedBox(
              height: 36,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                children: categories.map((cat) {
                  final isSelected = _category == cat;
                  return GestureDetector(
                    onTap: () => setState(() => _category = cat),
                    child: Container(
                      margin: const EdgeInsets.only(right: 8),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 6),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? const Color(0xFFFFD700)
                            : Colors.white10,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Text(
                        cat[0].toUpperCase() + cat.substring(1),
                        style: TextStyle(
                          color: isSelected ? Colors.black : Colors.white70,
                          fontSize:   12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),

            const SizedBox(height: 8),

            // Gift grid
            SizedBox(
              height: 200,
              child: GridView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                gridDelegate:
                    const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount:    5,
                  mainAxisSpacing:   8,
                  crossAxisSpacing:  8,
                  childAspectRatio:  0.75,
                ),
                itemCount: filtered.length,
                itemBuilder: (_, i) {
                  final g          = filtered[i];
                  final isSelected = _giftId == g.id;
                  return GestureDetector(
                    onTap: () => setState(() => _giftId = g.id),
                    child: Column(
                      children: [
                        Container(
                          width:  52,
                          height: 52,
                          decoration: BoxDecoration(
                            color:        Colors.white10,
                            borderRadius: BorderRadius.circular(10),
                            border: isSelected
                                ? Border.all(
                                    color: const Color(0xFFFFD700),
                                    width: 2,
                                  )
                                : null,
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: g.thumbnailUrl.isNotEmpty
                                ? Image.network(g.thumbnailUrl, fit: BoxFit.cover)
                                : const Icon(Icons.card_giftcard,
                                    color: Color(0xFF9B59B6)),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          g.name,
                          style: const TextStyle(
                              color: Colors.white70, fontSize: 9),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                        ),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Text('🪙',
                                style: TextStyle(fontSize: 9)),
                            Text(
                              '${g.coinPrice}',
                              style: const TextStyle(
                                  color: Color(0xFFFFD700), fontSize: 9),
                            ),
                          ],
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),

            // Bottom row
            Padding(
              padding: EdgeInsets.fromLTRB(
                16,
                8,
                16,
                MediaQuery.of(context).padding.bottom + 12,
              ),
              child: Row(
                children: [
                  // Quantity buttons
                  for (final q in [1, 10, 99])
                    GestureDetector(
                      onTap: () => setState(() => _qty = q),
                      child: Container(
                        margin: const EdgeInsets.only(right: 6),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: _qty == q
                              ? const Color(0xFF6C3483)
                              : Colors.white10,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '×$q',
                          style: const TextStyle(
                              color: Colors.white, fontSize: 12),
                        ),
                      ),
                    ),

                  const Spacer(),

                  // Balance
                  Text(
                    '🪙 ${state.userCoinBalance}',
                    style: const TextStyle(
                        color: Color(0xFFFFD700), fontSize: 13),
                  ),
                  const SizedBox(width: 12),

                  // Send button
                  GestureDetector(
                    onTap: _giftId != -1
                        ? () {
                            context.read<LiveRoomBloc>().add(SendGiftEvent(
                                  roomId:       widget.roomId,
                                  giftId:       _giftId,
                                  targetUserId: widget.hostUserId,
                                  quantity:     _qty,
                                ));
                            Navigator.pop(context);
                          }
                        : null,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 24, vertical: 10),
                      decoration: BoxDecoration(
                        gradient: _giftId != -1
                            ? const LinearGradient(colors: [
                                Color(0xFFFFD700),
                                Color(0xFFFFA500),
                              ])
                            : null,
                        color: _giftId == -1 ? Colors.white12 : null,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        'Send',
                        style: TextStyle(
                          color: _giftId != -1
                              ? Colors.black
                              : Colors.white38,
                          fontWeight: FontWeight.bold,
                          fontSize:   14,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
