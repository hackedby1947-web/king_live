import 'dart:io';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/api/auth_api.dart';
import '../../../core/api/media_api.dart';
import '../../../core/models/app_user.dart';

part 'profile_event.dart';
part 'profile_state.dart';

class ProfileBloc extends Bloc<ProfileEvent, ProfileState> {
  final AuthApi  _authApi;
  final MediaApi _mediaApi;
  final String   _currentUserId;

  ProfileBloc({
    required AuthApi  authApi,
    required MediaApi mediaApi,
    required String   currentUserId,
  })  : _authApi       = authApi,
        _mediaApi      = mediaApi,
        _currentUserId = currentUserId,
        super(const ProfileState()) {
    on<LoadProfileEvent>(_onLoad);
    on<UploadAvatarEvent>(_onUploadAvatar);
    on<UploadCoverEvent>(_onUploadCover);
    on<UpdateBioEvent>(_onUpdateBio);
    on<UpdateDisplayNameEvent>(_onUpdateDisplayName);
    on<ToggleFollowEvent>(_onToggleFollow);
  }

  Future<void> _onLoad(LoadProfileEvent e, Emitter<ProfileState> emit) async {
    emit(state.copyWith(status: ProfileStatus.loading));
    try {
      final isMe = e.userId == 'me' || e.userId == _currentUserId;
      final user = isMe
          ? await _authApi.me()
          : await _authApi.getUser(e.userId);
      emit(state.copyWith(
        user:        user,
        isMe:        isMe,
        isFollowing: !isMe && (user as dynamic).isFollowing == true,
        status:      ProfileStatus.loaded,
      ));
    } catch (ex) {
      emit(state.copyWith(
        status: ProfileStatus.error,
        error:  ex.toString().replaceAll('Exception: ', ''),
      ));
    }
  }

  Future<void> _onUploadAvatar(
      UploadAvatarEvent e, Emitter<ProfileState> emit) async {
    emit(state.copyWith(
      status:         ProfileStatus.uploading,
      uploadingField: 'avatar',
    ));
    try {
      final url = await _mediaApi.uploadAvatar(e.file);
      await _authApi.updateProfile({'avatar_url': url});
      final updated = await _authApi.me();
      emit(state.copyWith(
        user:       updated,
        status:     ProfileStatus.loaded,
        clearUpload: true,
      ));
    } catch (ex) {
      emit(state.copyWith(
        status:      ProfileStatus.loaded,
        clearUpload: true,
        error:       ex.toString().replaceAll('Exception: ', ''),
      ));
    }
  }

  Future<void> _onUploadCover(
      UploadCoverEvent e, Emitter<ProfileState> emit) async {
    emit(state.copyWith(
      status:         ProfileStatus.uploading,
      uploadingField: 'cover',
    ));
    try {
      final url = await _mediaApi.uploadCover(e.file);
      await _authApi.updateProfile({'cover_url': url});
      final updated = await _authApi.me();
      emit(state.copyWith(
        user:       updated,
        status:     ProfileStatus.loaded,
        clearUpload: true,
      ));
    } catch (ex) {
      emit(state.copyWith(
        status:      ProfileStatus.loaded,
        clearUpload: true,
        error:       ex.toString().replaceAll('Exception: ', ''),
      ));
    }
  }

  Future<void> _onUpdateDisplayName(
      UpdateDisplayNameEvent e, Emitter<ProfileState> emit) async {
    try {
      await _authApi.updateProfile({'display_name': e.displayName});
      final updated = await _authApi.me();
      emit(state.copyWith(user: updated));
    } catch (_) {}
  }

  Future<void> _onUpdateBio(
      UpdateBioEvent e, Emitter<ProfileState> emit) async {
    try {
      await _authApi.updateProfile({'bio': e.bio});
      final updated = await _authApi.me();
      emit(state.copyWith(user: updated, status: ProfileStatus.loaded));
    } catch (_) {}
  }

  Future<void> _onToggleFollow(
      ToggleFollowEvent e, Emitter<ProfileState> emit) async {
    final wasFollowing = state.isFollowing;
    emit(state.copyWith(isFollowing: !wasFollowing));
    try {
      if (wasFollowing) {
        await _authApi.unfollowUser(e.targetUserId.toString());
      } else {
        await _authApi.followUser(e.targetUserId.toString());
      }
    } catch (_) {
      emit(state.copyWith(isFollowing: wasFollowing)); // rollback
    }
  }
}