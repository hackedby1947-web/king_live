import 'package:agora_rtc_engine/agora_rtc_engine.dart';
import 'package:flutter/material.dart';

import '../../../core/services/agora_service.dart';
import '../../../core/services/beauty_service.dart';

/// Bottom sheet panel for adjusting beauty filters.
/// Pass the same [AgoraService] instance that owns the engine.
class BeautyPanel extends StatefulWidget {
  final AgoraService  agora;
  final BeautyService beauty;

  const BeautyPanel({
    super.key,
    required this.agora,
    required this.beauty,
  });

  @override
  State<BeautyPanel> createState() => _BeautyPanelState();
}

class _BeautyPanelState extends State<BeautyPanel>
    with SingleTickerProviderStateMixin {
  late bool   _enabled;
  late double _smoothness;
  late double _whitening;
  late double _redness;
  late double _sharpness;

  late TabController _tabs;

  @override
  void initState() {
    super.initState();
    _tabs       = TabController(length: 2, vsync: this);
    _enabled    = widget.beauty.isEnabled;
    _smoothness = widget.beauty.smoothness;
    _whitening  = widget.beauty.whitening;
    _redness    = widget.beauty.redness;
    _sharpness  = widget.beauty.sharpness;
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  RtcEngine get _engine => widget.agora.engine!;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color:        Color(0xFF1A0A2E),
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // ── Handle ────────────────────────────────────────────────────────
          Container(
            width:  40,
            height: 4,
            margin: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
              color:        Colors.white24,
              borderRadius: BorderRadius.circular(2),
            ),
          ),

          // ── Header ────────────────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                const Text('✨ Beauty Filter',
                    style: TextStyle(
                      color:      Colors.white,
                      fontSize:   16,
                      fontWeight: FontWeight.bold,
                    )),
                const Spacer(),
                // Master toggle
                Row(
                  children: [
                    Text(
                      _enabled ? 'ON' : 'OFF',
                      style: TextStyle(
                        color:      _enabled
                            ? const Color(0xFFFFD700)
                            : Colors.white38,
                        fontWeight: FontWeight.bold,
                        fontSize:   13,
                      ),
                    ),
                    const SizedBox(width: 8),
                    GestureDetector(
                      onTap: _toggleBeauty,
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        width:  46,
                        height: 26,
                        decoration: BoxDecoration(
                          color: _enabled
                              ? const Color(0xFFFFD700)
                              : Colors.white12,
                          borderRadius: BorderRadius.circular(13),
                        ),
                        child: AnimatedAlign(
                          duration: const Duration(milliseconds: 200),
                          alignment: _enabled
                              ? Alignment.centerRight
                              : Alignment.centerLeft,
                          child: Container(
                            width:  22,
                            height: 22,
                            margin: const EdgeInsets.symmetric(horizontal: 2),
                            decoration: const BoxDecoration(
                              color:  Colors.white,
                              shape:  BoxShape.circle,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),

          // ── Tabs: Presets / Custom ─────────────────────────────────────────
          TabBar(
            controller:           _tabs,
            labelColor:           const Color(0xFFFFD700),
            unselectedLabelColor: Colors.white38,
            indicatorColor:       const Color(0xFFFFD700),
            indicatorSize:        TabBarIndicatorSize.label,
            labelStyle: const TextStyle(
                fontSize: 13, fontWeight: FontWeight.bold),
            tabs: const [Tab(text: 'Presets'), Tab(text: 'Custom')],
          ),

          SizedBox(
            height: 280,
            child: TabBarView(
              controller: _tabs,
              children: [
                // ── Presets tab ───────────────────────────────────────────
                _PresetsTab(
                  onSelect: (preset) async {
                    await widget.beauty.applyPreset(_engine, preset);
                    setState(() {
                      _enabled    = widget.beauty.isEnabled;
                      _smoothness = widget.beauty.smoothness;
                      _whitening  = widget.beauty.whitening;
                      _redness    = widget.beauty.redness;
                      _sharpness  = widget.beauty.sharpness;
                    });
                  },
                ),

                // ── Custom tab ────────────────────────────────────────────
                SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                  child: Column(
                    children: [
                      _Slider(
                        label:    'Smoothing',
                        emoji:    '✨',
                        value:    _smoothness,
                        enabled:  _enabled,
                        onChanged: (v) async {
                          setState(() => _smoothness = v);
                          await widget.beauty.setSmoothing(_engine, v);
                        },
                      ),
                      _Slider(
                        label:    'Whitening',
                        emoji:    '🌟',
                        value:    _whitening,
                        enabled:  _enabled,
                        onChanged: (v) async {
                          setState(() => _whitening = v);
                          await widget.beauty.setWhitening(_engine, v);
                        },
                      ),
                      _Slider(
                        label:    'Redness',
                        emoji:    '🌸',
                        value:    _redness,
                        enabled:  _enabled,
                        onChanged: (v) async {
                          setState(() => _redness = v);
                          await widget.beauty.setRedness(_engine, v);
                        },
                      ),
                      _Slider(
                        label:    'Sharpness',
                        emoji:    '🔍',
                        value:    _sharpness,
                        enabled:  _enabled,
                        onChanged: (v) async {
                          setState(() => _sharpness = v);
                          await widget.beauty.setSharpness(_engine, v);
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          SizedBox(height: MediaQuery.of(context).padding.bottom + 8),
        ],
      ),
    );
  }

  Future<void> _toggleBeauty() async {
    await widget.beauty.toggle(_engine);
    setState(() => _enabled = widget.beauty.isEnabled);
  }
}

class _PresetsTab extends StatefulWidget {
  final Future<void> Function(BeautyPreset) onSelect;
  const _PresetsTab({required this.onSelect});

  @override
  State<_PresetsTab> createState() => _PresetsTabState();
}

class _PresetsTabState extends State<_PresetsTab> {
  BeautyPreset? _selected;

  static const _presets = [
    (BeautyPreset.natural, '🌿', 'Natural',
        'Subtle enhancement,\nkeeps you natural'),
    (BeautyPreset.soft,    '☁️', 'Soft',
        'Smooth skin, soft\nand dreamy look'),
    (BeautyPreset.glamour, '💎', 'Glamour',
        'Full makeup look,\nmaximum beauty'),
    (BeautyPreset.clear,   '💡', 'Clear',
        'Sharp and bright,\nClear complexion'),
  ];

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      padding:     const EdgeInsets.all(16),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount:   2,
        childAspectRatio: 2.2,
        crossAxisSpacing: 12,
        mainAxisSpacing:  12,
      ),
      itemCount:   _presets.length,
      itemBuilder: (_, i) {
        final (preset, emoji, name, desc) = _presets[i];
        final isSelected = _selected == preset;
        return GestureDetector(
          onTap: () async {
            setState(() => _selected = preset);
            await widget.onSelect(preset);
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            padding:  const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color:        isSelected
                  ? const Color(0xFF2D1B4E)
                  : Colors.white.withOpacity(0.05),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isSelected
                    ? const Color(0xFFFFD700)
                    : Colors.white12,
                width: isSelected ? 1.5 : 1,
              ),
            ),
            child: Row(
              children: [
                Text(emoji, style: const TextStyle(fontSize: 26)),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment:  MainAxisAlignment.center,
                    children: [
                      Text(name,
                          style: TextStyle(
                            color:      isSelected
                                ? const Color(0xFFFFD700)
                                : Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize:   13,
                          )),
                      Text(desc,
                          style: const TextStyle(
                              color:    Colors.white38,
                              fontSize: 10),
                          maxLines: 2),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _Slider extends StatelessWidget {
  final String  label;
  final String  emoji;
  final double  value;
  final bool    enabled;
  final ValueChanged<double> onChanged;

  const _Slider({
    required this.label,
    required this.emoji,
    required this.value,
    required this.enabled,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(emoji, style: const TextStyle(fontSize: 16)),
              const SizedBox(width: 8),
              Text(label,
                  style: const TextStyle(
                      color: Colors.white70, fontSize: 13)),
              const Spacer(),
              Text(
                '${(value * 100).round()}%',
                style: const TextStyle(
                  color:    Color(0xFFFFD700),
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          SliderTheme(
            data: SliderThemeData(
              activeTrackColor:   const Color(0xFFFFD700),
              inactiveTrackColor: Colors.white12,
              thumbColor:         const Color(0xFFFFD700),
              overlayColor:       const Color(0xFFFFD700).withOpacity(0.2),
              trackHeight:        3,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
            ),
            child: Slider(
              value:    value,
              min:      0,
              max:      1,
              onChanged: enabled ? onChanged : null,
            ),
          ),
        ],
      ),
    );
  }
}
