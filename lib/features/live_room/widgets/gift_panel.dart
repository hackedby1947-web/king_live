import '../../../core/models/pk_session.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../bloc/live_room_bloc.dart';

class GiftPanel extends StatefulWidget {
  final String    roomId;
  final int       hostUserId;
  final PkSession? pkSession;
  final String?   currentRoomId;

  const GiftPanel({
    super.key,
    required this.roomId,
    required this.hostUserId,
    this.pkSession,
    this.currentRoomId,
  });

  @override
  State<GiftPanel> createState() => _GiftPanelState();
}

class _GiftPanelState extends State<GiftPanel> {

  String _category = 'all';
  int _giftId = -1;
  int _qty = 1;

  final Set<String> _selectedUsers = {};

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

            /// drag handle
            Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.symmetric(vertical: 10),
              decoration: BoxDecoration(
                color: Colors.white24,
                borderRadius: BorderRadius.circular(2),
              ),
            ),

            /// gift categories
            SizedBox(
              height: 36,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                children: categories.map((cat) {

                  final selected = _category == cat;

                  return GestureDetector(
                    onTap: () => setState(() => _category = cat),
                    child: Container(
                      margin: const EdgeInsets.only(right: 8),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 6),
                      decoration: BoxDecoration(
                        color: selected
                            ? const Color(0xFFFFD700)
                            : Colors.white10,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Text(
                        cat,
                        style: TextStyle(
                          color: selected ? Colors.black : Colors.white70,
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  );

                }).toList(),
              ),
            ),

            const SizedBox(height: 12),

            /// broadcaster selector
            SizedBox(
              height: 84,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                children: [

                  /// PK MODE — show both battlers
                  if (widget.pkSession != null) ...[
                    _buildBroadcaster(
                      userId: widget.pkSession!.roomAAgoraUid.toString(),
                      name:   widget.pkSession!.roomAName,
                      avatar: widget.pkSession!.roomAAvatar,
                      isHost: true,
                      badge:  '⚔️ A',
                    ),
                    _buildBroadcaster(
                      userId: widget.pkSession!.roomBAgoraUid.toString(),
                      name:   widget.pkSession!.roomBName,
                      avatar: widget.pkSession!.roomBAvatar,
                      isHost: true,
                      badge:  '⚔️ B',
                    ),
                  ] else ...[
                  /// HOST
                  _buildBroadcaster(
                    userId: widget.hostUserId.toString(),
                    name: state.host?['username'] ?? 'Host',
                    avatar: state.host?['avatar_url'],
                    isHost: true,
                  ),

                  /// AUDIO PARTY SEATS
                  ...state.seats
                      .where((s) =>
                          s.userId != null &&
                          s.userId != widget.hostUserId.toString())
                      .map((s) => _buildBroadcaster(
                            userId: s.userId!,
                            name: s.username ?? 'User',
                            avatar: s.avatarUrl,
                          )),
                  ],
                ],
              ),
            ),

            const SizedBox(height: 8),

            /// gift grid
            SizedBox(
              height: 200,
              child: GridView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                gridDelegate:
                    const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 5,
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  childAspectRatio: 0.75,
                ),
                itemCount: filtered.length,
                itemBuilder: (_, i) {

                  final g = filtered[i];
                  final selected = _giftId == g.id;

                  return GestureDetector(
                    onTap: () => setState(() => _giftId = g.id),
                    child: Column(
                      children: [

                        Container(
                          width: 52,
                          height: 52,
                          decoration: BoxDecoration(
                            color: Colors.white10,
                            borderRadius: BorderRadius.circular(10),
                            border: selected
                                ? Border.all(
                                    color: const Color(0xFFFFD700),
                                    width: 2)
                                : null,
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: g.thumbnailUrl.isNotEmpty
                                ? Image.network(g.thumbnailUrl,
                                    fit: BoxFit.cover)
                                : const Icon(
                                    Icons.card_giftcard,
                                    color: Color(0xFF9B59B6),
                                  ),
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
                            const Text("🪙", style: TextStyle(fontSize: 9)),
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

            /// bottom controls
            Padding(
              padding: EdgeInsets.fromLTRB(
                16,
                8,
                16,
                MediaQuery.of(context).padding.bottom + 12,
              ),
              child: Row(
                children: [

                  /// quantity buttons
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

                  /// coin balance
                  Text(
                    '🪙 ${state.userCoinBalance}',
                    style: const TextStyle(
                        color: Color(0xFFFFD700), fontSize: 13),
                  ),

                  const SizedBox(width: 12),

                  /// send button
                  GestureDetector(
                    onTap: _giftId != -1 && _selectedUsers.isNotEmpty
                        ? () {

                            for (final uid in _selectedUsers) {
                              context.read<LiveRoomBloc>().add(
                                    SendGiftEvent(
                                      roomId: widget.roomId,
                                      giftId: _giftId,
                                      targetUserId: int.parse(uid),
                                      quantity: _qty,
                                    ),
                                  );
                            }

                            Navigator.pop(context);
                          }
                        : null,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 24, vertical: 10),
                      decoration: BoxDecoration(
                        gradient: _giftId != -1 && _selectedUsers.isNotEmpty
                            ? const LinearGradient(colors: [
                                Color(0xFFFFD700),
                                Color(0xFFFFA500),
                              ])
                            : null,
                        color: _giftId == -1 || _selectedUsers.isEmpty
                            ? Colors.white12
                            : null,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        'Send',
                        style: TextStyle(
                          color:
                              _giftId != -1 ? Colors.black : Colors.white38,
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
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

  /// broadcaster widget
  Widget _buildBroadcaster({
    required String userId,
    required String name,
    String? avatar,
    bool    isHost = false,
    String? badge,           // e.g. '⚔️ A' for PK mode
  }) {

    final selected = _selectedUsers.contains(userId);

    return GestureDetector(
      onTap: () {
        setState(() {
          if (selected) {
            _selectedUsers.remove(userId);
          } else {
            _selectedUsers.add(userId);
          }
        });
      },
      child: Container(
        width: 68,
        margin: const EdgeInsets.only(right: 12),
        child: Column(
          children: [

            Stack(
              children: [

                if (badge != null)
                  Positioned(
                    top: 0, right: 0,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                      decoration: BoxDecoration(
                        color: const Color(0xFF9B59B6),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(badge,
                          style: const TextStyle(fontSize: 8, color: Colors.white)),
                    ),
                  ),

                Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: selected
                          ? const Color(0xFFFFD700)
                          : Colors.white24,
                      width: selected ? 3 : 1.5,
                    ),
                    boxShadow: selected
                        ? const [
                            BoxShadow(
                              color: Color(0x55FFD700),
                              blurRadius: 10,
                              spreadRadius: 1,
                            )
                          ]
                        : [],
                  ),
                  child: CircleAvatar(
                    radius: 26,
                    backgroundImage:
                        avatar != null ? NetworkImage(avatar) : null,
                    backgroundColor: Colors.white10,
                  ),
                ),

                if (isHost)
                  const Positioned(
                    top: -2,
                    right: -2,
                    child: Icon(
                      Icons.workspace_premium,
                      size: 16,
                      color: Color(0xFFFFD700),
                    ),
                  ),

                if (selected)
                  const Positioned(
                    bottom: -2,
                    right: -2,
                    child: Icon(
                      Icons.check_circle,
                      size: 18,
                      color: Color(0xFFFFD700),
                    ),
                  ),

              ],
            ),

            const SizedBox(height: 6),

            Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                  fontSize: 11, color: Colors.white70),
            )

          ],
        ),
      ),
    );
  }
}