import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../bloc/go_live_bloc.dart';
import '../../../core/api/leaderboard_api.dart';
import '../../../core/di/injection.dart';

class GoLiveSetupScreen extends StatefulWidget {
  const GoLiveSetupScreen({super.key});

  @override
  State<GoLiveSetupScreen> createState() => _GoLiveSetupScreenState();
}

class _GoLiveSetupScreenState extends State<GoLiveSetupScreen> {
  final _titleCtrl  = TextEditingController();
  final _picker     = ImagePicker();

  @override
  void dispose() {
    _titleCtrl.dispose();
    super.dispose();
  }

  void _showJoinAgencyDialog(BuildContext ctx) {
    final codeCtrl = TextEditingController();
    showDialog(
      context: ctx,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        backgroundColor: const Color(0xFF1A0A2E),
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: Color(0xFF6C3483))),
        title: const Row(children: [
          Text('🏢', style: TextStyle(fontSize: 20)),
          SizedBox(width: 8),
          Text('Join an Agency',
              style: TextStyle(color: Colors.white, fontSize: 16)),
        ]),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'You must be in an agency to go live. Enter your agency code:',
              style: TextStyle(color: Colors.white60, fontSize: 13),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: codeCtrl,
              style: const TextStyle(color: Colors.white, letterSpacing: 2),
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(
                hintText: 'AGENCY CODE',
                prefixIcon: Icon(Icons.tag, color: Color(0xFF6C3483)),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel',
                style: TextStyle(color: Colors.white54)),
          ),
          ElevatedButton(
            onPressed: () async {
              final code = codeCtrl.text.trim().toUpperCase();
              if (code.isEmpty) return;
              try {
                final res = await getIt<LeaderboardApi>().requestJoinAgency(code);
                if (ctx.mounted) {
                  Navigator.pop(ctx);
                  final agencyName = (res['agency'] as Map?)?['name'] ?? '';
                  ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(
                    content: Text(
                      '⏳ Request sent to $agencyName! '
                      'You can go live once approved.',
                    ),
                    backgroundColor: const Color(0xFF6C3483),
                    duration: const Duration(seconds: 4),
                  ));
                }
              } catch (e) {
                if (ctx.mounted) {
                  final msg = e.toString().contains('already')
                      ? 'Request already sent — waiting for approval.'
                      : 'Invalid agency code.';
                  ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(
                    content: Text(msg),
                    backgroundColor: const Color(0xFFE74C3C),
                  ));
                }
              }
            },
            child: const Text('Join'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<GoLiveBloc, GoLiveState>(
      listener: (ctx, state) {
        if (state.status == GoLiveStatus.success &&
            state.createdRoomId != null) {
          context.go(
            '/live/${state.createdRoomId}'
            '?host=true'
            '&token=${Uri.encodeComponent(state.agoraToken ?? '')}'
            '&channel=${Uri.encodeComponent(state.channelId ?? '')}',
          );
        }
        if (state.status == GoLiveStatus.error &&
            (state.errorMessage?.contains('no_agency') == true ||
             state.errorMessage?.contains('agency') == true ||
             state.errorMessage?.contains('join an agency') == true)) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            // Reset bloc state so it doesn't loop
            ctx.read<GoLiveBloc>().emit(
                state.copyWith(status: GoLiveStatus.idle));
            _showJoinAgencyDialog(ctx);
          });
          return;
        }
        if (state.status == GoLiveStatus.error) {
          ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(
            content:         Text(state.errorMessage ?? 'Failed to start'),
            backgroundColor: const Color(0xFFE74C3C),
          ));
          ctx.read<GoLiveBloc>().emit(state.copyWith(status: GoLiveStatus.idle));
        }
      },
      child: Scaffold(
        backgroundColor: const Color(0xFF0F0A1A),
        appBar: AppBar(
          title: const Text('Go Live'),
          leading: IconButton(
            icon:      const Icon(Icons.close),
            onPressed: () => context.pop(),
          ),
        ),
        body: BlocBuilder<GoLiveBloc, GoLiveState>(
          builder: (ctx, state) => Stack(
            children: [
              SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // ── Thumbnail picker ────────────────────────────────────
                    Center(
                      child: GestureDetector(
                        onTap: () => _pickThumbnail(ctx),
                        child: Container(
                          width:  double.infinity,
                          height: 180,
                          decoration: BoxDecoration(
                            color:        const Color(0xFF1A1035),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: const Color(0xFF6C3483),
                              width: 1.5,
                            ),
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(16),
                            child: state.thumbnailFile != null
                                ? Image.file(state.thumbnailFile!, fit: BoxFit.cover)
                                : state.thumbnailUrl != null
                                    ? CachedNetworkImage(
                                        imageUrl: state.thumbnailUrl!,
                                        fit:      BoxFit.cover,
                                      )
                                    : Column(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: const [
                                          Icon(Icons.add_photo_alternate_outlined,
                                              size: 48, color: Color(0xFF6C3483)),
                                          SizedBox(height: 8),
                                          Text('Add Cover Photo',
                                              style: TextStyle(
                                                  color: Color(0xFF9B59B6))),
                                        ],
                                      ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),

                    // ── Title ───────────────────────────────────────────────
                    const _Label('Stream Title *'),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _titleCtrl,
                      style:      const TextStyle(color: Colors.white),
                      maxLength:  100,
                      onChanged:  (v) =>
                          ctx.read<GoLiveBloc>().add(GoLiveTitleChanged(v)),
                      decoration: const InputDecoration(
                        hintText:  'What are you streaming today?',
                        counterStyle: TextStyle(color: Colors.white38),
                      ),
                    ),
                    const SizedBox(height: 20),

                    // ── Stream type ─────────────────────────────────────────
                    const _Label('Stream Type'),
                    const SizedBox(height: 10),
                    _TypeSelector(
                      selected: state.type,
                      onSelect: (t) =>
                          ctx.read<GoLiveBloc>().add(GoLiveTypeSelected(t)),
                    ),
                    const SizedBox(height: 20),

                    // ── Category ────────────────────────────────────────────
                    const _Label('Category'),
                    const SizedBox(height: 10),
                    _CategoryChips(
                      selected: state.category,
                      onSelect: (c) =>
                          ctx.read<GoLiveBloc>().add(GoLiveCategorySelected(c)),
                    ),
                    const SizedBox(height: 32),

                    // ── Seat count picker (audio_board only) ────────────
                    if (state.type == 'audio_board') ...[
                      _SeatCountPicker(
                        selected: state.seatCount,
                        onSelect: (count) => context
                            .read<GoLiveBloc>()
                            .add(GoLiveSeatCountChanged(count)),
                      ),
                      const SizedBox(height: 24),
                    ],

                    // ── Tips ────────────────────────────────────────────────
                    _TipsCard(type: state.type),
                    const SizedBox(height: 100),
                  ],
                ),
              ),

              // ── Start button ──────────────────────────────────────────────
              Positioned(
                bottom: 0, left: 0, right: 0,
                child: Container(
                  padding: EdgeInsets.fromLTRB(
                      20, 12, 20,
                      MediaQuery.of(context).padding.bottom + 12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0F0A1A),
                    border: Border(
                        top: BorderSide(color: Colors.white.withOpacity(0.06))),
                  ),
                  child: SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton(
                      onPressed: (state.canStart)
                          ? () => ctx.read<GoLiveBloc>().add(GoLiveStartEvent())
                          : null,
                      style: ElevatedButton.styleFrom(
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14)),
                      ),
                      child: state.status == GoLiveStatus.creating
                          ? const SizedBox(
                              width:  22,
                              height: 22,
                              child:  CircularProgressIndicator(
                                color:       Colors.black,
                                strokeWidth: 2,
                              ),
                            )
                          : const Text(
                              '🔴  GO LIVE',
                              style: TextStyle(
                                fontSize:    17,
                                fontWeight:  FontWeight.w400,
                                letterSpacing: 2,
                              ),
                            ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _pickThumbnail(BuildContext ctx) async {
    final xf = await _picker.pickImage(
      source:   ImageSource.gallery,
      maxWidth: 1280,
    );
    if (xf == null) return;
    // ignore: use_build_context_synchronously
    ctx.read<GoLiveBloc>().add(GoLiveThumbnailPicked(File(xf.path)));
  }
}

// ── Sub-widgets ───────────────────────────────────────────────────────────────

class _Label extends StatelessWidget {
  final String text;
  const _Label(this.text);

  @override
  Widget build(BuildContext context) => Text(
        text,
        style: const TextStyle(
          color:      Colors.white70,
          fontSize:   13,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.5,
        ),
      );
}

class _TypeSelector extends StatelessWidget {
  final String selected;
  final ValueChanged<String> onSelect;
  const _TypeSelector({required this.selected, required this.onSelect});

  static const _types = [
    ('video',       '📺', 'Video Live',  'Camera + mic streaming'),
    ('audio',       '🎤', 'Audio Live',  'Voice only broadcast'),
    ('audio_board', '🎙', 'Party Room',  'Multi-seat audio room'),
  ];

  @override
  Widget build(BuildContext context) {
    return Column(
      children: _types.map((t) {
        final isSelected = selected == t.$1;
        return GestureDetector(
          onTap: () => onSelect(t.$1),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            margin:  const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color:  isSelected
                  ? const Color(0xFF2D1B4E)
                  : const Color(0xFF1A1035),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isSelected
                    ? const Color(0xFFFFD700)
                    : const Color(0xFF2D1B4E),
                width: isSelected ? 1.5 : 1,
              ),
            ),
            child: Row(
              children: [
                Text(t.$2, style: const TextStyle(fontSize: 28)),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(t.$3,
                          style: TextStyle(
                            color:      isSelected
                                ? Colors.white
                                : Colors.white70,
                            fontSize:   14,
                            fontWeight: FontWeight.bold,
                          )),
                      Text(t.$4,
                          style: const TextStyle(
                              color: Colors.white54, fontSize: 12)),
                    ],
                  ),
                ),
                if (isSelected)
                  const Icon(Icons.check_circle,
                      color: Color(0xFFFFD700), size: 20),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }
}

class _CategoryChips extends StatelessWidget {
  final String selected;
  final ValueChanged<String> onSelect;
  const _CategoryChips({required this.selected, required this.onSelect});

  static const _cats = [
    'Entertainment', 'Music', 'Gaming', 'Talk',
    'Dance', 'Sports', 'Cooking', 'Travel', 'Fashion', 'Education',
  ];

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing:    8,
      runSpacing: 8,
      children: _cats.map((c) {
        final key        = c.toLowerCase();
        final isSelected = selected == key;
        return GestureDetector(
          onTap: () => onSelect(key),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color:        isSelected
                  ? const Color(0xFF6C3483)
                  : Colors.white10,
              borderRadius: BorderRadius.circular(20),
              border: isSelected
                  ? Border.all(color: const Color(0xFFFFD700), width: 1)
                  : null,
            ),
            child: Text(
              c,
              style: TextStyle(
                color:      isSelected ? Colors.white : Colors.white60,
                fontSize:   12,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ),
        );
      }).toList(),
    );
  }


}

// ── Seat Count Picker ────────────────────────────────────────────────────────

class _SeatCountPicker extends StatelessWidget {
  final int      selected;
  final ValueChanged<int> onSelect;
  const _SeatCountPicker({required this.selected, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    const options = [2, 4, 8, 16];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Number of Seats',
            style: TextStyle(
                color: Colors.white,
                fontSize: 14,
                fontWeight: FontWeight.w600)),
        const SizedBox(height: 12),
        Row(
          children: options.map((count) {
            final isSelected = selected == count;
            return Expanded(
              child: GestureDetector(
                onTap: () => onSelect(count),
                child: Container(
                  margin: const EdgeInsets.only(right: 8),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? const Color(0xFF9B59B6)
                        : const Color(0xFF2D1B4E),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: isSelected
                          ? const Color(0xFF9B59B6)
                          : Colors.white12,
                    ),
                  ),
                  child: Column(
                    children: [
                      Text(
                        '$count',
                        style: TextStyle(
                          color: isSelected ? Colors.white : Colors.white70,
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        count == 1 ? 'seat' : 'seats',
                        style: TextStyle(
                          color: isSelected ? Colors.white70 : Colors.white38,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }
}

class _TipsCard extends StatelessWidget {
  final String type;
  const _TipsCard({required this.type});

  @override
  Widget build(BuildContext context) {
    final tips = switch (type) {
      'video' => [
          '📍 Make sure you are in a well-lit area',
          '🎯 Engage with your audience in the chat',
          '🎁 Encourage viewers to send gifts',
        ],
      'audio' => [
          '🎙 Use headphones for better audio quality',
          '📢 Speak clearly and engage your audience',
          '🎵 Play background music if appropriate',
        ],
      _ => [
          '🪑 You can have up to 16 speakers on stage',
          '🎤 Tap a seat to invite speakers',
          '🎁 Gifts go to the host automatically',
        ],
    };

    return Container(
      padding:     const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color:        const Color(0xFF1A1035),
        borderRadius: BorderRadius.circular(12),
        border:       Border.all(color: Colors.white10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('💡 Tips',
              style: TextStyle(
                  color: Color(0xFFFFD700), fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          ...tips.map((t) => Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(t,
                    style: const TextStyle(
                        color: Colors.white60, fontSize: 12)),
              )),
        ],
      ),
    );
  }

}