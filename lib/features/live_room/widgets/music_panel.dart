import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

/// Music panel — uses Agora startAudioMixing so audience hears the music too.
/// Pass the Agora engine reference so we can call mixing APIs directly.
class MusicPanel extends StatefulWidget {
  final Function(String path)  onPlay;
  final VoidCallback           onPause;
  final VoidCallback           onResume;
  final VoidCallback           onStop;
  final bool                   isPlaying;
  final String?                currentTrackName;

  const MusicPanel({
    super.key,
    required this.onPlay,
    required this.onPause,
    required this.onResume,
    required this.onStop,
    required this.isPlaying,
    this.currentTrackName,
  });

  @override
  State<MusicPanel> createState() => _MusicPanelState();
}

class _MusicPanelState extends State<MusicPanel> {
  List<PlatformFile> _tracks = [];

  Future<void> _pickTracks() async {
    final result = await FilePicker.platform.pickFiles(
      type:          FileType.audio,
      allowMultiple: true,
    );
    if (result == null) return;
    setState(() => _tracks.addAll(result.files));
  }

  void _removeTrack(int i) {
    final name = _tracks[i].name;
    setState(() => _tracks.removeAt(i));
    // If this was playing, stop it
    if (widget.currentTrackName == name) widget.onStop();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: MediaQuery.of(context).size.height * 0.6,
      decoration: const BoxDecoration(
        color:        Color(0xFF1A0A2E),
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: Column(
        children: [
          Container(
            width: 40, height: 4,
            margin: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
                color: Colors.white24, borderRadius: BorderRadius.circular(2)),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.music_note, color: Color(0xFF9B59B6), size: 18),
              const SizedBox(width: 6),
              const Text('Music',
                  style: TextStyle(
                      color: Colors.white, fontSize: 17,
                      fontWeight: FontWeight.bold)),
            ],
          ),
          const SizedBox(height: 4),
          const Text(
            'Music streams to all listeners via Agora',
            style: TextStyle(color: Colors.white38, fontSize: 11),
          ),
          const SizedBox(height: 8),

          // Now playing bar
          if (widget.currentTrackName != null) ...[
            Container(
              margin:  const EdgeInsets.symmetric(horizontal: 16),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color:        const Color(0xFF2D1B4E),
                borderRadius: BorderRadius.circular(12),
                border:       Border.all(color: const Color(0xFF6C3483)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.equalizer,
                      color: Color(0xFFFFD700), size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      widget.currentTrackName!,
                      style: const TextStyle(
                          color: Colors.white, fontSize: 12,
                          fontWeight: FontWeight.bold),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  // Play/Pause
                  GestureDetector(
                    onTap: widget.isPlaying ? widget.onPause : widget.onResume,
                    child: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: const BoxDecoration(
                        color: Color(0xFF6C3483), shape: BoxShape.circle),
                      child: Icon(
                        widget.isPlaying ? Icons.pause : Icons.play_arrow,
                        color: Colors.white, size: 18),
                    ),
                  ),
                  const SizedBox(width: 8),
                  // Stop
                  GestureDetector(
                    onTap: widget.onStop,
                    child: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: Colors.white12,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white24),
                      ),
                      child: const Icon(Icons.stop,
                          color: Colors.white54, size: 18),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
          ],

          const Divider(color: Colors.white10),

          // Add tracks button
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _pickTracks,
                icon:  const Icon(Icons.add, size: 16),
                label: const Text('Add Music from Library'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white70,
                  side:  const BorderSide(color: Colors.white24),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
              ),
            ),
          ),

          // Track list
          Expanded(
            child: _tracks.isEmpty
                ? const Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.library_music_outlined,
                            color: Colors.white24, size: 48),
                        SizedBox(height: 8),
                        Text('No tracks added',
                            style: TextStyle(color: Colors.white38)),
                      ],
                    ))
                : ListView.separated(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 4),
                    itemCount: _tracks.length,
                    separatorBuilder: (_, __) =>
                        const Divider(color: Colors.white10, height: 1),
                    itemBuilder: (_, i) {
                      final track    = _tracks[i];
                      final isActive = widget.currentTrackName == track.name;
                      return ListTile(
                        dense:  true,
                        leading: Icon(
                          isActive && widget.isPlaying
                              ? Icons.equalizer
                              : Icons.music_note,
                          color: isActive
                              ? const Color(0xFFFFD700)
                              : Colors.white38,
                          size: 20,
                        ),
                        title: Text(
                          track.name,
                          style: TextStyle(
                            color:      isActive
                                ? const Color(0xFFFFD700)
                                : Colors.white,
                            fontSize:   13,
                            fontWeight: isActive
                                ? FontWeight.bold
                                : FontWeight.normal,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: IconButton(
                          icon: const Icon(Icons.delete_outline,
                              color: Colors.white24, size: 18),
                          onPressed: () => _removeTrack(i),
                        ),
                        onTap: () {
                          if (track.path != null) {
                            widget.onPlay(track.path!);
                          }
                        },
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
