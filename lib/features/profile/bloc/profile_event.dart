part of 'profile_bloc.dart';

abstract class ProfileEvent {}

class LoadProfileEvent extends ProfileEvent {
  final String userId;
  LoadProfileEvent(this.userId);
}

class UploadAvatarEvent extends ProfileEvent {
  final File file;
  UploadAvatarEvent(this.file);
}

class UploadCoverEvent extends ProfileEvent {
  final File file;
  UploadCoverEvent(this.file);
}

class UpdateBioEvent extends ProfileEvent {
  final String bio;
  UpdateBioEvent(this.bio);
}

class UpdateDisplayNameEvent extends ProfileEvent {
  final String displayName;
  UpdateDisplayNameEvent(this.displayName);
}

class ToggleFollowEvent extends ProfileEvent {
  final int targetUserId;
  final bool isFollowing;
  ToggleFollowEvent({required this.targetUserId, required this.isFollowing});
}