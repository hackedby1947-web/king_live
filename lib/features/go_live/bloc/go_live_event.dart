part of 'go_live_bloc.dart';

abstract class GoLiveEvent {}

class GoLiveTypeSelected extends GoLiveEvent {
  final String type; // 'video' | 'audio' | 'audio_board'
  GoLiveTypeSelected(this.type);
}

class GoLiveTitleChanged extends GoLiveEvent {
  final String title;
  GoLiveTitleChanged(this.title);
}

class GoLiveCategorySelected extends GoLiveEvent {
  final String category;
  GoLiveCategorySelected(this.category);
}

class GoLiveThumbnailPicked extends GoLiveEvent {
  final File file;
  GoLiveThumbnailPicked(this.file);
}

class GoLiveSeatCountChanged extends GoLiveEvent {
  final int count;
  GoLiveSeatCountChanged(this.count);
}

class GoLiveStartEvent extends GoLiveEvent {}