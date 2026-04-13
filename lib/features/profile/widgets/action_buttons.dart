import 'package:flutter/material.dart';

class ActionButtons extends StatelessWidget {
  final bool isFollowing;
  final VoidCallback onFollow;

  const ActionButtons({
    super.key,
    required this.isFollowing,
    required this.onFollow,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [

        /// Follow button
        GestureDetector(
          onTap: onFollow,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding:
                const EdgeInsets.symmetric(horizontal: 20, vertical: 9),
            decoration: BoxDecoration(
              color: isFollowing
                  ? Colors.transparent
                  : const Color(0xFFFFD700),
              border: Border.all(
                color: isFollowing
                    ? const Color(0xFF6C3483)
                    : const Color(0xFFFFD700),
              ),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              isFollowing ? 'Following' : 'Follow',
              style: TextStyle(
                color: isFollowing ? Colors.white70 : Colors.black,
                fontWeight: FontWeight.bold,
                fontSize: 13,
              ),
            ),
          ),
        ),

        const SizedBox(width: 8),

        /// Message button
        Container(
          padding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
          decoration: BoxDecoration(
            border: Border.all(color: const Color(0xFF6C3483)),
            borderRadius: BorderRadius.circular(20),
          ),
          child: const Text(
            'Message',
            style: TextStyle(
              color: Colors.white70,
              fontSize: 13,
            ),
          ),
        ),
      ],
    );
  }
}