import 'dart:io';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:uuid/uuid.dart';

import '../api/reel_api.dart';
import '../models/reel_models.dart';

// ── Events ────────────────────────────────────────────────────────────────────

abstract class ReelEvent {}
class LoadReelFeedEvent   extends ReelEvent {}
class LoadMoreReelsEvent  extends ReelEvent {}
class RecordViewEvent     extends ReelEvent { final int reelId; RecordViewEvent(this.reelId); }
class ToggleLikeEvent     extends ReelEvent { final int reelId; ToggleLikeEvent(this.reelId); }
class LoadCommentsEvent   extends ReelEvent { final int reelId; LoadCommentsEvent(this.reelId); }
class AddCommentEvent     extends ReelEvent { final int reelId; final String body; AddCommentEvent(this.reelId, this.body); }
class DeleteReelEvent     extends ReelEvent { final int reelId; DeleteReelEvent(this.reelId); }
class LoadMyReelsEvent    extends ReelEvent {}
class LoadUserReelsEvent  extends ReelEvent { final int userId; LoadUserReelsEvent(this.userId); }

class UploadReelEvent extends ReelEvent {
  final File   videoFile;
  final File?  thumbnailFile;
  final String? title;
  final String? description;
  final String? musicTitle;
  UploadReelEvent({
    required this.videoFile,
    this.thumbnailFile,
    this.title,
    this.description,
    this.musicTitle,
  });
}

// ── State ─────────────────────────────────────────────────────────────────────

class ReelState {
  final List<Reel>        feed;
  final bool              feedLoading;
  final bool              feedHasMore;
  final int               feedPage;
  final String?           sessionToken; // UUID for no-repeat session
  final String?           feedError;

  final List<ReelComment> comments;
  final bool              commentsLoading;
  final int?              commentsReelId;

  final List<Reel>        myReels;
  final bool              myReelsLoading;

  final bool              uploading;
  final double            uploadProgress;
  final String?           uploadError;
  final bool              uploadSuccess;

  const ReelState({
    this.feed             = const [],
    this.feedLoading      = false,
    this.feedHasMore      = true,
    this.feedPage         = 1,
    this.sessionToken     = null,
    this.feedError,
    this.comments         = const [],
    this.commentsLoading  = false,
    this.commentsReelId,
    this.myReels          = const [],
    this.myReelsLoading   = false,
    this.uploading        = false,
    this.uploadProgress   = 0,
    this.uploadError,
    this.uploadSuccess    = false,
  });

  ReelState copyWith({
    List<Reel>?        feed,
    bool?              feedLoading,
    bool?              feedHasMore,
    int?               feedPage,
    String?            sessionToken,
    bool               clearSession = false,
    String?            feedError,
    List<ReelComment>? comments,
    bool?              commentsLoading,
    int?               commentsReelId,
    List<Reel>?        myReels,
    bool?              myReelsLoading,
    bool?              uploading,
    double?            uploadProgress,
    String?            uploadError,
    bool?              uploadSuccess,
  }) => ReelState(
    feed:            feed            ?? this.feed,
    feedLoading:     feedLoading     ?? this.feedLoading,
    feedHasMore:     feedHasMore     ?? this.feedHasMore,
    feedPage:        feedPage        ?? this.feedPage,
    sessionToken:    clearSession ? null : (sessionToken ?? this.sessionToken),
    feedError:       feedError,
    comments:        comments        ?? this.comments,
    commentsLoading: commentsLoading ?? this.commentsLoading,
    commentsReelId:  commentsReelId  ?? this.commentsReelId,
    myReels:         myReels         ?? this.myReels,
    myReelsLoading:  myReelsLoading  ?? this.myReelsLoading,
    uploading:       uploading       ?? this.uploading,
    uploadProgress:  uploadProgress  ?? this.uploadProgress,
    uploadError:     uploadError,
    uploadSuccess:   uploadSuccess   ?? this.uploadSuccess,
  );
}

// ── BLoC ──────────────────────────────────────────────────────────────────────

class ReelBloc extends Bloc<ReelEvent, ReelState> {
  final ReelApi _api;

  ReelBloc({required ReelApi api})
      : _api = api,
        super(const ReelState()) {
    on<LoadReelFeedEvent>(_onLoad);
    on<LoadMoreReelsEvent>(_onLoadMore);
    on<RecordViewEvent>(_onRecordView);
    on<ToggleLikeEvent>(_onToggleLike);
    on<LoadCommentsEvent>(_onLoadComments);
    on<AddCommentEvent>(_onAddComment);
    on<DeleteReelEvent>(_onDelete);
    on<LoadMyReelsEvent>(_onLoadMyReels);
    on<UploadReelEvent>(_onUpload);
  }

  Future<void> _onLoad(LoadReelFeedEvent e, Emitter<ReelState> emit) async {
    // New session token each time user opens reels — ensures no repeats
    final token = DateTime.now().millisecondsSinceEpoch.toString() +
        '-' + (e.hashCode.abs().toString());
    emit(state.copyWith(feedLoading: true, feed: [], feedPage: 1,
        sessionToken: token));
    try {
      final res   = await _api.getFeed(sessionToken: token);
      final reels = res['reels'] as List<Reel>;
      emit(state.copyWith(
        feed:        reels,
        feedLoading: false,
        feedHasMore: res['has_more'] as bool? ?? reels.length >= 10,
        feedPage:    2,
      ));
    } catch (e) {
      emit(state.copyWith(feedLoading: false, feedError: e.toString()));
    }
  }

  Future<void> _onLoadMore(LoadMoreReelsEvent e, Emitter<ReelState> emit) async {
    if (!state.feedHasMore || state.feedLoading) return;
    emit(state.copyWith(feedLoading: true));
    try {
      final res   = await _api.getFeed(sessionToken: state.sessionToken);
      final reels = res['reels'] as List<Reel>;
      emit(state.copyWith(
        feed:        [...state.feed, ...reels],
        feedLoading: false,
        feedHasMore: res['has_more'] as bool? ?? reels.length >= 10,
        feedPage:    state.feedPage + 1,
      ));
    } catch (_) {
      emit(state.copyWith(feedLoading: false));
    }
  }

  Future<void> _onRecordView(RecordViewEvent e, Emitter<ReelState> emit) async {
    try {
      final res = await _api.recordView(e.reelId);
      final newCount = res['view_count'] as int? ?? 0;
      final updated = state.feed.map((r) =>
        r.id == e.reelId ? r.copyWith(viewCount: newCount) : r).toList();
      emit(state.copyWith(feed: updated));
    } catch (_) {}
  }

  Future<void> _onToggleLike(ToggleLikeEvent e, Emitter<ReelState> emit) async {
    // Optimistic update
    final updated = state.feed.map((r) {
      if (r.id != e.reelId) return r;
      final liked    = !r.isLiked;
      final newCount = liked ? r.likeCount + 1 : r.likeCount - 1;
      return r.copyWith(isLiked: liked, likeCount: newCount.clamp(0, 999999));
    }).toList();
    emit(state.copyWith(feed: updated));

    try {
      final res      = await _api.toggleLike(e.reelId);
      final liked    = res['liked']      as bool? ?? false;
      final count    = res['like_count'] as int?  ?? 0;
      final synced = state.feed.map((r) =>
        r.id == e.reelId ? r.copyWith(isLiked: liked, likeCount: count) : r).toList();
      emit(state.copyWith(feed: synced));
    } catch (_) {}
  }

  Future<void> _onLoadComments(LoadCommentsEvent e, Emitter<ReelState> emit) async {
    emit(state.copyWith(commentsLoading: true, comments: [], commentsReelId: e.reelId));
    try {
      final comments = await _api.getComments(e.reelId);
      emit(state.copyWith(comments: comments, commentsLoading: false));
    } catch (_) {
      emit(state.copyWith(commentsLoading: false));
    }
  }

  Future<void> _onAddComment(AddCommentEvent e, Emitter<ReelState> emit) async {
    try {
      final comment = await _api.addComment(e.reelId, e.body);
      emit(state.copyWith(comments: [comment, ...state.comments]));
      // Update comment count in feed
      final updated = state.feed.map((r) =>
        r.id == e.reelId ? r.copyWith(commentCount: r.commentCount + 1) : r).toList();
      emit(state.copyWith(feed: updated));
    } catch (_) {}
  }

  Future<void> _onDelete(DeleteReelEvent e, Emitter<ReelState> emit) async {
    try {
      await _api.deleteReel(e.reelId);
      emit(state.copyWith(
        myReels: state.myReels.where((r) => r.id != e.reelId).toList(),
        feed:    state.feed.where((r) => r.id != e.reelId).toList(),
      ));
    } catch (_) {}
  }

  Future<void> _onLoadMyReels(LoadMyReelsEvent e, Emitter<ReelState> emit) async {
    emit(state.copyWith(myReelsLoading: true));
    try {
      final reels = await _api.getMyReels();
      emit(state.copyWith(myReels: reels, myReelsLoading: false));
    } catch (_) {
      emit(state.copyWith(myReelsLoading: false));
    }
  }

  Future<void> _onUpload(UploadReelEvent e, Emitter<ReelState> emit) async {
    emit(state.copyWith(uploading: true, uploadProgress: 0, uploadSuccess: false));
    try {
      // 1. Get video upload URL
      emit(state.copyWith(uploadProgress: 0.1));
      final ext       = e.videoFile.path.split('.').last.toLowerCase();
      final videoUrls = await _api.getVideoUploadUrl(ext);

      // 2. Upload video
      emit(state.copyWith(uploadProgress: 0.2));
      await _api.uploadFileToS3(
          videoUrls['upload_url']!, e.videoFile, 'video/$ext');
      emit(state.copyWith(uploadProgress: 0.7));

      // 3. Upload thumbnail if provided
      String? thumbnailUrl;
      if (e.thumbnailFile != null) {
        final thumbUrls = await _api.getThumbnailUploadUrl();
        await _api.uploadFileToS3(
            thumbUrls['upload_url']!, e.thumbnailFile!, 'image/jpeg');
        thumbnailUrl = thumbUrls['thumbnail_url'];
        emit(state.copyWith(uploadProgress: 0.85));
      }

      // 4. Create reel record
      final reel = await _api.createReel(
        videoUrl:     videoUrls['video_url']!,
        thumbnailUrl: thumbnailUrl,
        title:        e.title,
        description:  e.description,
        musicTitle:   e.musicTitle,
      );
      emit(state.copyWith(uploadProgress: 1.0));
      emit(state.copyWith(
        uploading:     false,
        uploadSuccess: true,
        myReels:       [reel, ...state.myReels],
      ));
    } catch (err) {
      emit(state.copyWith(uploading: false, uploadError: err.toString()));
    }
  }
}