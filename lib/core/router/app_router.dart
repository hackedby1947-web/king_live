import 'package:dexo_live/core/models/live_room.dart';
import 'package:flutter/material.dart';
import '../../features/shop/screens/shop_screen.dart';
import '../../features/level/screens/level_screen.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
//import 'package:king_live/core/models/live_room.dart';

import '../di/injection.dart';
import '../../features/reels/api/reel_api.dart';
import '../../features/reels/bloc/reel_bloc.dart';
import '../../features/reels/screens/discover_screen.dart';
import '../../features/reels/screens/profile_reels_screen.dart';
import '../../features/auth/bloc/auth_bloc.dart';
import '../../features/auth/screens/login_screen.dart';
import '../../features/leaderboard/leaderboard_screen.dart';
import '../../features/newsfeed/newsfeed_screen.dart';
import '../../features/newsfeed/create_post_screen.dart';
import '../../features/notifications/screens/notifications_screen.dart';
import '../../features/auth/screens/register_screen.dart';
import '../../features/game/game_screen.dart';
import '../../features/go_live/bloc/go_live_bloc.dart';
import '../../features/go_live/screens/go_live_setup_screen.dart';
import '../../features/home/bloc/home_bloc.dart';
import '../../features/home/screens/home_screen.dart';
import '../../features/live_room/bloc/live_room_bloc.dart';
import '../../features/live_room/screens/live_room_screen.dart';
import '../../features/live_room/screens/live_room_feed_screen.dart';
import '../../features/profile/bloc/profile_bloc.dart';
import '../../features/profile/screens/profile_screen.dart';
import '../../features/splash/splash_screen.dart';
import '../../features/daily_reward/daily_reward_screen.dart';
import '../../features/transactions/transactions_screen.dart';
import '../../features/my_lives/my_lives_screen.dart';
import '../../features/wallet/wallet_screen.dart';
import '../../features/chat/bloc/chat_bloc.dart';
import '../../features/chat/screens/conversations_screen.dart';
import '../../features/chat/screens/chat_screen.dart';
import '../../features/chat/models/dm_models.dart';

class AppRouter {
  AppRouter._();

  static final navigatorKey = GlobalKey<NavigatorState>();

  /// Call this after logout to force navigate to /auth
  static void goToLogin() {
    navigatorKey.currentContext?.go('/auth');
  }

  static final router = GoRouter(
    navigatorKey:    navigatorKey,
    initialLocation: '/',
    redirect: (context, state) {
      if (state.matchedLocation == '/') return null;

      // Deep link handling
      final uri = state.uri;
      if (uri.scheme == 'kinglive' && uri.host == 'live') {
        final roomId = uri.pathSegments.isNotEmpty ? uri.pathSegments.first : '';
        if (roomId.isNotEmpty) return '/live/$roomId';
      }

      try {
        final authBloc  = context.read<AuthBloc>();
        final authState = authBloc.state;
        final loc       = state.matchedLocation;
        final isAuthPage = loc == '/auth' || loc == '/register';

        // If logged out — redirect everything to /auth except auth pages
        if (authState is AuthUnauthenticated) {
          return isAuthPage ? null : '/auth';
        }

        // If logged in — redirect away from auth pages to home
        if (authState is AuthAuthenticated && isAuthPage) {
          return '/home';
        }
      } catch (_) {}

      return null;
    },
    routes: [
      GoRoute(path: '/', builder: (_, __) => const SplashScreen()),

      GoRoute(
        path:    '/auth',
        builder: (_, __) => const LoginScreen(),
      ),

      GoRoute(
        path:    '/register',
        builder: (_, __) => const RegisterScreen(),
      ),

      GoRoute(
        path:    '/newsfeed',
        builder: (_, __) => const NewsfeedScreen(),
        routes: [
          GoRoute(path: 'create', builder: (_, __) => const CreatePostScreen()),
        ],
      ),

      GoRoute(path: '/leaderboard',  builder: (_, __) => const LeaderboardScreen()),
      GoRoute(path: '/notifications', builder: (_, __) => const NotificationsScreen()),

      GoRoute(
        path:    '/home',
        builder: (_, __) => BlocProvider(
          create: (_) => getIt<HomeBloc>()..add(LoadHomeEvent()),
          child:  const HomeScreen(),
        ),
      ),

      GoRoute(
        path:    '/go-live',
        builder: (_, __) => BlocProvider(
          create: (_) => getIt<GoLiveBloc>(),
          child:  const GoLiveSetupScreen(),
        ),
      ),

      GoRoute(
        path: '/feed/:roomId',
        builder: (_, state) {
          final roomId = state.pathParameters['roomId']!;
          final extra  = state.extra as Map<String, dynamic>?;
          final rooms  = (extra?['rooms'] as List<LiveRoom>?) ?? [];
          return LiveRoomFeedScreen(
            initialRoomId:  roomId,
            preloadedRooms: rooms,
          );
        },
      ),

      GoRoute(
        path: '/live/:roomId',
        builder: (_, state) {
          final roomId      = state.pathParameters['roomId']!;
          final isHost      = state.uri.queryParameters['host']    == 'true';
          final token       = state.uri.queryParameters['token'];
          final channel     = state.uri.queryParameters['channel'];
          final extra       = state.extra as Map<String, dynamic>?;
          final thumbUrl    = extra?['thumbnailUrl'] as String?;
          return BlocProvider(
            create: (_) => getIt<LiveRoomBloc>(),
            child: LiveRoomScreen(
              roomId:           roomId,
              isHost:           isHost,
              preloadToken:     token,
              preloadChannelId: channel,
              hostThumbnailUrl: thumbUrl,
            ),
          );
        },
      ),

      GoRoute(
        path: '/game',
        builder: (_, state) => GameScreen(
          gameId:  state.uri.queryParameters['gameId']  ?? '',
          roomId:  state.uri.queryParameters['roomId']  ?? '',
          gameUrl: state.uri.queryParameters['url']     ?? '',
        ),
      ),

      GoRoute(
        path: '/profile/:userId',
        builder: (_, state) {
          final userId = state.pathParameters['userId']!;
          return BlocProvider(
            create: (_) => getIt.get<ProfileBloc>(param1: userId)
              ..add(LoadProfileEvent(userId)),
            child: ProfileScreen(userId: userId),
          );
        },
      ),

      GoRoute(path: '/daily-reward',   builder: (_, __) => const DailyRewardScreen()),
      GoRoute(path: '/transactions',   builder: (_, __) => const TransactionsScreen()),
      GoRoute(path: '/my-lives',       builder: (_, __) => const MyLivesScreen()),
      GoRoute(path: '/wallet', builder: (_, __) => const WalletScreen()),

      GoRoute(path: '/discover', builder: (_, __) => const DiscoverScreen()),

      GoRoute(
        path: '/my-reels',
        builder: (_, __) => BlocProvider(
          create: (_) => ReelBloc(api: ReelApi(client: getIt())),
          child: const ProfileReelsScreen(isMyProfile: true),
        ),
      ),

      GoRoute(
        path: '/messages',
        builder: (_, __) => BlocProvider(
          create: (_) => getIt<ChatBloc>()..add(LoadConversationsEvent()),
          child: const ConversationsScreen(),
        ),
      ),

      GoRoute(
        path: '/messages/:userId',
        builder: (_, state) {
          final userId = int.parse(state.pathParameters['userId']!);
          final extra  = state.extra as Map<String, dynamic>?;
          final user   = extra?['user'] as DmUser?;
          return BlocProvider(
            create: (_) => getIt<ChatBloc>()
                ..add(OpenConversationEvent(userId)),
            child: ChatScreen(
              otherUser: user ?? DmUser(id: userId, username: ''),
            ),
          );
        },
      ),
      GoRoute(path: '/shop',  builder: (_, __) => const ShopScreen()),
      GoRoute(path: '/level', builder: (_, __) => const LevelScreen()),
    ],
  );
}