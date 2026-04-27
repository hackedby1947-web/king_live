import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../api/chat_api.dart';
import '../models/dm_models.dart';
import '../../../core/services/realtime_service.dart';

// ── Events ────────────────────────────────────────────────────────────────────

abstract class ChatEvent {}

class LoadConversationsEvent extends ChatEvent {}

class OpenConversationEvent extends ChatEvent {
  final int userId;
  OpenConversationEvent(this.userId);
}

class LoadMessagesEvent extends ChatEvent {
  final int conversationId;
  final bool loadMore;
  LoadMessagesEvent(this.conversationId, {this.loadMore = false});
}

class SendTextEvent extends ChatEvent {
  final int    conversationId;
  final String text;
  SendTextEvent(this.conversationId, this.text);
}

class SendImageEvent extends ChatEvent {
  final int    conversationId;
  final String filePath;
  SendImageEvent(this.conversationId, this.filePath);
}

class SendGiftEvent extends ChatEvent {
  final int conversationId;
  final int giftId;
  final int quantity;
  SendGiftEvent(this.conversationId, this.giftId, this.quantity);
}

class MessageReceivedEvent extends ChatEvent {
  final DmMessage message;
  MessageReceivedEvent(this.message);
}

class ClearUnreadEvent extends ChatEvent {}
class FetchUnreadCountEvent extends ChatEvent {}

// ── State ─────────────────────────────────────────────────────────────────────

class ChatState {
  final List<DmConversation> conversations;
  final bool                 convsLoading;
  final String?              convsError;

  final int?             activeConvId;
  final DmUser?          activeOtherUser;
  final List<DmMessage>  messages;
  final bool             msgsLoading;
  final bool             hasMoreMessages;
  final String?          msgsError;
  final bool             sending;
  final int              unreadCount;

  const ChatState({
    this.conversations   = const [],
    this.convsLoading    = false,
    this.convsError,
    this.activeConvId,
    this.activeOtherUser,
    this.messages        = const [],
    this.msgsLoading     = false,
    this.hasMoreMessages = true,
    this.msgsError,
    this.sending         = false,
    this.unreadCount     = 0,
  });

  ChatState copyWith({
    List<DmConversation>? conversations,
    bool?                 convsLoading,
    String?               convsError,
    int?                  activeConvId,
    DmUser?               activeOtherUser,
    List<DmMessage>?      messages,
    bool?                 msgsLoading,
    bool?                 hasMoreMessages,
    String?               msgsError,
    bool?                 sending,
    int?                  unreadCount,
  }) =>
      ChatState(
        conversations:   conversations   ?? this.conversations,
        convsLoading:    convsLoading    ?? this.convsLoading,
        convsError:      convsError,
        activeConvId:    activeConvId    ?? this.activeConvId,
        activeOtherUser: activeOtherUser ?? this.activeOtherUser,
        messages:        messages        ?? this.messages,
        msgsLoading:     msgsLoading     ?? this.msgsLoading,
        hasMoreMessages: hasMoreMessages ?? this.hasMoreMessages,
        msgsError:       msgsError,
        sending:         sending         ?? this.sending,
        unreadCount:     unreadCount     ?? this.unreadCount,
      );
}

// ── BLoC ──────────────────────────────────────────────────────────────────────

class ChatBloc extends Bloc<ChatEvent, ChatState> {
  final ChatApi         _api;
  final RealtimeService _realtime;
  StreamSubscription?   _wsSub;

  ChatBloc({required ChatApi api, required RealtimeService realtime})
      : _api      = api,
        _realtime = realtime,
        super(const ChatState()) {
    on<LoadConversationsEvent>(_onLoadConversations);
    on<OpenConversationEvent>(_onOpenConversation);
    on<LoadMessagesEvent>(_onLoadMessages);
    on<SendTextEvent>(_onSendText);
    on<SendImageEvent>(_onSendImage);
    on<SendGiftEvent>(_onSendGift);
    on<MessageReceivedEvent>(_onMessageReceived);
    on<ClearUnreadEvent>((_, emit) => emit(state.copyWith(unreadCount: 0)));
    on<FetchUnreadCountEvent>(_onFetchUnread);
    _listenWs();
  }

  void _listenWs() {
    _wsSub = _realtime.events.listen((ev) {
      if (ev.type == 'dm.message') {
        try {
          final msg = DmMessage.fromJson(
              ev.data['message'] as Map<String, dynamic>);
          // Only increment badge if this conversation is not currently open
          if (msg.conversationId != state.activeConvId) {
            emit(state.copyWith(unreadCount: state.unreadCount + 1));
          }
          add(MessageReceivedEvent(msg));
        } catch (_) {}
      }
    });
  }

  Future<void> _onFetchUnread(
      FetchUnreadCountEvent e, Emitter<ChatState> emit) async {
    try {
      final count = await _api.getUnreadCount();
      emit(state.copyWith(unreadCount: count));
    } catch (_) {}
  }

  @override
  Future<void> close() {
    _wsSub?.cancel();
    return super.close();
  }

  Future<void> _onLoadConversations(
      LoadConversationsEvent e, Emitter<ChatState> emit) async {
    emit(state.copyWith(convsLoading: true));
    try {
      final convs = await _api.getConversations();
      emit(state.copyWith(conversations: convs, convsLoading: false));
    } catch (err) {
      emit(state.copyWith(
          convsLoading: false, convsError: err.toString()));
    }
  }

  Future<void> _onOpenConversation(
      OpenConversationEvent e, Emitter<ChatState> emit) async {
    debugPrint('[ChatBloc] OpenConversationEvent userId=${e.userId}');
    emit(state.copyWith(msgsLoading: true, messages: []));
    try {
      final data      = await _api.findOrCreate(e.userId);
      debugPrint('[ChatBloc] findOrCreate response: $data');
      final convId    = data['conversation_id'] as int;
      final otherUser = DmUser.fromJson(
          data['other_user'] as Map<String, dynamic>);

      final msgs = await _api.getMessages(convId);
      debugPrint('[ChatBloc] loaded ${msgs.length} messages, convId=$convId');

      emit(state.copyWith(
        activeConvId:    convId,
        activeOtherUser: otherUser,
        messages:        msgs.reversed.toList(),
        msgsLoading:     false,
        hasMoreMessages: msgs.length >= 50,
      ));
      debugPrint('[ChatBloc] state.activeConvId=${state.activeConvId}');
    } catch (err, stack) {
      debugPrint('[ChatBloc] OpenConversation ERROR: $err');
      debugPrint('[ChatBloc] Stack: $stack');
      emit(state.copyWith(
          msgsLoading: false, msgsError: err.toString()));
    }
  }

  Future<void> _onLoadMessages(
      LoadMessagesEvent e, Emitter<ChatState> emit) async {
    if (!state.hasMoreMessages || state.msgsLoading) return;
    emit(state.copyWith(msgsLoading: true));
    try {
      final page = (state.messages.length ~/ 50) + 1;
      final msgs = await _api.getMessages(e.conversationId, page: page);
      final all  = [...msgs.reversed.toList(), ...state.messages];
      emit(state.copyWith(
        messages:        all,
        msgsLoading:     false,
        hasMoreMessages: msgs.length >= 50,
      ));
    } catch (err) {
      emit(state.copyWith(msgsLoading: false));
    }
  }

  Future<void> _onSendText(SendTextEvent e, Emitter<ChatState> emit) async {
    if (e.text.trim().isEmpty) return;
    emit(state.copyWith(sending: true));
    try {
      final msg = await _api.sendText(e.conversationId, e.text.trim());
      emit(state.copyWith(
        messages: [...state.messages, msg],
        sending:  false,
      ));
      _updateConvLastMessage(msg, emit);
    } catch (_) {
      emit(state.copyWith(sending: false));
    }
  }

  Future<void> _onSendImage(SendImageEvent e, Emitter<ChatState> emit) async {
    emit(state.copyWith(sending: true));
    try {
      final file = await _api.uploadImage(await _resolveFile(e.filePath));
      final msg  = await _api.sendImage(e.conversationId, file);
      emit(state.copyWith(
        messages: [...state.messages, msg],
        sending:  false,
      ));
      _updateConvLastMessage(msg, emit);
    } catch (_) {
      emit(state.copyWith(sending: false));
    }
  }

  Future<void> _onSendGift(SendGiftEvent e, Emitter<ChatState> emit) async {
    emit(state.copyWith(sending: true));
    try {
      final res = await _api.sendGift(
          e.conversationId, e.giftId, e.quantity);
      final msg = DmMessage.fromJson(
          res['message'] as Map<String, dynamic>);
      emit(state.copyWith(
        messages: [...state.messages, msg],
        sending:  false,
      ));
      _updateConvLastMessage(msg, emit);
    } catch (_) {
      emit(state.copyWith(sending: false));
    }
  }

  void _onMessageReceived(MessageReceivedEvent e, Emitter<ChatState> emit) {
    if (e.message.conversationId == state.activeConvId) {
      emit(state.copyWith(
          messages: [...state.messages, e.message]));
    }
  }

  void _updateConvLastMessage(DmMessage msg, Emitter<ChatState> emit) {
    final convs = state.conversations.map((c) {
      if (c.id != msg.conversationId) return c;
      return DmConversation(
        id:          c.id,
        otherUser:   c.otherUser,
        lastMessage: DmLastMessage(
          type:      msg.type,
          body:      msg.isText
              ? (msg.body ?? '')
              : msg.isImage ? '📷 Image' : '🎁 Gift',
          senderId:  msg.senderId,
          createdAt: msg.createdAt,
        ),
        unreadCount: 0,
        updatedAt:   msg.createdAt,
      );
    }).toList();
    convs.sort((a, b) =>
        (b.updatedAt ?? DateTime(0)).compareTo(a.updatedAt ?? DateTime(0)));
    emit(state.copyWith(conversations: convs));
  }

  Future<File> _resolveFile(String path) async => File(path);
}