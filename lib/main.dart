import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:app_links/app_links.dart';
import 'package:go_router/go_router.dart';

import 'core/di/injection.dart';
import 'core/services/app_config_service.dart';
import 'core/services/realtime_service.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'core/services/push_notification_service.dart';
import 'features/auth/bloc/auth_bloc.dart';
import 'features/notifications/bloc/notification_bloc.dart';
import 'features/chat/bloc/chat_bloc.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor:            Colors.transparent,
    statusBarIconBrightness:   Brightness.light,
    systemNavigationBarColor:  Color(0xFF0F0A1A),
  ));

  await configureDependencies();
  // Fetch live config (Agora App ID etc.) from server — non-blocking fallback on failure
  await AppConfigService.init(getIt());

  runApp(const KingLiveApp());

  Future.delayed(const Duration(seconds: 2), () async {
    try {
      await PushNotificationService.initialize();
    } catch (e) {
      debugPrint('Push notification init failed: \$e');
    }
  });
}

class KingLiveApp extends StatefulWidget {
  const KingLiveApp({super.key});

  @override
  State<KingLiveApp> createState() => _KingLiveAppState();
}

class _KingLiveAppState extends State<KingLiveApp> with WidgetsBindingObserver {
  final _appLinks = AppLinks();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _initDeepLinks();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      try {
        getIt<RealtimeService>().forceReconnect();
      } catch (_) {}
      // Fetch unread count from API to catch messages missed while offline
      try {
        AppRouter.navigatorKey.currentContext
            ?.read<ChatBloc>()
            .add(FetchUnreadCountEvent());
      } catch (_) {}
    }
  }

  void _initDeepLinks() {
    try {
      _appLinks.uriLinkStream.listen((uri) {
        _handleDeepLink(uri);
      });
      _appLinks.getInitialLink().then((uri) {
        if (uri != null) _handleDeepLink(uri);
      }).catchError((_) {});
    } catch (e) {
      debugPrint('Deep link init failed: \$e');
    }
  }

  void _handleDeepLink(Uri uri) {
    final segments = uri.pathSegments;
    if (segments.isNotEmpty && segments[0] == 'live' && segments.length > 1) {
      final roomId = segments[1];
      WidgetsBinding.instance.addPostFrameCallback((_) {
        AppRouter.navigatorKey.currentContext?.go('/live/\$roomId');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider<AuthBloc>(
          create: (_) => getIt<AuthBloc>()..add(AuthCheckEvent()),
        ),
        BlocProvider<NotificationBloc>(
          create: (_) => getIt<NotificationBloc>()
              ..add(RefreshUnreadCountEvent()),
        ),
        BlocProvider<ChatBloc>(
          create: (_) => getIt<ChatBloc>(),
        ),
      ],
      child: MaterialApp.router(
        title:                      'King Live Pro',
        debugShowCheckedModeBanner: false,
        theme:                      AppTheme.dark,
        routerConfig:               AppRouter.router,
      ),
    );
  }
}