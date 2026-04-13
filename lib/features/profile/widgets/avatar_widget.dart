import 'package:flutter/material.dart';

class AvatarWidget extends StatelessWidget {
  final String? avatarUrl;
  final String? frameUrl;
  final bool isMe;
  final bool isUploading;
  final VoidCallback? onTap;

  const AvatarWidget({
    super.key,
    required this.avatarUrl,
    required this.frameUrl,
    required this.isMe,
    required this.isUploading,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Stack(
        clipBehavior: Clip.none,
        children: [

          /// Avatar
          Container(
            width: 88,
            height: 88,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: const Color(0xFFFFD700),
                width: 3,
              ),
              color: const Color(0xFF2D1B4E),
              image: avatarUrl != null && !isUploading
                  ? DecorationImage(
                      image: NetworkImage(avatarUrl!),
                      fit: BoxFit.cover,
                    )
                  : null,
            ),
            child: isUploading
                ? const Center(
                    child: CircularProgressIndicator(
                      color: Color(0xFFFFD700),
                      strokeWidth: 2,
                    ),
                  )
                : avatarUrl == null
                    ? const Icon(
                        Icons.person,
                        size: 44,
                        color: Colors.white38,
                      )
                    : null,
          ),

          /// Camera button
          if (isMe && !isUploading)
            Positioned(
              bottom: 0,
              right: 0,
              child: Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  color: const Color(0xFFFFD700),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: const Color(0xFF0F0A1A),
                    width: 2,
                  ),
                ),
                child: const Icon(
                  Icons.camera_alt,
                  color: Colors.black,
                  size: 14,
                ),
              ),
            ),
        ],
      ),
    );
  }
}