import 'package:agora_rtc_engine/agora_rtc_engine.dart';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';

import '../constants/api_constants.dart';
import '../services/app_config_service.dart';

class AgoraService {
  RtcEngine? _engine;
  bool   _initialized = false;
  String _initializedAppId = '';
  bool _inChannel   = false;

  ValueChanged<int>?    onUserJoined;
  ValueChanged<int>?    onUserOffline;
  void Function(int uid, bool muted)? onRemoteVideoMuted;
  ValueChanged<int>?    onUserSpeaking;   // NEW
  VoidCallback?         onJoinedChannel;
  ValueChanged<String>? onError;

  RtcEngine? get engine        => _engine;
  bool get isInitialized       => _initialized;
  bool get inChannel           => _inChannel;

  // ───────────────── INIT ─────────────────

  Future<void> initialize({required bool isVideo}) async {
    // If already initialized with same App ID — skip
    final currentAppId = AppConfigService.instance?.agoraAppId ?? ApiConstants.agoraAppId;
    if (_initialized && _engine != null && _initializedAppId == currentAppId) return;
    // App ID changed or first init — dispose old engine first
    if (_initialized && _engine != null) {
      await _engine!.leaveChannel();
      await _engine!.release();
      _engine = null;
      _initialized = false;
    }

    if (isVideo) {
      final statuses = await [
        Permission.camera,
        Permission.microphone,
      ].request();

      if (statuses[Permission.camera] != PermissionStatus.granted ||
          statuses[Permission.microphone] != PermissionStatus.granted) {
        throw Exception('Camera and microphone permissions are required.');
      }
    } else {
      final status = await Permission.microphone.request();
      if (status != PermissionStatus.granted) {
        throw Exception('Microphone permission is required.');
      }
    }

    _engine = createAgoraRtcEngine();

    await _engine!.initialize(
      RtcEngineContext(
        appId: () {
          final id = AppConfigService.instance?.agoraAppId ?? ApiConstants.agoraAppId;
          debugPrint('[AgoraService] 🎙️ Initializing with App ID: $id');
          return id;
        }(),
        channelProfile: ChannelProfileType.channelProfileLiveBroadcasting,
        logConfig: const LogConfig(level: LogLevel.logLevelWarn),
      ),
    );

    // EVENT HANDLERS
    _engine!.registerEventHandler(
      RtcEngineEventHandler(

        onJoinChannelSuccess: (connection, elapsed) {
          debugPrint('[Agora] Joined channel: ${connection.channelId}');
          _inChannel = true;
          onJoinedChannel?.call();
        },

        onLeaveChannel: (connection, stats) {
          debugPrint('[Agora] Left channel');
          _inChannel = false;
        },

        onUserJoined: (connection, remoteUid, elapsed) {
          debugPrint('[Agora] Remote joined: $remoteUid');
          onUserJoined?.call(remoteUid);
        },

        onUserOffline: (connection, remoteUid, reason) {
          debugPrint('[Agora] Remote left: $remoteUid');
          onUserOffline?.call(remoteUid);
        },

        onRemoteVideoStateChanged: (connection, remoteUid, state, reason, elapsed) {
          // state: 0=stopped, 1=starting, 2=decoding(playing), 3=frozen
          // reason: 5=remote muted, 6=remote unmuted
          debugPrint('[Agora] RemoteVideoState uid=$remoteUid state=${state.index} reason=${reason.index}');

          if (state.index == 2) {
            // Video is actively decoding — camera is ON regardless of reason
            onRemoteVideoMuted?.call(remoteUid, false);
          } else if (state.index == 0) {
            // Video stopped — camera is OFF
            onRemoteVideoMuted?.call(remoteUid, true);
          } else if (reason.index == 5) {
            // Explicitly muted by remote
            onRemoteVideoMuted?.call(remoteUid, true);
          } else if (reason.index == 6) {
            // Explicitly unmuted by remote
            onRemoteVideoMuted?.call(remoteUid, false);
          }
        },

        // 🔥 SPEAKING DETECTION
        onAudioVolumeIndication: (connection, speakers, speakerNumber, totalVolume) {

  for (final speaker in speakers) {

    if (speaker.volume! > 30) {
      debugPrint('[Agora] speaking uid=${speaker.uid}');
      onUserSpeaking?.call(speaker.uid ?? 0);
    }

  }

},

        onError: (err, msg) {
          debugPrint('[Agora] ❌ Error code=$err — $msg');
          onError?.call(msg);
        },

        onTokenPrivilegeWillExpire: (connection, token) {
          debugPrint('[Agora] ⚠️ Token will expire');
        },

        onConnectionStateChanged: (connection, state, reason) {
          debugPrint('[Agora] 🔌 Connection state=$state reason=$reason');
        },

        onRequestToken: (connection) {
          debugPrint('[Agora] 🔑 Token expired — need refresh');
        },

      ),
    );

    // ENABLE AUDIO / VIDEO

    if (isVideo) {
      await _engine!.enableVideo();
      await _engine!.enableAudio();

      await _engine!.setVideoEncoderConfiguration(
        const VideoEncoderConfiguration(
          dimensions: VideoDimensions(width: 960, height: 540),
          frameRate: 30,
          bitrate: 0,
          orientationMode: OrientationMode.orientationModeAdaptive,
          degradationPreference: DegradationPreference.maintainBalanced,
        ),
      );
    } else {
      await _engine!.disableVideo();
      await _engine!.enableAudio();

      await _engine!.setAudioProfile(
        profile: AudioProfileType.audioProfileMusicHighQualityStereo,
        scenario: AudioScenarioType.audioScenarioChatroom,
      );
    }

    // ENABLE SPEAKING DETECTION
    await _engine!.enableAudioVolumeIndication(
      interval: 200,
      smooth: 3,
      reportVad: true,
    );

    _initialized = true;
    _initializedAppId = currentAppId;

    debugPrint('[Agora] Initialized. isVideo=$isVideo appId=${currentAppId.substring(0, 8)}...');
  }

  // ───────────────── JOIN CHANNEL ─────────────────

  Future<void> joinChannel({
    required String token,
    required String channelId,
    required int uid,
    required bool isHost,
  }) async {

    if (!_initialized || _engine == null) {
      debugPrint('[Agora] Cannot join — not initialized');
      return;
    }

    await _engine!.setClientRole(
      role: isHost
          ? ClientRoleType.clientRoleBroadcaster
          : ClientRoleType.clientRoleAudience,
    );

    await _engine!.joinChannel(
      token: token,
      channelId: channelId,
      uid: uid,
      options: ChannelMediaOptions(
        channelProfile: ChannelProfileType.channelProfileLiveBroadcasting,
        clientRoleType: isHost
            ? ClientRoleType.clientRoleBroadcaster
            : ClientRoleType.clientRoleAudience,
        publishCameraTrack: isHost,
        publishMicrophoneTrack: isHost,
        autoSubscribeAudio: true,
        autoSubscribeVideo: true,
      ),
    );

    if (isHost) {
      await _engine!.startPreview();
    }

    debugPrint('[Agora] joinChannel called. channel=$channelId uid=$uid isHost=$isHost');
  }

  // ───────────────── CONTROLS ─────────────────

  Future<void> muteLocalAudio(bool muted) async {
    await _engine?.muteLocalAudioStream(muted);
  }

  Future<void> muteLocalVideo(bool muted) async {
    await _engine?.muteLocalVideoStream(muted);

    if (muted) {
      await _engine?.stopPreview();
      // Stop publishing video track to remote users
      await _engine?.updateChannelMediaOptions(
        const ChannelMediaOptions(publishCameraTrack: false),
      );
    } else {
      await _engine?.startPreview();
      // Start publishing video track to remote users
      await _engine?.updateChannelMediaOptions(
        const ChannelMediaOptions(publishCameraTrack: true),
      );
    }
    debugPrint('[Agora] Camera ${muted ? "off" : "on"} — publishing=${!muted}');
  }

  // ── Voice Effects ─────────────────────────────────────────────────────────

  String? _activeVoiceEffect;
  String? get activeVoiceEffect => _activeVoiceEffect;

  /// Apply a voice effect preset. Pass null to turn off.
  Future<void> setVoiceEffect(String? effectKey) async {
    if (_engine == null) return;

    // Reset all effects first
    await _engine!.setVoiceConversionPreset(VoiceConversionPreset.voiceConversionOff);
    await _engine!.setAudioEffectPreset(AudioEffectPreset.audioEffectOff);
    await _engine!.setLocalVoicePitch(1.0);

    _activeVoiceEffect = effectKey;
    if (effectKey == null) return;

    switch (effectKey) {
      case 'child':
        // High pitch + sweet preset = convincing child voice
        await _engine!.setVoiceConversionPreset(VoiceConversionPreset.voiceChangerSweet);
        await _engine!.setLocalVoicePitch(1.7);
      case 'female':
        await _engine!.setVoiceConversionPreset(VoiceConversionPreset.voiceChangerSweet);
      case 'male':
        await _engine!.setVoiceConversionPreset(VoiceConversionPreset.voiceChangerSolid);
      case 'giant':
        await _engine!.setVoiceConversionPreset(VoiceConversionPreset.voiceChangerDarthVader);
        await _engine!.setLocalVoicePitch(0.6);
      case 'robot':
        await _engine!.setVoiceConversionPreset(VoiceConversionPreset.voiceChangerShinChan);
      case 'chipmunk':
        await _engine!.setLocalVoicePitch(1.9);
      case 'oldman':
        await _engine!.setVoiceConversionPreset(VoiceConversionPreset.voiceChangerBass);
        await _engine!.setLocalVoicePitch(0.75);
      case 'ktv':
        await _engine!.setAudioEffectPreset(AudioEffectPreset.roomAcousticsKtv);
      case 'ethereal':
        await _engine!.setAudioEffectPreset(AudioEffectPreset.roomAcousticsEthereal);
      case 'bass':
        await _engine!.setVoiceConversionPreset(VoiceConversionPreset.voiceChangerBass);
    }
  }

  Future<void> switchCamera() async {
    await _engine?.switchCamera();
  }

  Future<void> setSpeakerphone(bool speaker) async {
    await _engine?.setEnableSpeakerphone(speaker);
  }

  Future<void> setClientRole(bool isBroadcaster, {bool publishCamera = false}) async {
    final role = isBroadcaster
        ? ClientRoleType.clientRoleBroadcaster
        : ClientRoleType.clientRoleAudience;

    await _engine?.setClientRole(role: role);

    await _engine?.updateChannelMediaOptions(
      ChannelMediaOptions(
        clientRoleType:         role,
        // Only broadcasters can publish — audience cannot
        publishMicrophoneTrack: isBroadcaster,
        publishCameraTrack:     isBroadcaster ? publishCamera : false,
        autoSubscribeAudio:     true,
        autoSubscribeVideo:     true,
      ),
    );
    debugPrint('[Agora] setClientRole broadcaster=$isBroadcaster publishCamera=$publishCamera');
  }

  // ── Audio Mixing (music for all listeners) ──────────────────────────────

  // ── Screen Share ────────────────────────────────────────────────────────

  bool _isScreenSharing = false;
  bool get isScreenSharing => _isScreenSharing;

  /// Start screen capture and publish as a secondary video track.
  /// On Android this captures the entire screen.
  /// On iOS requires Broadcast Extension (ReplayKit).
  Future<bool> startScreenShare() async {
    if (_engine == null || !_initialized) return false;
    try {
      await _engine!.startScreenCapture(
        const ScreenCaptureParameters2(
          captureAudio: false,
          captureVideo: true,
          videoParams: ScreenVideoParameters(
            dimensions: VideoDimensions(width: 1280, height: 720),
            frameRate: 15,
            bitrate: 1000,
          ),
        ),
      );
      await _engine!.updateChannelMediaOptions(
        const ChannelMediaOptions(
          publishScreenCaptureVideo: true,
          publishScreenCaptureAudio: false,
          publishCameraTrack:        false,
        ),
      );
      _isScreenSharing = true;
      debugPrint('[Agora] Screen share started');
      return true;
    } catch (e) {
      debugPrint('[Agora] Screen share error: $e');
      return false;
    }
  }

  Future<void> stopScreenShare() async {
    if (_engine == null) return;
    try {
      await _engine!.stopScreenCapture();
      await _engine!.updateChannelMediaOptions(
        const ChannelMediaOptions(
          publishScreenCaptureVideo: false,
          publishCameraTrack:        true,
        ),
      );
      _isScreenSharing = false;
      debugPrint('[Agora] Screen share stopped');
    } catch (e) {
      debugPrint('[Agora] Stop screen share error: $e');
    }
  }

  Future<void> startAudioMix(String filePath) async {
    await _engine?.startAudioMixing(
      filePath: filePath,
      loopback: false, // false = audience hears it
      cycle:    1,
    );
  }

  Future<void> pauseAudioMix() async {
    await _engine?.pauseAudioMixing();
  }

  Future<void> resumeAudioMix() async {
    await _engine?.resumeAudioMixing();
  }

  Future<void> stopAudioMix() async {
    await _engine?.stopAudioMixing();
  }

  // ── PK opponent stream — second Agora engine ───────────────────────────────
  // We use a second RtcEngine instance to subscribe to the opponent's channel
  // while the main engine stays on the current room's channel.
  RtcEngine? _pkEngine;
  bool       _pkEngineActive = false;
  VoidCallback? onPkEngineReady;

  bool get pkEngineActive => _pkEngineActive;

  Future<void> startPkOpponentStream({
    required String channelId,
    required String token,
    required int    uid,
  }) async {
    await stopPkOpponentStream(); // clean up any previous
    try {
      _pkEngine = createAgoraRtcEngine();
      await _pkEngine!.initialize(RtcEngineContext(
        appId:         _initializedAppId,
        channelProfile: ChannelProfileType.channelProfileLiveBroadcasting,
      ));
      await _pkEngine!.setClientRole(role: ClientRoleType.clientRoleAudience);
      await _pkEngine!.enableVideo();
      await _pkEngine!.enableAudio();
      await _pkEngine!.joinChannel(
        token:     token,
        channelId: channelId,
        uid:       uid,
        options:   const ChannelMediaOptions(
          clientRoleType:        ClientRoleType.clientRoleAudience,
          autoSubscribeVideo:    true,
          autoSubscribeAudio:    true,
          publishMicrophoneTrack: false,
          publishCameraTrack:    false,
        ),
      );
      _pkEngineActive = true;
      _pkOpponentChannelId = channelId;
      _pkOpponentToken     = token;
      _pkOpponentUid       = uid;
      debugPrint('[Agora] PK second engine joined: channel=$channelId uid=$uid');
      // Notify listeners that PK engine is ready to render
      onPkEngineReady?.call();
    } catch (e) {
      debugPrint('[Agora] PK second engine error: $e');
      _pkEngine?.release();
      _pkEngine = null;
      _pkEngineActive = false;
    }
  }

  Future<void> stopPkOpponentStream() async {
    if (_pkEngine != null) {
      await _pkEngine!.leaveChannel();
      await _pkEngine!.release();
      _pkEngine = null;
      _pkEngineActive = false;
    }
    clearPkOpponentStream();
  }

  /// Get remote video view from the PK (second) engine
  Widget pkRemoteVideoView(int uid) {
    if (_pkEngine == null || _pkOpponentChannelId == null) {
      return const SizedBox.shrink();
    }
    return AgoraVideoView(
      controller: VideoViewController.remote(
        rtcEngine: _pkEngine!,
        canvas: VideoCanvas(
          uid:        uid,
          renderMode: RenderModeType.renderModeHidden,
        ),
        connection: RtcConnection(channelId: _pkOpponentChannelId!),
      ),
    );
  }

  // ── PK opponent stream subscription ─────────────────────────────────────
  // Subscribe to opponent's channel without leaving the main channel.
  // Uses a separate RtcConnection for the opponent's channel.
  // This allows split-screen PK without interrupting the host's own stream.
  
  String? _pkOpponentChannelId;
  String? _pkOpponentToken;
  int?    _pkOpponentUid;

  String? get pkOpponentChannelId => _pkOpponentChannelId;
  String? get pkOpponentToken     => _pkOpponentToken;
  int?    get pkOpponentUid       => _pkOpponentUid;

  void setPkOpponentStream({
    required String channelId,
    required String token,
    required int    uid,
  }) {
    _pkOpponentChannelId = channelId;
    _pkOpponentToken     = token;
    _pkOpponentUid       = uid;
    debugPrint('[Agora] PK opponent stream set: channel=$channelId uid=$uid');
  }

  void clearPkOpponentStream() {
    _pkOpponentChannelId = null;
    _pkOpponentToken     = null;
    _pkOpponentUid       = null;
    debugPrint('[Agora] PK opponent stream cleared');
  }

  Future<void> leaveChannel() async {
    await _engine?.leaveChannel();
    _inChannel = false;
    debugPrint('[Agora] Left channel');
  }

  Future<void> startVideoPreview() async {
    await _engine?.startPreview();
  }

  Future<void> stopVideoPreview() async {
    await _engine?.stopPreview();
  }

  // ───────────────── VIDEO VIEWS ─────────────────

  Widget localVideoView() {
    if (_engine == null) return const SizedBox.shrink();

    return AgoraVideoView(
      controller: VideoViewController(
        rtcEngine: _engine!,
        canvas: const VideoCanvas(
          uid: 0,
          renderMode: RenderModeType.renderModeHidden,
          mirrorMode: VideoMirrorModeType.videoMirrorModeEnabled,
        ),
      ),
    );
  }

  Widget remoteVideoView(int uid, String channelId) {
    if (_engine == null) return const SizedBox.shrink();

    return AgoraVideoView(
      controller: VideoViewController.remote(
        rtcEngine: _engine!,
        canvas: VideoCanvas(
          uid: uid,
          renderMode: RenderModeType.renderModeHidden,
          mirrorMode: VideoMirrorModeType.videoMirrorModeEnabled,
        ),
        connection: RtcConnection(channelId: channelId),
      ),
    );
  }

  // ───────────────── DISPOSE ─────────────────

  Future<void> dispose() async {
    if (_inChannel) {
      await _engine?.leaveChannel();
    }

    await _engine?.release();

    _engine      = null;
    _initialized = false;
    _inChannel   = false;

    onUserJoined    = null;
    onUserOffline        = null;
    onRemoteVideoMuted   = null;
    _activeVoiceEffect   = null;
    onUserSpeaking  = null;
    onJoinedChannel = null;
    onError         = null;

    debugPrint('[Agora] Disposed');
  }
}