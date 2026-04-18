import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/api/room_api.dart';
import '../../../core/di/injection.dart';
import '../../../core/services/realtime_service.dart';
import '../bloc/live_room_bloc.dart';

class BackgroundPickerPanel extends StatefulWidget {
  final String roomId;
  const BackgroundPickerPanel({super.key, required this.roomId});

  @override
  State<BackgroundPickerPanel> createState() => _BackgroundPickerPanelState();
}

class _BackgroundPickerPanelState extends State<BackgroundPickerPanel> {
  final _roomApi  = getIt<RoomApi>();
  final _realtime = getIt<RealtimeService>();

  List<Map<String, dynamic>> _bgs     = [];
  bool                       _loading = true;
  String?                    _selected;

  @override
  void initState() {
    super.initState();
    _load();
    _selected = context.read<LiveRoomBloc>().state.currentBgUrl;
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final list = await _roomApi.getBackgrounds();
      setState(() { _bgs = list; _loading = false; });
    } catch (_) {
      setState(() => _loading = false);
    }
  }

  void _applyBg(String url) {
    setState(() => _selected = url);
    // Send WS event — server persists and broadcasts to all viewers
    _realtime.sendBgChange(widget.roomId, url);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: MediaQuery.of(context).size.height * 0.55,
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
          const Text('🎨 Room Background',
              style: TextStyle(
                  color: Colors.white, fontSize: 17,
                  fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          const Divider(color: Colors.white12),
          Expanded(
            child: _loading
                ? const Center(
                    child: CircularProgressIndicator(
                        color: Color(0xFFFFD700)))
                : _bgs.isEmpty
                    ? const Center(
                        child: Text(
                          'No backgrounds yet.\nAsk admin to add some.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              color: Colors.white38, fontSize: 13),
                        ))
                    : GridView.builder(
                        padding: const EdgeInsets.all(12),
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount:   3,
                          crossAxisSpacing: 8,
                          mainAxisSpacing:  8,
                          childAspectRatio: 9 / 16,
                        ),
                        itemCount:   _bgs.length,
                        itemBuilder: (_, i) {
                          final bg       = _bgs[i];
                          final url      = bg['image_url'] as String;
                          final isActive = _selected == url;
                          return GestureDetector(
                            onTap: () => _applyBg(url),
                            child: Container(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: isActive
                                      ? const Color(0xFFFFD700)
                                      : Colors.white12,
                                  width: isActive ? 2.5 : 1,
                                ),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  CachedNetworkImage(
                                    imageUrl:  url,
                                    fit:       BoxFit.cover,
                                    errorWidget: (_, __, ___) =>
                                        const ColoredBox(
                                            color: Color(0xFF2D1B4E)),
                                  ),
                                  if (isActive)
                                    Container(
                                      color: Colors.black38,
                                      child: const Center(
                                        child: Icon(Icons.check_circle,
                                            color: Color(0xFFFFD700),
                                            size: 28),
                                      ),
                                    ),
                                  Positioned(
                                    bottom: 0, left: 0, right: 0,
                                    child: Container(
                                      padding: const EdgeInsets.all(4),
                                      color: Colors.black54,
                                      child: Text(
                                        bg['name'] as String? ?? '',
                                        style: const TextStyle(
                                            color:    Colors.white,
                                            fontSize: 9),
                                        textAlign: TextAlign.center,
                                        overflow:  TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}
