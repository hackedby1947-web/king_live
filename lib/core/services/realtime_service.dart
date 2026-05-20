import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../constants/api_constants.dart';
import '../models/realtime_event.dart';

class RealtimeService {
  static const _pingInterval   = Duration(seconds: 5); // faster for pk.ended delivery
  static const _reconnectDelay = Duration(seconds: 3);
  static const _maxRetries     = 10;
  static const _connectTimeout = Duration(seconds: 10);

  final FlutterSecureStorage _storage;

  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _sub;
  Timer? _pingTimer;
  Timer? _reconnectTimer;

  final _controller = StreamController<RealtimeEvent>.broadcast();

  bool    _cleaning            = false; // true during _cleanUp to suppress _onDone
  bool    _intentionalDisconnect = false;
  bool    _isConnected         = false;
  int     _retryCount          = 0;
  String? _currentRoomId;

  RealtimeService({required FlutterSecureStorage storage})
      : _storage = storage;

  Stream<RealtimeEvent> get events      => _controller.stream;
  bool                  get isConnected => _isConnected;

  // ── Connect ────────────────────────────────────────────────────────────────

  Future<void> connect() async {
    await _cleanUp();

    final token = await _storage.read(key: 'auth_token');
    if (token == null) {
      debugPrint('[WS] No token — skip connect');
      return;
    }

    _intentionalDisconnect = false;
    _cleaning              = false;

    try {
      final uri = Uri.parse('${ApiConstants.wsUrl}?token=$token');
      debugPrint('[WS] Connecting → $uri');

      _channel = WebSocketChannel.connect(uri);

      // Wait for actual handshake
      await _channel!.ready.timeout(
        _connectTimeout,
        onTimeout: () => throw TimeoutException('WS handshake timed out'),
      );

      _isConnected = true;
      _retryCount  = 0;

      _sub = _channel!.stream.listen(
        _onMessage,
        onError: _onError,
        onDone:  _onDone,
        cancelOnError: false,
      );

      _startPing();
      _emit(RealtimeEvent.connected());
      debugPrint('[WS] Connected ✓');

      // NOTE: We do NOT auto-rejoin rooms here.
      // The LiveRoomBloc handles room.join explicitly when entering a room.
      // Auto-rejoining caused stale room IDs to be sent after reconnect,
      // which made the server close the connection.

    } on TimeoutException catch (e) {
      debugPrint('[WS] Timeout: $e');
      _isConnected = false;
      _scheduleReconnect();
    } catch (e) {
      debugPrint('[WS] Connect error: $e');
      _isConnected = false;
      _scheduleReconnect();
    }
  }

  /// Called after login/register — always fresh connection, no room rejoin
  /// Called when app resumes from background — force fresh reconnect
  Future<void> forceReconnect() async {
    debugPrint('[WS] forceReconnect — app resumed');
    _retryCount = 0;
    _intentionalDisconnect = false;

    // Cancel any pending reconnect timer
    _reconnectTimer?.cancel();
    _reconnectTimer = null;

    // If already connected, verify with a ping — if no pong, reconnect
    if (_isConnected && _channel != null) {
      try {
        _sendRaw({'type': 'ping'});
        // Give it 3 seconds to respond, if not then reconnect
        await Future.delayed(const Duration(seconds: 3));
        if (_isConnected) {
          debugPrint('[WS] forceReconnect — still connected, skipping');
          return;
        }
      } catch (_) {}
    }

    // Disconnect cleanly then reconnect
    _isConnected = false;
    try {
      await _channel?.sink.close();
    } catch (_) {}
    _channel = null;

    await connect();

    // Rejoin room if we were in one
    if (_currentRoomId != null) {
      await Future.delayed(const Duration(milliseconds: 300));
      if (_isConnected && _currentRoomId != null) {
        debugPrint('[WS] forceReconnect — rejoining $_currentRoomId');
        _sendRaw({'type': 'room.join', 'room_id': _currentRoomId});
      }
    }
  }

  Future<void> reconnectWithNewToken() async {
    _retryCount    = 0;
    _currentRoomId = null; // clear stale room from previous session
    await connect();
  }

  void disconnect() {
    _intentionalDisconnect = true;
    _currentRoomId         = null;
    _cleanUp();
  }

  // ── Room ───────────────────────────────────────────────────────────────────

  void joinRoom(String roomId) {
    _currentRoomId = roomId;
    _send({'type': 'room.join', 'room_id': roomId});
  }

  /// Clears the current room — call when leaving a room screen
  void clearRoom() {
    _currentRoomId = null;
  }

  void sendStreamEnd(String roomId) =>
      _send({'type': 'stream.end', 'room_id': roomId});

  void leaveRoom(String roomId) {
    _send({'type': 'room.leave', 'room_id': roomId});
    if (_currentRoomId == roomId) _currentRoomId = null;
  }

  // ── Chat ───────────────────────────────────────────────────────────────────

  void sendChat(String roomId, String message) {
    _send({'type': 'chat.message', 'room_id': roomId, 'message': message});
  }

  // ── Seats ──────────────────────────────────────────────────────────────────

  void requestSeat(String roomId, int seatIndex) {
    _send({'type': 'seat.request', 'room_id': roomId, 'seat_index': seatIndex});
  }

  void respondSeat(String roomId, String userId, bool accepted, int seatIndex) {
    _send({
      'type':       'seat.response',
      'room_id':    roomId,
      'user_id':    userId,
      'accepted':   accepted,
      'seat_index': seatIndex,
    });
  }

  void leaveSeat(String roomId, int seatIndex) {
    _send({'type': 'seat.leave', 'room_id': roomId, 'seat_index': seatIndex});
  }

  // ── Gifts ──────────────────────────────────────────────────────────────────

  void sendGift(String roomId, int giftId, int targetUserId, int quantity) {
    _send({
      'type':           'gift.send',
      'room_id':        roomId,
      'gift_id':        giftId,
      'target_user_id': targetUserId,
      'quantity':       quantity,
    });
  }

  // ── Video call ─────────────────────────────────────────────────────────────

  void sendCallRequest(String roomId, String userId) {
    _send({'type': 'call.request', 'room_id': roomId, 'user_id': userId});
  }

  void respondCallRequest(String roomId, String userId, bool accepted) {
    _send({
      'type':     'call.response',
      'room_id':  roomId,
      'user_id':  userId,
      'accepted': accepted,
    });
  }

  void leaveCall(String roomId) {
    _send({'type': 'call.leave', 'room_id': roomId});
  }

  void kickFromCall(String roomId, String userId) {
    _send({'type': 'call.kick', 'room_id': roomId, 'user_id': userId});
  }

  void kickFromRoom(String roomId, String userId) {
    _send({'type': 'mod.kick', 'room_id': roomId, 'user_id': userId});
  }

  void banFromRoom(String roomId, String userId) {
    _send({'type': 'mod.room_ban', 'room_id': roomId, 'user_id': userId});
  }

  void lockSeat(String roomId, int seatIndex, bool lock) {
    _send({'type': 'seat.lock', 'room_id': roomId, 'seat_index': seatIndex, 'lock': lock});
  }

  void deboardSeat(String roomId, int seatIndex) {
    _send({'type': 'seat.deboard', 'room_id': roomId, 'seat_index': seatIndex});
  }

  // ── PK ─────────────────────────────────────────────────────────────────────

  void sendPkInvite(String targetRoomId) {
    _send({'type': 'pk.invite', 'target_room_id': targetRoomId});
  }

  void sendPkInviteToUser(String roomId, int targetUserId) {
    _send({
      'type':           'pk.invite_user',
      'room_id':        roomId,
      'target_user_id': targetUserId,
    });
  }

  void sendRandomPkToggle(String roomId, bool enabled, String type) =>
      _send({'type': 'pk.random_toggle', 'room_id': roomId, 'enabled': enabled, 'room_type': type});

  void sendVideoPlay(String roomId, String videoUrl, double position) =>
      _send({'type': 'video.play', 'room_id': roomId, 'video_url': videoUrl, 'position': position});

  void sendVideoPause(String roomId, double position) =>
      _send({'type': 'video.pause', 'room_id': roomId, 'position': position});

  void sendVideoSeek(String roomId, double position) =>
      _send({'type': 'video.seek', 'room_id': roomId, 'position': position});

  void sendVideoStop(String roomId) =>
      _send({'type': 'video.stop', 'room_id': roomId});

  void sendScreenShare(String roomId, bool sharing, String? youtubeUrl) {
    _send({
      'type':        'screen.share',
      'room_id':     roomId,
      'sharing':     sharing,
      'youtube_url': youtubeUrl,
    });
  }

  void sendSeatEmoji(String roomId, int emojiIndex) {
    _send({'type': 'seat.emoji', 'room_id': roomId, 'emoji_index': emojiIndex});
  }

  void sendBgChange(String roomId, String bgUrl) {
    _send({'type': 'room.bg_change', 'room_id': roomId, 'bg_url': bgUrl});
  }

  void sendPkInviteToFollowers(String roomId) {
    _send({'type': 'pk.invite_followers', 'room_id': roomId});
  }

  void respondPk(String pkSessionId, bool accepted) {
    _send({
      'type':          'pk.response',
      'pk_session_id': pkSessionId,
      'accepted':      accepted,
    });
  }

  // ── Game ───────────────────────────────────────────────────────────────────

  void sendGameEvent(String roomId, Map<String, dynamic> eventData) {
    _send({'type': 'game.event', 'room_id': roomId, 'event_data': eventData});
  }

  // ── Moderation ─────────────────────────────────────────────────────────────

  void kickUser(String roomId, String userId) {
    _send({'type': 'mod.kick', 'room_id': roomId, 'user_id': userId});
  }

  void silenceUser(String roomId, String userId, int seconds) {
    _send({
      'type':     'mod.silence',
      'room_id':  roomId,
      'user_id':  userId,
      'duration': seconds,
    });
  }

  // ── Private ────────────────────────────────────────────────────────────────

  void _onMessage(dynamic raw) {
    try {
      final data = jsonDecode(raw as String) as Map<String, dynamic>;
      final type = data['type'] as String? ?? 'unknown';
      debugPrint('[WS] ← $type');
      // Don't re-emit 'connected' from server — we emit it ourselves after handshake
      if (type == 'connected') return;
      _emit(RealtimeEvent.fromJson(data));
    } catch (e) {
      debugPrint('[WS] Parse error: $e  raw=$raw');
    }
  }

  void _onError(dynamic error) {
    if (_cleaning) return;
    debugPrint('[WS] Error: $error');
    _isConnected = false;
    _emit(RealtimeEvent.error(error.toString()));
    if (!_intentionalDisconnect) _scheduleReconnect();
  }

  void _onDone() {
    if (_cleaning) return; // ignore close triggered by our own _cleanUp
    debugPrint('[WS] Connection closed by server');
    _isConnected = false;
    _emit(RealtimeEvent.disconnected());
    if (!_intentionalDisconnect) _scheduleReconnect();
  }

  void _scheduleReconnect() {
    if (_intentionalDisconnect) return;
    if (_retryCount >= _maxRetries) {
      debugPrint('[WS] Max retries — giving up');
      return;
    }
    _retryCount++;
    // Use a much shorter initial delay when we're in a room so we reconnect
    // before the server's WS-disconnect grace period expires (which would
    // broadcast room.ended to all viewers). After the first fast retry the
    // normal exponential backoff resumes.
    final delay = (_retryCount == 1 && _currentRoomId != null)
        ? const Duration(milliseconds: 500)
        : _reconnectDelay * _retryCount;
    debugPrint('[WS] Retry $_retryCount in ${delay.inMilliseconds}ms');
    _reconnectTimer = Timer(delay, connect);
  }

  void _startPing() {
    _pingTimer?.cancel();
    _pingTimer = Timer.periodic(_pingInterval, (_) {
      if (_isConnected) _sendRaw({'type': 'ping'});
    });
  }

  void _send(Map<String, dynamic> data) {
    if (!_isConnected || _channel == null) {
      debugPrint('[WS] DROP (disconnected): ${data['type']}');
      return;
    }
    _sendRaw(data);
  }

  void _sendRaw(Map<String, dynamic> data) {
    try {
      _channel?.sink.add(jsonEncode(data));
      debugPrint('[WS] → ${data['type']}');
    } catch (e) {
      debugPrint('[WS] Send error: $e');
    }
  }

  void _emit(RealtimeEvent event) {
    if (!_controller.isClosed) _controller.add(event);
  }

  Future<void> _cleanUp() async {
    _cleaning = true;
    _pingTimer?.cancel();
    _reconnectTimer?.cancel();
    _pingTimer      = null;
    _reconnectTimer = null;
    _isConnected    = false;

    final sub = _sub;
    final ch  = _channel;
    _sub     = null;
    _channel = null;

    try { await sub?.cancel(); } catch (_) {}
    try { await ch?.sink.close(); } catch (_) {}

    _cleaning = false;
  }

  void dispose() {
    disconnect();
    _controller.close();
  }
}