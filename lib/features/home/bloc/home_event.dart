part of 'home_bloc.dart';

abstract class HomeEvent {}

class LoadHomeEvent    extends HomeEvent {}
class LoadMoreRoomsEvent extends HomeEvent {}
class RefreshHomeEvent extends HomeEvent {}

class FilterRoomsEvent extends HomeEvent {
  final String? type;
  FilterRoomsEvent({this.type});
}

/// Fired when WS reports a room ended — removes it from the grid instantly
class RoomEndedEvent extends HomeEvent {
  final String roomId;
  RoomEndedEvent(this.roomId);
}

class SearchRoomsEvent extends HomeEvent {
  final String query;
  SearchRoomsEvent(this.query);
}

class ClearSearchEvent extends HomeEvent {}
