import 'package:flutter/material.dart';

class CoverPhoto extends StatelessWidget {
  final String? coverUrl;
  final bool isMe;
  final bool isUploading;
  final VoidCallback? onTap;

  const CoverPhoto({
    super.key,
    required this.coverUrl,
    required this.isMe,
    required this.isUploading,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Stack(
        fit: StackFit.expand,
        children: [

          /// Cover image
          coverUrl != null && coverUrl!.isNotEmpty
              ? Image.network(
                  coverUrl!,
                  fit: BoxFit.cover,
                )
              : Container(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        Color(0xFF2D1B4E),
                        Color(0xFF1A0A2E),
                      ],
                    ),
                  ),
                ),

          /// Uploading overlay
          if (isUploading)
            Container(
              color: Colors.black54,
              child: const Center(
                child: CircularProgressIndicator(
                  color: Color(0xFFFFD700),
                ),
              ),
            ),

          /// Edit hint
          if (isMe && !isUploading)
            Positioned(
              bottom: 12,
              right: 12,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: Colors.black54,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.camera_alt,
                        color: Colors.white70, size: 14),
                    SizedBox(width: 4),
                    Text(
                      'Change Cover',
                      style:
                          TextStyle(color: Colors.white70, fontSize: 11),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}