import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/api/notification_api.dart';
import '../../../core/models/notification_item.dart';
import '../../../core/models/realtime_event.dart';
import '../../../core/services/realtime_service.dart';

part 'notification_event.dart';
part 'notification_state.dart';

class NotificationBloc extends Bloc<NotificationEvent, NotificationState> {
  final NotificationApi   _api;
  final RealtimeService   _realtime;
  StreamSubscription<RealtimeEvent>? _sub;

  NotificationBloc({
    required NotificationApi  api,
    required RealtimeService  realtime,
  })  : _api      = api,
        _realtime = realtime,
        super(const NotificationState()) {
    on<LoadNotificationsEvent>(_onLoad);
    on<MarkReadEvent>(_onMarkRead);
    on<MarkAllReadEvent>(_onMarkAllRead);
    on<DeleteNotificationEvent>(_onDelete);
    on<NewRealtimeNotificationEvent>(_onNewRealtime);
    on<RefreshUnreadCountEvent>(_onRefreshCount);

    // Listen to WS for live pk.invite events
    _sub = _realtime.events.listen((ev) {
      if (ev.type == 'pk.invite') {
        add(NewRealtimeNotificationEvent(NotificationItem.fromRealtimeEvent(ev)));
      }
    });
  }

  Future<void> _onLoad(
      LoadNotificationsEvent e, Emitter<NotificationState> emit) async {
    emit(state.copyWith(isLoading: true));
    try {
      final items = await _api.getNotifications();
      final count = items.where((n) => !n.isRead).length;
      emit(state.copyWith(
        items:       items,
        unreadCount: count,
        isLoading:   false,
      ));
    } catch (_) {
      emit(state.copyWith(isLoading: false));
    }
  }

  Future<void> _onMarkRead(
      MarkReadEvent e, Emitter<NotificationState> emit) async {
    await _api.markRead(e.id);
    final updated = state.items
        .map((n) => n.id == e.id ? n.copyWith(isRead: true) : n)
        .toList();
    final count = updated.where((n) => !n.isRead).length;
    emit(state.copyWith(items: updated, unreadCount: count));
  }

  Future<void> _onMarkAllRead(
      MarkAllReadEvent e, Emitter<NotificationState> emit) async {
    await _api.markAllRead();
    final updated = state.items.map((n) => n.copyWith(isRead: true)).toList();
    emit(state.copyWith(items: updated, unreadCount: 0));
  }

  Future<void> _onDelete(
      DeleteNotificationEvent e, Emitter<NotificationState> emit) async {
    await _api.delete(e.id);
    final updated = state.items.where((n) => n.id != e.id).toList();
    final count   = updated.where((n) => !n.isRead).length;
    emit(state.copyWith(items: updated, unreadCount: count));
  }

  void _onNewRealtime(
      NewRealtimeNotificationEvent e, Emitter<NotificationState> emit) {
    final updated = [e.item, ...state.items];
    emit(state.copyWith(
      items:       updated,
      unreadCount: state.unreadCount + 1,
    ));
  }

  Future<void> _onRefreshCount(
      RefreshUnreadCountEvent e, Emitter<NotificationState> emit) async {
    final count = await _api.getUnreadCount();
    emit(state.copyWith(unreadCount: count));
  }

  @override
  Future<void> close() {
    _sub?.cancel();
    return super.close();
  }
}
