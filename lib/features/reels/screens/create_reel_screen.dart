import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';
import 'package:video_player/video_player.dart';

import '../bloc/reel_bloc.dart';

class CreateReelScreen extends StatefulWidget {
  const CreateReelScreen({super.key});

  @override
  State<CreateReelScreen> createState() => _CreateReelScreenState();
}

class _CreateReelScreenState extends State<CreateReelScreen> {
  final _picker      = ImagePicker();
  final _titleCtrl   = TextEditingController();
  final _descCtrl    = TextEditingController();
  final _musicCtrl   = TextEditingController();

  File?                    _videoFile;
  File?                    _thumbnailFile;
  VideoPlayerController?   _previewCtrl;
  bool                     _previewing = false;

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descCtrl.dispose();
    _musicCtrl.dispose();
    _previewCtrl?.dispose();
    super.dispose();
  }

  Future<void> _pickVideo() async {
    final xFile = await _picker.pickVideo(
      source:          ImageSource.gallery,
      maxDuration:      const Duration(minutes: 3),
    );
    if (xFile == null) return;
    final file = File(xFile.path);

    _previewCtrl?.dispose();
    final ctrl = VideoPlayerController.file(file);
    await ctrl.initialize();

    setState(() {
      _videoFile    = file;
      _previewCtrl  = ctrl;
      _previewing   = true;
    });
    ctrl.play();
  }

  Future<void> _pickThumbnail() async {
    final xFile = await _picker.pickImage(
        source: ImageSource.gallery, imageQuality: 80);
    if (xFile == null) return;
    setState(() => _thumbnailFile = File(xFile.path));
  }

  void _upload() {
    if (_videoFile == null) return;
    context.read<ReelBloc>().add(UploadReelEvent(
      videoFile:     _videoFile!,
      thumbnailFile: _thumbnailFile,
      title:         _titleCtrl.text.trim().isEmpty ? null : _titleCtrl.text.trim(),
      description:   _descCtrl.text.trim().isEmpty ? null : _descCtrl.text.trim(),
      musicTitle:    _musicCtrl.text.trim().isEmpty ? null : _musicCtrl.text.trim(),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F0A1A),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1A0A2E),
        iconTheme: const IconThemeData(color: Colors.white),
        title: const Text('Create Reel',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
      ),
      body: BlocConsumer<ReelBloc, ReelState>(
        listenWhen: (p, c) =>
            p.uploadSuccess != c.uploadSuccess || p.uploadError != c.uploadError,
        listener: (context, state) {
          if (state.uploadSuccess) {
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
              content: Text('Reel uploaded successfully! 🎬'),
              backgroundColor: Color(0xFF27AE60),
            ));
            Navigator.pop(context);
          }
          if (state.uploadError != null) {
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(
              content: Text('Upload failed: ${state.uploadError}'),
              backgroundColor: const Color(0xFFE74C3C),
            ));
          }
        },
        builder: (context, state) {
          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              // Video picker
              GestureDetector(
                onTap: state.uploading ? null : _pickVideo,
                child: Container(
                  width:  double.infinity,
                  height: 300,
                  decoration: BoxDecoration(
                    color:        const Color(0xFF1A0A2E),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                        color: _videoFile != null
                            ? const Color(0xFF9B59B6)
                            : Colors.white24),
                  ),
                  child: _previewing && _previewCtrl != null
                      ? ClipRRect(
                          borderRadius: BorderRadius.circular(16),
                          child: FittedBox(
                            fit: BoxFit.cover,
                            child: SizedBox(
                              width:  _previewCtrl!.value.size.width,
                              height: _previewCtrl!.value.size.height,
                              child:  VideoPlayer(_previewCtrl!),
                            ),
                          ),
                        )
                      : Column(mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                          const Icon(Icons.video_library,
                              color: Color(0xFF9B59B6), size: 64),
                          const SizedBox(height: 12),
                          const Text('Tap to select video',
                              style: TextStyle(color: Colors.white70, fontSize: 15)),
                          const SizedBox(height: 4),
                          const Text('Max 3 minutes',
                              style: TextStyle(color: Colors.white38, fontSize: 12)),
                        ]),
                ),
              ),

              const SizedBox(height: 16),

              // Thumbnail
              Row(children: [
                Expanded(
                  child: GestureDetector(
                    onTap: state.uploading ? null : _pickThumbnail,
                    child: Container(
                      height: 80,
                      decoration: BoxDecoration(
                        color:        const Color(0xFF1A0A2E),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.white24),
                      ),
                      child: _thumbnailFile != null
                          ? ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: Image.file(_thumbnailFile!, fit: BoxFit.cover))
                          : const Column(mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.image_outlined,
                                    color: Colors.white54, size: 28),
                                SizedBox(height: 4),
                                Text('Thumbnail (optional)',
                                    style: TextStyle(
                                        color: Colors.white38, fontSize: 11)),
                              ]),
                    ),
                  ),
                ),
              ]),

              const SizedBox(height: 16),

              // Title
              _TextField(ctrl: _titleCtrl, hint: 'Title (optional)', maxLines: 1),
              const SizedBox(height: 12),

              // Description
              _TextField(ctrl: _descCtrl, hint: 'Description (optional)', maxLines: 3),
              const SizedBox(height: 12),

              // Music title
              _TextField(
                ctrl: _musicCtrl,
                hint: 'Music title (optional)',
                maxLines: 1,
                prefix: const Icon(Icons.music_note,
                    color: Colors.white54, size: 18),
              ),

              const SizedBox(height: 24),

              // Upload progress
              if (state.uploading) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value:            state.uploadProgress,
                    backgroundColor:  Colors.white12,
                    valueColor: const AlwaysStoppedAnimation(Color(0xFF9B59B6)),
                    minHeight:        6,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '${(state.uploadProgress * 100).toInt()}% uploading...',
                  style: const TextStyle(color: Colors.white54, fontSize: 12),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
              ],

              // Upload button
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: state.uploading || _videoFile == null
                      ? null : _upload,
                  icon: state.uploading
                      ? const SizedBox(width: 16, height: 16,
                          child: CircularProgressIndicator(
                              color: Colors.white, strokeWidth: 2))
                      : const Icon(Icons.upload),
                  label: Text(state.uploading ? 'Uploading...' : 'Upload Reel'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF9B59B6),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
            ]),
          );
        },
      ),
    );
  }
}

class _TextField extends StatelessWidget {
  final TextEditingController ctrl;
  final String hint;
  final int maxLines;
  final Widget? prefix;

  const _TextField({
    required this.ctrl,
    required this.hint,
    required this.maxLines,
    this.prefix,
  });

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
    decoration: BoxDecoration(
      color:        const Color(0xFF1A0A2E),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: Colors.white24),
    ),
    child: Row(children: [
      if (prefix != null) ...[prefix!, const SizedBox(width: 8)],
      Expanded(child: TextField(
        controller: ctrl,
        maxLines:   maxLines,
        style:      const TextStyle(color: Colors.white, fontSize: 14),
        decoration: InputDecoration(
          hintText:       hint,
          hintStyle: const TextStyle(color: Colors.white38, fontSize: 14),
          border:         InputBorder.none,
          isDense:        true,
          contentPadding: const EdgeInsets.symmetric(vertical: 10),
        ),
      )),
    ]),
  );
}
