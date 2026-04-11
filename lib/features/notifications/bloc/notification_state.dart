part of 'notification_bloc.dart';

class NotificationState {
  final List<NotificationItem> items;
  final int                    unreadCount;
  final bool                   isLoading;

  const NotificationState({
    this.items       = const [],
    this.unreadCount = 0,
    this.isLoading   = false,
  });

  NotificationState copyWith({
    List<NotificationItem>? items,
    int?                    unreadCount,
    bool?                   isLoading,
  }) =>
      NotificationState(
        items:       items       ?? this.items,
        unreadCount: unreadCount ?? this.unreadCount,
        isLoading:   isLoading   ?? this.isLoading,
      );
}
