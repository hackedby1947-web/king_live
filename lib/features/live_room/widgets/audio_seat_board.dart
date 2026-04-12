import 'package:flutter/material.dart';
import '../../../core/models/room_seat.dart';

class AudioSeatBoard extends StatelessWidget {
  final List<RoomSeat> seats;
  final String currentUserId;
  final bool isHost;
  final ValueChanged<int> onSeatTap;

  const AudioSeatBoard({
    super.key,
    required this.seats,
    required this.currentUserId,
    required this.isHost,
    required this.onSeatTap,
  });

  @override
  Widget build(BuildContext context) {
    const cols = 4;
    final rows = (seats.length / cols).ceil();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Column(
        children: [
          for (int r = 0; r < rows; r++)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  for (int c = 0; c < cols; c++)
                    if (r * cols + c < seats.length)
                      _SeatTile(
                        seat: seats[r * cols + c],
                        currentUserId: currentUserId,
                        onTap: () => onSeatTap(r * cols + c),
                      )
                    else
                      const SizedBox(width: 64),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _SeatTile extends StatelessWidget {
  final RoomSeat seat;
  final String currentUserId;
  final VoidCallback onTap;

  const _SeatTile({
    required this.seat,
    required this.currentUserId,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isMe       = seat.userId == currentUserId;
    final isOccupied = seat.userId != null;

    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Stack(
            alignment: Alignment.center,
            children: [

              /// Avatar container
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isOccupied
                      ? null
                      : const Color(0xFF2D1B4E).withOpacity(0.6),

                  image: isOccupied && seat.avatarUrl != null
                      ? DecorationImage(
                          image: NetworkImage(seat.avatarUrl!),
                          fit: BoxFit.cover,
                        )
                      : null,

                  border: Border.all(
                    color: isMe
                        ? const Color(0xFFFFD700)
                        : seat.isLocked
                            ? Colors.white24
                            : const Color(0xFF6C3483).withOpacity(0.5),
                    width: isMe ? 2 : 1,
                  ),
                ),

                child: !isOccupied
                    ? Icon(
                        seat.isLocked ? Icons.lock : Icons.add,
                        color: seat.isLocked
                            ? Colors.white24
                            : const Color(0xFF9B59B6),
                        size: 22,
                      )
                    : null,
              ),

              /// Mic muted icon
              if (isOccupied && seat.isMuted)
                Container(
                  padding: const EdgeInsets.all(3),
                  decoration: const BoxDecoration(
                    color: Color(0xFFE74C3C),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.mic_off,
                    size: 10,
                    color: Colors.white,
                  ),
                ),

              /// Speaking animation
              if (isOccupied && seat.isSpeaking && !seat.isMuted)
                Positioned.fill(
                  child: _PulseRing(),
                ),
            ],
          ),

          const SizedBox(height: 4),

          /// Username
          SizedBox(
            width: 56,
            child: Text(
              seat.username ??
                  (seat.isLocked ? 'Locked' : 'Seat ${seat.index + 1}'),
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: isMe
                    ? const Color(0xFFFFD700)
                    : Colors.white70,
                fontSize: 10,
                fontWeight: isMe ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ),

          /// Gift coins
          if (isOccupied && seat.giftCoins > 0)
            Container(
              margin: const EdgeInsets.only(top: 2),
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.black.withOpacity(0.4),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text("🪙", style: TextStyle(fontSize: 9)),
                  const SizedBox(width: 2),
                  Text(
                    seat.giftCoins.toString(),
                    style: const TextStyle(
                      fontSize: 9,
                      color: Color(0xFFFFD700),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _PulseRing extends StatefulWidget {
  @override
  State<_PulseRing> createState() => _PulseRingState();
}

class _PulseRingState extends State<_PulseRing>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _scale;

  @override
  void initState() {
    super.initState();

    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    )..repeat(reverse: true);

    _scale = Tween<double>(begin: 1.0, end: 1.15)
        .animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeInOut));
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _scale,
      builder: (_, __) => Transform.scale(
        scale: _scale.value,
        child: Container(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: const Color(0xFF27AE60).withOpacity(0.6),
              width: 2,
            ),
          ),
        ),
      ),
    );
  }
}