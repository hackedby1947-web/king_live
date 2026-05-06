import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/api/media_api.dart';
import '../../../core/api/room_api.dart';

part 'go_live_event.dart';
part 'go_live_state.dart';

class GoLiveBloc extends Bloc<GoLiveEvent, GoLiveState> {
  final RoomApi  _roomApi;
  final MediaApi _mediaApi;

  GoLiveBloc({required RoomApi roomApi, required MediaApi mediaApi})
      : _roomApi  = roomApi,
        _mediaApi = mediaApi,
        super(const GoLiveState()) {
    on<GoLiveTypeSelected>(_onType);
    on<GoLiveTitleChanged>(_onTitle);
    on<GoLiveCategorySelected>(_onCategory);
    on<GoLiveThumbnailPicked>(_onThumbnail);
    on<GoLiveSeatCountChanged>((e, emit) => emit(state.copyWith(seatCount: e.count)));
    on<GoLiveStartEvent>(_onStart);
  }

  void _onType(GoLiveTypeSelected e, Emitter<GoLiveState> emit) {
    emit(state.copyWith(type: e.type));
  }

  void _onTitle(GoLiveTitleChanged e, Emitter<GoLiveState> emit) {
    emit(state.copyWith(title: e.title));
  }

  void _onCategory(GoLiveCategorySelected e, Emitter<GoLiveState> emit) {
    emit(state.copyWith(category: e.category));
  }

  Future<void> _onThumbnail(
      GoLiveThumbnailPicked e, Emitter<GoLiveState> emit) async {
    emit(state.copyWith(thumbnailFile: e.file, status: GoLiveStatus.uploading));
    try {
      final url = await _mediaApi.uploadRoomThumbnail(e.file);
      emit(state.copyWith(thumbnailUrl: url, status: GoLiveStatus.idle));
    } catch (_) {
      // Non-fatal: stream can start without thumbnail
      emit(state.copyWith(
          thumbnailFile: e.file, status: GoLiveStatus.idle));
    }
  }

  Future<void> _onStart(GoLiveStartEvent e, Emitter<GoLiveState> emit) async {
    if (!state.canStart) return;
    emit(state.copyWith(status: GoLiveStatus.creating));
    try {
      final result = await _roomApi.createRoom(
        title:        state.title.trim(),
        type:         state.type,
        category:     state.category,
        thumbnailUrl: state.thumbnailUrl,
        seatCount:    state.seatCount,
      );
      final room       = result['room']        as Map<String, dynamic>;
      final agoraToken = result['agora_token'] as String?;
      final channelId  = result['channel_id']  as String?;
      emit(state.copyWith(
        status:        GoLiveStatus.success,
        createdRoomId: room['id'] as String?,
        agoraToken:    agoraToken,
        channelId:     channelId,
      ));
    } catch (ex) {
      String msg;
      if (ex is DioException) {
        final data = ex.response?.data;
        if (data is Map) {
          msg = data['message'] as String? ?? 'Failed to start';
          final code = data['code'] as String?;
          if (code != null) msg = '$msg|code:$code';
        } else {
          msg = ex.message ?? 'Failed to start';
        }
      } else {
        msg = ex.toString().replaceAll('Exception: ', '');
      }
      emit(state.copyWith(
        status:       GoLiveStatus.error,
        errorMessage: msg,
      ));
    }
  }
}