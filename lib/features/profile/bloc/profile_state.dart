part of 'profile_bloc.dart';

enum ProfileStatus { initial, loading, loaded, uploading, error }

class ProfileState {
  final AppUser?      user;
  final bool          isMe;
  final bool          isFollowing;
  final ProfileStatus status;
  final String?       error;
  final String?       uploadingField; // 'avatar' | 'cover'

  const ProfileState({
    this.user,
    this.isMe        = false,
    this.isFollowing = false,
    this.status      = ProfileStatus.initial,
    this.error,
    this.uploadingField,
  });

  ProfileState copyWith({
    AppUser?      user,
    bool?         isMe,
    bool?         isFollowing,
    ProfileStatus? status,
    String?       error,
    String?       uploadingField,
    bool          clearUpload = false,
  }) =>
      ProfileState(
        user:           user           ?? this.user,
        isMe:           isMe           ?? this.isMe,
        isFollowing:    isFollowing    ?? this.isFollowing,
        status:         status         ?? this.status,
        error:          error          ?? this.error,
        uploadingField: clearUpload
            ? null
            : (uploadingField ?? this.uploadingField),
      );
}
