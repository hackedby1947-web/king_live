import 'package:agora_rtc_engine/agora_rtc_engine.dart';
import 'package:flutter/material.dart';

/// Controls Agora's built-in real-time beauty processing.
/// Wraps: skin smoothing, whitening, redness reduction, sharpness.
/// Must be called after AgoraService.initialize().
class BeautyService {
  bool _enabled = false;
  double _smoothness = 0.5; // 0.0 – 1.0
  double _whitening  = 0.5; // 0.0 – 1.0
  double _redness    = 0.1; // 0.0 – 1.0 (lower = more reduction)
  double _sharpness  = 0.3; // 0.0 – 1.0

  bool   get isEnabled  => _enabled;
  double get smoothness => _smoothness;
  double get whitening  => _whitening;
  double get redness    => _redness;
  double get sharpness  => _sharpness;

  // ── Enable / Disable ──────────────────────────────────────────────────────

  Future<void> enable(RtcEngine engine) async {
    _enabled = true;
    await _apply(engine);
    debugPrint('[Beauty] Enabled');
  }

  Future<void> disable(RtcEngine engine) async {
    _enabled = false;
    await engine.setBeautyEffectOptions(
      enabled: false,
      options: const BeautyOptions(),
    );
    debugPrint('[Beauty] Disabled');
  }

  Future<void> toggle(RtcEngine engine) async {
    if (_enabled) {
      await disable(engine);
    } else {
      await enable(engine);
    }
  }

  // ── Adjust individual settings ────────────────────────────────────────────

  Future<void> setSmoothing(RtcEngine engine, double value) async {
    _smoothness = value.clamp(0.0, 1.0);
    if (_enabled) await _apply(engine);
  }

  Future<void> setWhitening(RtcEngine engine, double value) async {
    _whitening = value.clamp(0.0, 1.0);
    if (_enabled) await _apply(engine);
  }

  Future<void> setRedness(RtcEngine engine, double value) async {
    _redness = value.clamp(0.0, 1.0);
    if (_enabled) await _apply(engine);
  }

  Future<void> setSharpness(RtcEngine engine, double value) async {
    _sharpness = value.clamp(0.0, 1.0);
    if (_enabled) await _apply(engine);
  }

  // ── Presets ───────────────────────────────────────────────────────────────

  Future<void> applyPreset(RtcEngine engine, BeautyPreset preset) async {
    switch (preset) {
      case BeautyPreset.natural:
        _smoothness = 0.3;
        _whitening  = 0.2;
        _redness    = 0.1;
        _sharpness  = 0.2;
      case BeautyPreset.soft:
        _smoothness = 0.7;
        _whitening  = 0.5;
        _redness    = 0.2;
        _sharpness  = 0.1;
      case BeautyPreset.glamour:
        _smoothness = 0.9;
        _whitening  = 0.8;
        _redness    = 0.3;
        _sharpness  = 0.4;
      case BeautyPreset.clear:
        _smoothness = 0.2;
        _whitening  = 0.3;
        _redness    = 0.0;
        _sharpness  = 0.8;
    }
    _enabled = true;
    await _apply(engine);
  }

  // ── Private ───────────────────────────────────────────────────────────────

  Future<void> _apply(RtcEngine engine) async {
    await engine.setBeautyEffectOptions(
      enabled: true,
      options: BeautyOptions(
        lighteningContrastLevel:
            LighteningContrastLevel.lighteningContrastNormal,
        lighteningLevel: _whitening,   // skin whitening/brightening
        smoothnessLevel: _smoothness,  // skin smoothing
        rednessLevel:    _redness,     // redness reduction
        sharpnessLevel:  _sharpness,   // image sharpness
      ),
    );
  }
}

enum BeautyPreset { natural, soft, glamour, clear }
