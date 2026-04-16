import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../bloc/live_room_bloc.dart';

class SeatRequestDialog extends StatelessWidget {
  final SeatRequest request;

  const SeatRequestDialog({super.key, required this.request});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin:  const EdgeInsets.symmetric(horizontal: 20),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color:        const Color(0xFF1A0A2E),
        borderRadius: BorderRadius.circular(20),
        border:       Border.all(color: const Color(0xFF6C3483)),
        boxShadow: [
          BoxShadow(
            color:       Colors.black.withOpacity(0.5),
            blurRadius:  20,
            spreadRadius: 5,
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Avatar
          CircleAvatar(
            radius: 30,
            backgroundImage: request.avatarUrl != null
                ? CachedNetworkImageProvider(request.avatarUrl!)
                : null,
            backgroundColor: const Color(0xFF2D1B4E),
            child: request.avatarUrl == null
                ? Text(
                    request.username.isNotEmpty
                        ? request.username[0].toUpperCase()
                        : '?',
                    style: const TextStyle(
                      fontSize:   22,
                      color:      Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  )
                : null,
          ),
          const SizedBox(height: 12),
          Text(
            request.username,
            style: const TextStyle(
              color:      Colors.white,
              fontSize:   16,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'wants to join Seat #${request.seatIndex + 1}',
            style: const TextStyle(color: Colors.white60, fontSize: 13),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () {
                    Navigator.of(context).pop();
                    context.read<LiveRoomBloc>().add(
                          SeatRequestApproveEvent(
                            userId:    request.userId,
                            seatIndex: request.seatIndex,
                            accepted:  false,
                          ),
                        );
                  },
                  style: OutlinedButton.styleFrom(
                    side:            const BorderSide(color: Colors.white24),
                    foregroundColor: Colors.white54,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                  ),
                  child: const Text('Decline'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.of(context).pop();
                    context.read<LiveRoomBloc>().add(
                          SeatRequestApproveEvent(
                            userId:    request.userId,
                            seatIndex: request.seatIndex,
                            accepted:  true,
                          ),
                        );
                  },
                  style: ElevatedButton.styleFrom(
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                  ),
                  child: const Text('Accept'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
