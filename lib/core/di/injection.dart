import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:get_it/get_it.dart';

import '../api/api_client.dart';
import '../api/auth_api.dart';
import '../../features/chat/api/chat_api.dart';
import '../api/gift_api.dart';
import '../api/media_api.dart';
import '../api/banner_api.dart';
import '../api/post_api.dart';
import '../api/leaderboard_api.dart';
import '../api/notification_api.dart';
import '../api/room_api.dart';
import '../api/wallet_api.dart';
import '../services/agora_service.dart';
import '../services/realtime_service.dart';
import '../../features/auth/bloc/auth_bloc.dart';
import '../../features/notifications/bloc/notification_bloc.dart';
import '../../features/go_live/bloc/go_live_bloc.dart';
import '../../features/home/bloc/home_bloc.dart';
import '../../features/live_room/bloc/live_room_bloc.dart';
import '../../features/profile/bloc/profile_bloc.dart';
import '../../features/chat/bloc/chat_bloc.dart';

final getIt = GetIt.instance;

Future<void> configureDependencies() async {
  // ── Storage ───────────────────────────────────────────────────────────────
  getIt.registerSingleton<FlutterSecureStorage>(
    const FlutterSecureStorage(
      aOptions: AndroidOptions(encryptedSharedPreferences: true),
    ),
  );

  // ── API ───────────────────────────────────────────────────────────────────
  getIt.registerSingleton<ApiClient>(
      ApiClient(storage: getIt<FlutterSecureStorage>()));
  getIt.registerSingleton<AuthApi>(
      AuthApi(client: getIt<ApiClient>()));
  getIt.registerSingleton<RoomApi>(
      RoomApi(client: getIt<ApiClient>()));
  getIt.registerSingleton<GiftApi>(
      GiftApi(client: getIt<ApiClient>()));
  getIt.registerSingleton<WalletApi>(
      WalletApi(client: getIt<ApiClient>()));
  getIt.registerSingleton<MediaApi>(
      MediaApi(storage: getIt<FlutterSecureStorage>()));
  getIt.registerSingleton<NotificationApi>(
      NotificationApi(client: getIt<ApiClient>()));
  getIt.registerSingleton<LeaderboardApi>(
      LeaderboardApi(client: getIt<ApiClient>()));
  getIt.registerSingleton<BannerApi>(
      BannerApi(client: getIt<ApiClient>()));
  getIt.registerSingleton<PostApi>(
      PostApi(client: getIt<ApiClient>()));
  getIt.registerSingleton<ChatApi>(
      ChatApi(client: getIt<ApiClient>()));

  // ── Services ──────────────────────────────────────────────────────────────
  // Use lazySingleton so RealtimeService is only created when first accessed
  // (after login) — not at app startup. Prevents WebSocket connection
  // attempts on slow devices before the user is even authenticated.
  getIt.registerLazySingleton<RealtimeService>(
    () => RealtimeService(storage: getIt<FlutterSecureStorage>()),
  );

  // ── BLoCs ─────────────────────────────────────────────────────────────────
  getIt.registerFactory<AuthBloc>(() => AuthBloc(
        authApi:  getIt<AuthApi>(),
        storage:  getIt<FlutterSecureStorage>(),
        realtime: getIt<RealtimeService>(),
      ));

  getIt.registerFactory<NotificationBloc>(
    () => NotificationBloc(
      api:      getIt<NotificationApi>(),
      realtime: getIt<RealtimeService>(),
    ),
  );

  getIt.registerFactory<HomeBloc>(
      () => HomeBloc(
            roomApi:  getIt<RoomApi>(),
            realtime: getIt<RealtimeService>(),
          ));

  getIt.registerFactory<GoLiveBloc>(() => GoLiveBloc(
        roomApi:  getIt<RoomApi>(),
        mediaApi: getIt<MediaApi>(),
      ));

  // LiveRoomBloc creates its OWN AgoraService instance internally
  // so each room gets a fresh Agora engine
  getIt.registerFactory<LiveRoomBloc>(() => LiveRoomBloc(
        realtime: getIt<RealtimeService>(),
        roomApi:  getIt<RoomApi>(),
        giftApi:  getIt<GiftApi>(),
        agora:    AgoraService(), // fresh instance per room
      ));

  getIt.registerFactoryParam<ProfileBloc, String, void>(
    (userId, _) => ProfileBloc(
      authApi:       getIt<AuthApi>(),
      mediaApi:      getIt<MediaApi>(),
      currentUserId: userId,
    ),
  );

  getIt.registerFactory<ChatBloc>(
    () => ChatBloc(
      api:      getIt<ChatApi>(),
      realtime: getIt<RealtimeService>(),
    ),
  );

  // Note: RealtimeService.connect() is called by AuthBloc after login,
  // not here — because there is no token yet at startup.
}