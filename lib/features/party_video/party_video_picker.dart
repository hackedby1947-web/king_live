import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:video_player/video_player.dart';

import '../../core/di/injection.dart';
import '../../core/api/api_client.dart';
import '../live_room/bloc/live_room_bloc.dart';
import 'party_video_api.dart';

class PartyVideoPickerModal extends StatefulWidget {
  const PartyVideoPickerModal({super.key});

  static Future<void> show(BuildContext context) => showModalBottomSheet(
    context:         context,
    isScrollControlled: true,
    backgroundColor: const Color(0xFF0F0A1A),
    shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (_) => BlocProvider.value(
      value: context.read<LiveRoomBloc>(),
      child: const PartyVideoPickerModal(),
    ),
  );

  @override
  State<PartyVideoPickerModal> createState() => _PartyVideoPickerModalState();
}

class _PartyVideoPickerModalState extends State<PartyVideoPickerModal>
    with SingleTickerProviderStateMixin {
  late TabController _tabs;
  final _api          = PartyVideoApi(client: getIt<ApiClient>());
  List<PartyVideoModel> _videos    = [];
  bool   _loading    = true;
  int    _coinBalance = 0;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this);
    _load();
  }

  @override
  void dispose() { _tabs.dispose(); super.dispose(); }

  Future<void> _load() async {
    try {
      final raw = await getIt<ApiClient>().get('/party-videos');
      debugPrint('[PartyVideo] raw response: $raw');  // add this
      final result = await _api.myVideos();
      if (mounted) {
        setState(() {
        _videos     = result.videos;
        _coinBalance = result.coinBalance;
        _loading    = false;
      });
      }
    } catch (e) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.85,
      minChildSize:     0.5,
      maxChildSize:     0.95,
      expand:           false,
      builder: (_, scroll) => Column(children: [
        // Handle
        Container(width: 40, height: 4,
          margin: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(color: Colors.white24,
              borderRadius: BorderRadius.circular(2))),

        // Header
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(children: [
            const Text('🎬 Party Videos',
                style: TextStyle(color: Colors.white, fontSize: 16,
                    fontWeight: FontWeight.bold)),
            const Spacer(),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color:        const Color(0xFF2D1B4E),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Text('🪙 ', style: TextStyle(fontSize: 12)),
                Text('${_coinBalance ~/ 1000}K',
                    style: const TextStyle(color: Color(0xFFFFD700),
                        fontSize: 12, fontWeight: FontWeight.bold)),
              ]),
            ),
          ]),
        ),
        const SizedBox(height: 8),

        // Tabs
        TabBar(
          controller: _tabs,
          indicatorColor: const Color(0xFF9B59B6),
          labelColor:     Colors.white,
          unselectedLabelColor: Colors.white38,
          tabs: const [Tab(text: 'My Videos'), Tab(text: '+ Upload New')],
        ),

        // Content
        Expanded(child: TabBarView(controller: _tabs, children: [
          // ── My Videos list ──────────────────────────────────────────────
          _loading
              ? const Center(child: CircularProgressIndicator(
                  color: Color(0xFF9B59B6)))
              : _videos.isEmpty
                  ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
                      const Text('🎬', style: TextStyle(fontSize: 48)),
                      const SizedBox(height: 12),
                      const Text('No videos yet',
                          style: TextStyle(color: Colors.white70, fontSize: 16)),
                      const SizedBox(height: 6),
                      const Text('Upload your first video to play in party rooms',
                          style: TextStyle(color: Colors.white38, fontSize: 13),
                          textAlign: TextAlign.center),
                      const SizedBox(height: 20),
                      ElevatedButton(
                        onPressed: () => _tabs.animateTo(1),
                        style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF9B59B6)),
                        child: const Text('Upload Video'),
                      ),
                    ]))
                  : ListView.builder(
                      controller: scroll,
                      padding: const EdgeInsets.all(16),
                      itemCount: _videos.length,
                      itemBuilder: (_, i) => _VideoCard(
                        video:    _videos[i],
                        onPlay:   () {
                          context.read<LiveRoomBloc>().add(
                            PlayPartyVideoEvent(
                              videoUrl: _videos[i].videoUrl,
                              videoId:  _videos[i].id,
                            ),
                          );
                          Navigator.pop(context);
                        },
                        onDelete: () async {
                          await _api.deleteVideo(_videos[i].id);
                          _load();
                        },
                      ),
                    ),

          // ── Upload tab ──────────────────────────────────────────────────
          _UploadTab(api: _api, onUploaded: () { _load(); _tabs.animateTo(0); }),
        ])),
      ]),
    );
  }
}

// ── Video card in list ────────────────────────────────────────────────────────

class _VideoCard extends StatelessWidget {
  final PartyVideoModel video;
  final VoidCallback    onPlay;
  final VoidCallback    onDelete;

  const _VideoCard({required this.video, required this.onPlay, required this.onDelete});

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 12),
    decoration: BoxDecoration(
      color:        const Color(0xFF1A0A2E),
      borderRadius: BorderRadius.circular(12),
      border:       Border.all(color: Colors.white10),
    ),
    child: Row(children: [
      // Thumbnail
      ClipRRect(
        borderRadius: const BorderRadius.horizontal(left: Radius.circular(12)),
        child: Container(
          width: 90, height: 68,
          color: Colors.black,
          child: video.thumbnailUrl != null
              ? Image.network(video.thumbnailUrl!, fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => const Icon(
                      Icons.video_file, color: Colors.white38, size: 32))
              : const Icon(Icons.video_file, color: Colors.white38, size: 32),
        ),
      ),
      const SizedBox(width: 12),

      // Info
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(video.title, style: const TextStyle(color: Colors.white,
            fontSize: 13, fontWeight: FontWeight.w600),
            maxLines: 1, overflow: TextOverflow.ellipsis),
        const SizedBox(height: 4),
        Row(children: [
          const Icon(Icons.access_time, color: Colors.white38, size: 12),
          const SizedBox(width: 4),
          Text(video.durationLabel,
              style: const TextStyle(color: Colors.white38, fontSize: 11)),
          const SizedBox(width: 12),
          const Text('🪙 5K coins to play',
              style: TextStyle(color: Color(0xFFFFD700), fontSize: 10)),
        ]),
        const SizedBox(height: 4),
        Text(video.createdAt,
            style: const TextStyle(color: Colors.white24, fontSize: 10)),
      ])),

      // Actions
      Column(children: [
        IconButton(
          icon: const Icon(Icons.play_circle_fill,
              color: Color(0xFF9B59B6), size: 32),
          onPressed: onPlay,
          tooltip: 'Play in room (5K coins)',
        ),
        IconButton(
          icon: const Icon(Icons.delete_outline,
              color: Colors.white24, size: 18),
          onPressed: onDelete,
        ),
      ]),
    ]),
  );
}

// ── Upload tab ────────────────────────────────────────────────────────────────

class _UploadTab extends StatefulWidget {
  final PartyVideoApi api;
  final VoidCallback  onUploaded;
  const _UploadTab({required this.api, required this.onUploaded});
  @override State<_UploadTab> createState() => _UploadTabState();
}

class _UploadTabState extends State<_UploadTab> {
  File?   _file;
  String? _fileName;
  int     _fileSize = 0;
  String  _title    = '';
  double  _progress = 0;
  bool    _uploading = false;
  String? _error;
  int     _duration = 0;

  Future<void> _pickFile() async {
    final res = await FilePicker.platform.pickFiles(type: FileType.video);
    if (res == null || res.files.isEmpty) return;
    final picked = res.files.first;
    if (picked.path == null) return;
    setState(() {
      _file     = File(picked.path!);
      _fileName = picked.name;
      _fileSize = picked.size;
      _title    = picked.name.replaceAll(RegExp(r'\.\w+$'), '');
      _error    = null;
    });

    // Get duration
    try {
      final ctrl = VideoPlayerController.file(_file!);
      await ctrl.initialize();
      setState(() => _duration = ctrl.value.duration.inSeconds);
      await ctrl.dispose();
    } catch (_) {}
  }

  Future<void> _upload() async {
    if (_file == null) return;
    setState(() { _uploading = true; _error = null; _progress = 0; });

    try {
      final ext = _fileName!.split('.').last.toLowerCase();

      // Get presigned URL
      final urlResult = await widget.api.getUploadUrl(ext);

      // Upload to S3
      await widget.api.uploadToS3(
        urlResult.uploadUrl, _file!, ext,
        onProgress: (p) => setState(() => _progress = p),
      );

      // Save to backend (deducts 10K coins)
      await widget.api.saveVideo(
        videoUrl:        urlResult.videoUrl,
        title:           _title.trim().isEmpty ? 'Party Video' : _title.trim(),
        durationSeconds: _duration,
        fileSize:        _fileSize,
      ); // returns SaveVideoResult — ignored here

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('✅ Video uploaded! 10,000 coins deducted.'),
            backgroundColor: Color(0xFF27AE60),
          ),
        );
        widget.onUploaded();
      }
    } catch (e) {
      setState(() { _error = e.toString(); _uploading = false; });
    }
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.all(20),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      // Cost info
      Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color:        const Color(0xFF2D1B4E).withOpacity(0.5),
          borderRadius: BorderRadius.circular(12),
          border:       Border.all(color: const Color(0xFF9B59B6).withOpacity(0.3)),
        ),
        child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Text('🪙', style: TextStyle(fontSize: 16)),
            SizedBox(width: 8),
            Text('Upload cost: 10,000 coins',
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ]),
          SizedBox(height: 4),
          Text('Each play in a party room costs 5,000 coins',
              style: TextStyle(color: Colors.white54, fontSize: 12)),
          SizedBox(height: 4),
          Text('Video will stream from CDN — no full download for viewers',
              style: TextStyle(color: Colors.white38, fontSize: 11)),
        ]),
      ),
      const SizedBox(height: 20),

      // File picker
      GestureDetector(
        onTap: _uploading ? null : _pickFile,
        child: Container(
          width: double.infinity,
          height: 120,
          decoration: BoxDecoration(
            color:        const Color(0xFF1A0A2E),
            borderRadius: BorderRadius.circular(12),
            border:       Border.all(
              color: _file != null
                  ? const Color(0xFF9B59B6)
                  : Colors.white24,
              style: BorderStyle.solid,
            ),
          ),
          child: _file != null
              ? Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  const Icon(Icons.video_file, color: Color(0xFF9B59B6), size: 36),
                  const SizedBox(height: 8),
                  Text(_fileName ?? '',
                      style: const TextStyle(color: Colors.white70, fontSize: 12),
                      textAlign: TextAlign.center),
                  Text('${(_fileSize / 1024 / 1024).toStringAsFixed(1)} MB'
                      '${_duration > 0 ? ' · ${Duration(seconds: _duration).toString().split('.').first}' : ''}',
                      style: const TextStyle(color: Colors.white38, fontSize: 11)),
                ])
              : const Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Icon(Icons.video_call, color: Colors.white38, size: 40),
                  SizedBox(height: 8),
                  Text('Tap to select video',
                      style: TextStyle(color: Colors.white54)),
                  Text('MP4, MOV, AVI supported',
                      style: TextStyle(color: Colors.white24, fontSize: 11)),
                ]),
        ),
      ),
      const SizedBox(height: 16),

      // Title
      if (_file != null) ...[
        const Text('Title', style: TextStyle(color: Colors.white70, fontSize: 13)),
        const SizedBox(height: 6),
        TextField(
          controller: TextEditingController(text: _title),
          style: const TextStyle(color: Colors.white),
          onChanged: (v) => _title = v,
          decoration: InputDecoration(
            hintText:  'Video title...',
            hintStyle: const TextStyle(color: Colors.white38),
            filled:    true,
            fillColor: const Color(0xFF1A0A2E),
            border:    OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide:   BorderSide.none,
            ),
          ),
        ),
        const SizedBox(height: 20),
      ],

      // Upload progress
      if (_uploading) ...[
        LinearProgressIndicator(
          value:            _progress,
          backgroundColor:  Colors.white10,
          valueColor: const AlwaysStoppedAnimation(Color(0xFF9B59B6)),
        ),
        const SizedBox(height: 8),
        Text('Uploading... ${(_progress * 100).toStringAsFixed(0)}%',
            style: const TextStyle(color: Colors.white54, fontSize: 12)),
        const SizedBox(height: 16),
      ],

      if (_error != null)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Text(_error!,
              style: const TextStyle(color: Color(0xFFE74C3C), fontSize: 12)),
        ),

      // Upload button
      if (_file != null && !_uploading)
        SizedBox(
          width:  double.infinity,
          height: 48,
          child:  ElevatedButton(
            onPressed: _upload,
            style: ElevatedButton.styleFrom(
              backgroundColor:  const Color(0xFF9B59B6),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
            child: const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(Icons.upload, color: Colors.white),
              SizedBox(width: 8),
              Text('Upload & Pay 10,000 Coins',
                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            ]),
          ),
        ),
    ]),
  );
}