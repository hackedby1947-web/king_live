import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/api/post_api.dart';
import '../../core/di/injection.dart';
import '../auth/bloc/auth_bloc.dart';

class CreatePostScreen extends StatefulWidget {
  const CreatePostScreen({super.key});

  @override
  State<CreatePostScreen> createState() => _CreatePostScreenState();
}

class _CreatePostScreenState extends State<CreatePostScreen> {
  final _api        = getIt<PostApi>();
  final _picker     = ImagePicker();
  final _captionCtrl = TextEditingController();

  List<File>   _selectedFiles  = [];
  List<String> _uploadedUrls   = [];
  bool         _uploading      = false;
  bool         _posting        = false;
  String?      _error;

  @override
  void dispose() {
    _captionCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickImages() async {
    final results = await _picker.pickMultiImage(imageQuality: 85);
    if (results.isEmpty) return;
    final newFiles = results.map((x) => File(x.path)).toList();
    setState(() {
      _selectedFiles.addAll(newFiles);
      _uploadedUrls.addAll(List.filled(newFiles.length, ''));
    });
  }

  Future<void> _removeImage(int index) async {
    setState(() {
      _selectedFiles.removeAt(index);
      _uploadedUrls.removeAt(index);
    });
  }

  Future<void> _post() async {
    if (_captionCtrl.text.trim().isEmpty && _selectedFiles.isEmpty) {
      setState(() => _error = 'Add a caption or image.');
      return;
    }

    setState(() { _posting = true; _error = null; _uploading = true; });

    try {
      // Upload all images first
      final media = <Map<String, String>>[];
      for (int i = 0; i < _selectedFiles.length; i++) {
        if (_uploadedUrls[i].isEmpty) {
          final url = await _api.uploadMedia(_selectedFiles[i]);
          _uploadedUrls[i] = url;
        }
        media.add({'url': _uploadedUrls[i], 'type': 'image'});
      }

      setState(() => _uploading = false);

      await _api.createPost(
        caption: _captionCtrl.text.trim().isEmpty
            ? null
            : _captionCtrl.text.trim(),
        media: media,
      );

      if (mounted) context.pop(true);
    } catch (e) {
      setState(() {
        _error   = e.toString().replaceAll('Exception: ', '');
        _posting = false;
        _uploading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = context.read<AuthBloc>().state is AuthAuthenticated
        ? (context.read<AuthBloc>().state as AuthAuthenticated).user
        : null;

    return Scaffold(
      backgroundColor: const Color(0xFF0F0A1A),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0F0A1A),
        elevation:       0,
        leading: IconButton(
          icon:      const Icon(Icons.close, color: Colors.white),
          onPressed: () => context.pop(),
        ),
        title: const Text('New Post',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: TextButton(
              onPressed: _posting ? null : _post,
              child: _posting
                  ? const SizedBox(
                      width: 18, height: 18,
                      child: CircularProgressIndicator(
                          color: Color(0xFFFFD700), strokeWidth: 2))
                  : const Text('Post',
                      style: TextStyle(
                          color:      Color(0xFFFFD700),
                          fontWeight: FontWeight.bold,
                          fontSize:   15)),
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // User info
            if (user != null)
              Row(
                children: [
                  CircleAvatar(
                    radius:          20,
                    backgroundColor: const Color(0xFF2D1B4E),
                    backgroundImage: user.avatarUrl != null
                        ? CachedNetworkImageProvider(user.avatarUrl!)
                        : null,
                    child: user.avatarUrl == null
                        ? Text(user.username.substring(0, 1).toUpperCase(),
                            style: const TextStyle(color: Colors.white))
                        : null,
                  ),
                  const SizedBox(width: 10),
                  Text(
                    user.displayName ?? user.username,
                    style: const TextStyle(
                        color:      Colors.white,
                        fontWeight: FontWeight.bold),
                  ),
                ],
              ),
            const SizedBox(height: 16),

            // Error
            if (_error != null)
              Container(
                margin:  const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color:        const Color(0xFFE74C3C).withOpacity(0.15),
                  borderRadius: BorderRadius.circular(8),
                  border:       Border.all(
                      color: const Color(0xFFE74C3C).withOpacity(0.3)),
                ),
                child: Text(_error!,
                    style: const TextStyle(
                        color: Color(0xFFE74C3C), fontSize: 13)),
              ),

            // Caption input
            TextField(
              controller:  _captionCtrl,
              style:       const TextStyle(color: Colors.white, fontSize: 15),
              maxLines:    6,
              minLines:    3,
              maxLength:   2000,
              decoration:  const InputDecoration(
                hintText:      "What's on your mind?",
                hintStyle:     TextStyle(color: Colors.white24),
                border:        InputBorder.none,
                counterStyle:  TextStyle(color: Colors.white24),
              ),
            ),
            const SizedBox(height: 12),

            // Image preview grid
            if (_selectedFiles.isNotEmpty) ...[
              GridView.builder(
                shrinkWrap:  true,
                physics:     const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount:   3,
                  crossAxisSpacing: 6,
                  mainAxisSpacing:  6,
                ),
                itemCount: _selectedFiles.length,
                itemBuilder: (_, i) => Stack(
                  fit: StackFit.expand,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.file(_selectedFiles[i], fit: BoxFit.cover),
                    ),
                    Positioned(
                      top: 4, right: 4,
                      child: GestureDetector(
                        onTap: () => _removeImage(i),
                        child: Container(
                          padding:    const EdgeInsets.all(3),
                          decoration: const BoxDecoration(
                            color:  Colors.black54,
                            shape:  BoxShape.circle,
                          ),
                          child: const Icon(Icons.close,
                              color: Colors.white, size: 14),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],

            // Upload progress
            if (_uploading)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(
                  children: const [
                    SizedBox(
                      width: 16, height: 16,
                      child: CircularProgressIndicator(
                          color: Color(0xFFFFD700), strokeWidth: 2),
                    ),
                    SizedBox(width: 10),
                    Text('Uploading images…',
                        style: TextStyle(color: Colors.white54, fontSize: 13)),
                  ],
                ),
              ),

            const Divider(color: Color(0xFF2D1B4E)),
            const SizedBox(height: 8),

            // Add photo button
            GestureDetector(
              onTap: _pickImages,
              child: Container(
                padding: const EdgeInsets.symmetric(
                    vertical: 12, horizontal: 16),
                decoration: BoxDecoration(
                  color:        const Color(0xFF1A1035),
                  borderRadius: BorderRadius.circular(10),
                  border:       Border.all(color: const Color(0xFF2D1B4E)),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.photo_library_outlined,
                        color: Color(0xFF3498DB), size: 22),
                    SizedBox(width: 10),
                    Text('Add Photos',
                        style: TextStyle(
                            color: Colors.white, fontSize: 14)),
                    Spacer(),
                    Icon(Icons.add, color: Colors.white38, size: 18),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
