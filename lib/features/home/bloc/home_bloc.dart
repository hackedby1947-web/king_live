import 'package:flutter_bloc/flutter_bloc.dart';

import 'dart:async';

import '../../../core/api/room_api.dart';
import '../../../core/models/realtime_event.dart';
import '../../../core/services/realtime_service.dart';
import '../../../core/models/live_room.dart';

part 'home_event.dart';
part 'home_state.dart';

class HomeBloc extends Bloc<HomeEvent, HomeState> {
  final RoomApi         _roomApi;
  final RealtimeService _realtime;
  StreamSubscription<RealtimeEvent>? _sub;

  HomeBloc({required RoomApi roomApi, required RealtimeService realtime})
      : _roomApi  = roomApi,
        _realtime = realtime,
        super(const HomeState()) {
    on<LoadHomeEvent>(_onLoad);
    on<LoadMoreRoomsEvent>(_onLoadMore);
    on<FilterRoomsEvent>(_onFilter);
    on<RefreshHomeEvent>(_onRefresh);
    on<RoomEndedEvent>(_onRoomEnded);
    on<SearchRoomsEvent>(_onSearch);
    on<ClearSearchEvent>(_onClearSearch);

    // Listen for room.ended events so ended rooms disappear instantly
    _sub = _realtime.events.listen((ev) {
      if (ev.type == 'room.ended') {
        final roomId = ev.data['room_id'] as String?;
        if (roomId != null) add(RoomEndedEvent(roomId));
      }
    });
  }

  Future<void> _onLoad(LoadHomeEvent e, Emitter<HomeState> emit) async {
    emit(state.copyWith(isLoading: true, rooms: [], page: 1, error: null));
    try {
      final result = await _roomApi.getRooms(
        page: 1,
        type: state.filterType,
      );
      emit(state.copyWith(
        rooms:     result.data,
        isLoading: false,
        hasMore:   result.hasMore,
        page:      2,
      ));
    } catch (e) {
      emit(state.copyWith(isLoading: false, error: e.toString()));
    }
  }

  Future<void> _onLoadMore(LoadMoreRoomsEvent e, Emitter<HomeState> emit) async {
    if (state.isLoading || !state.hasMore) return;
    emit(state.copyWith(isLoading: true));
    try {
      final result = await _roomApi.getRooms(
        page: state.page,
        type: state.filterType,
      );
      emit(state.copyWith(
        rooms:     [...state.rooms, ...result.data],
        isLoading: false,
        hasMore:   result.hasMore,
        page:      state.page + 1,
      ));
    } catch (_) {
      emit(state.copyWith(isLoading: false));
    }
  }

  Future<void> _onFilter(FilterRoomsEvent e, Emitter<HomeState> emit) async {
    emit(state.copyWith(filterType: e.type));
    add(LoadHomeEvent());
  }

  Future<void> _onRefresh(RefreshHomeEvent e, Emitter<HomeState> emit) async {
    add(LoadHomeEvent());
  }

  void _onRoomEnded(RoomEndedEvent e, Emitter<HomeState> emit) {
    final updated = state.rooms.where((r) => r.id != e.roomId).toList();
    emit(state.copyWith(rooms: updated));
  }

  Future<void> _onSearch(SearchRoomsEvent e, Emitter<HomeState> emit) async {
    if (e.query.trim().isEmpty) {
      add(ClearSearchEvent());
      return;
    }
    emit(state.copyWith(isLoading: true, searchQuery: e.query, isSearching: true));
    try {
      final result = await _roomApi.getRooms(query: e.query.trim());
      emit(state.copyWith(
        rooms:       result.data,
        isLoading:   false,
        hasMore:     result.hasMore,
        page:        2,
      ));
    } catch (_) {
      emit(state.copyWith(isLoading: false));
    }
  }

  void _onClearSearch(ClearSearchEvent e, Emitter<HomeState> emit) {
    emit(state.copyWith(
      searchQuery: '',
      isSearching: false,
    ));
    add(LoadHomeEvent());
  }

  @override
  Future<void> close() {
    _sub?.cancel();
    return super.close();
  }
}
