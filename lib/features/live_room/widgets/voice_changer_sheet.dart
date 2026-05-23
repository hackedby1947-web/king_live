import 'package:flutter/material.dart';
import '../../../core/services/agora_service.dart';

class VoiceChangerSheet extends StatefulWidget {
  final AgoraService agora;
  const VoiceChangerSheet({super.key, required this.agora});

  static void show(BuildContext context, AgoraService agora) {
    showModalBottomSheet(
      context:            context,
      backgroundColor:    Colors.transparent,
      isScrollControlled: true,
      builder: (_) => VoiceChangerSheet(agora: agora),
    );
  }

  @override
  State<VoiceChangerSheet> createState() => _VoiceChangerSheetState();
}

class _VoiceChangerSheetState extends State<VoiceChangerSheet> {
  String? _active;

  @override
  void initState() {
    super.initState();
    _active = widget.agora.activeVoiceEffect;
  }

  static const _effects = [
    {'key': null,       'label': 'Normal',    'emoji': '🎤', 'desc': 'No effect'},
    {'key': 'child',    'label': 'Child',     'emoji': '👶', 'desc': 'High & sweet'},
    {'key': 'female',   'label': 'Female',    'emoji': '👩', 'desc': 'Lighter tone'},
    {'key': 'male',     'label': 'Male',      'emoji': '👨', 'desc': 'Deeper tone'},
    {'key': 'giant',    'label': 'Giant',     'emoji': '👹', 'desc': 'Very deep'},
    {'key': 'robot',    'label': 'Robot',     'emoji': '🤖', 'desc': 'Robotic'},
    {'key': 'chipmunk', 'label': 'Chipmunk',  'emoji': '🐿️', 'desc': 'Super high'},
    {'key': 'oldman',   'label': 'Old Man',   'emoji': '👴', 'desc': 'Deep & aged'},
    {'key': 'ktv',      'label': 'KTV Echo',  'emoji': '🎶', 'desc': 'Reverb effect'},
    {'key': 'ethereal', 'label': 'Ethereal',  'emoji': '✨', 'desc': 'Dreamy'},
    {'key': 'bass',     'label': 'Bass',      'emoji': '🔊', 'desc': 'Rich bass'},
  ];

  Future<void> _select(String? key) async {
    setState(() => _active = key);
    await widget.agora.setVoiceEffect(key);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color:        Color(0xFF120820),
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Handle
          Container(
            width: 40, height: 4,
            decoration: BoxDecoration(
              color:        Colors.white24,
              borderRadius: BorderRadius.circular(2)),
          ),
          const SizedBox(height: 16),

          // Title
          const Row(children: [
            Text('🎭 ', style: TextStyle(fontSize: 18)),
            Text('Voice Changer',
                style: TextStyle(color: Colors.white,
                    fontSize: 16, fontWeight: FontWeight.bold)),
          ]),
          const SizedBox(height: 4),
          const Text('Only you hear the preview — others hear your changed voice',
              style: TextStyle(color: Colors.white38, fontSize: 11)),
          const SizedBox(height: 16),

          // Grid
          GridView.builder(
            shrinkWrap:  true,
            physics:     const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount:     4,
              crossAxisSpacing:   10,
              mainAxisSpacing:    10,
              childAspectRatio:   0.85,
            ),
            itemCount:   _effects.length,
            itemBuilder: (_, i) {
              final e      = _effects[i];
              final key    = e['key'] as String?;
              final isActive = _active == key;

              return GestureDetector(
                onTap: () => _select(key),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  decoration: BoxDecoration(
                    color:        isActive
                        ? const Color(0xFF9B59B6).withOpacity(0.25)
                        : Colors.white.withOpacity(0.05),
                    borderRadius: BorderRadius.circular(12),
                    border:       Border.all(
                      color: isActive
                          ? const Color(0xFF9B59B6)
                          : Colors.white12,
                      width: isActive ? 2 : 1,
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(e['emoji'] as String,
                          style: const TextStyle(fontSize: 26)),
                      const SizedBox(height: 4),
                      Text(e['label'] as String,
                          style: TextStyle(
                            color:      isActive
                                ? const Color(0xFF9B59B6)
                                : Colors.white70,
                            fontSize:   11,
                            fontWeight: isActive
                                ? FontWeight.bold
                                : FontWeight.normal,
                          ),
                          textAlign: TextAlign.center),
                      if (isActive) ...[
                        const SizedBox(height: 2),
                        Container(
                          width: 6, height: 6,
                          decoration: const BoxDecoration(
                            color: Color(0xFF9B59B6),
                            shape: BoxShape.circle,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
