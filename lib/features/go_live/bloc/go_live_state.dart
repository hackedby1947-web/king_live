part of 'go_live_bloc.dart';

enum GoLiveStatus { idle, uploading, creating, success, error }

class GoLiveState {
  final String       title;
  final String       type;
  final String       category;
  final File?        thumbnailFile;
  final String?      thumbnailUrl;
  final GoLiveStatus status;
  final String?      errorMessage;
  final String?      createdRoomId;
  final String?      agoraToken;
  final String?      channelId;
  final int          seatCount;

  const GoLiveState({
    this.title        = '',
    this.type         = 'video',
    this.category     = 'entertainment',
    this.thumbnailFile,
    this.thumbnailUrl,
    this.status       = GoLiveStatus.idle,
    this.errorMessage,
    this.createdRoomId,
    this.agoraToken,
    this.channelId,
    this.seatCount    = 8,
  });

  bool get canStart => title.trim().isNotEmpty && status == GoLiveStatus.idle;

  GoLiveState copyWith({
    String?       title,
    String?       type,
    String?       category,
    File?         thumbnailFile,
    String?       thumbnailUrl,
    GoLiveStatus? status,
    String?       errorMessage,
    String?       createdRoomId,
    String?       agoraToken,
    String?       channelId,
    int?          seatCount,
  }) =>
      GoLiveState(
        title:         title         ?? this.title,
        type:          type          ?? this.type,
        category:      category      ?? this.category,
        thumbnailFile: thumbnailFile ?? this.thumbnailFile,
        thumbnailUrl:  thumbnailUrl  ?? this.thumbnailUrl,
        status:        status        ?? this.status,
        errorMessage:  errorMessage  ?? this.errorMessage,
        createdRoomId: createdRoomId ?? this.createdRoomId,
        agoraToken:    agoraToken    ?? this.agoraToken,
        channelId:     channelId     ?? this.channelId,
        seatCount:     seatCount     ?? this.seatCount,
      );
}