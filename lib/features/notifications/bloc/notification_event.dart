part of 'notification_bloc.dart';

abstract class NotificationEvent {}

class LoadNotificationsEvent    extends NotificationEvent {}
class MarkAllReadEvent          extends NotificationEvent {}
class RefreshUnreadCountEvent   extends NotificationEvent {}

class MarkReadEvent extends NotificationEvent {
  final String id;
  MarkReadEvent(this.id);
}

class DeleteNotificationEvent extends NotificationEvent {
  final String id;
  DeleteNotificationEvent(this.id);
}

class NewRealtimeNotificationEvent extends NotificationEvent {
  final NotificationItem item;
  NewRealtimeNotificationEvent(this.item);
}
