import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:app_links/app_links.dart';
import 'package:go_router/go_router.dart';

import 'core/di/injection.dart';
import 'core/services/realtime_service.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'core/services/push_notification_service.dart';
import 'features/auth/bloc/auth_bloc.dart';
import 'features/notifications/bloc/notification_bloc.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    await SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);

    SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: Color(0xFF0F0A1A),
    ));

    await configureDependencies();

    await PushNotificationService.initialize();

  } catch (e, stack) {
    print("🔥 STARTUP ERROR: $e");
    print(stack);
  }

  runApp(const KingLiveApp());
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
    _initDeepLinks();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      // Force WS reconnect whenever app comes to foreground
      try {
        getIt<RealtimeService>().forceReconnect();
      } catch (_) {}
    }
  }

  void _initDeepLinks() {
    // Handle deep links when app is already running
    _appLinks.uriLinkStream.listen((uri) {
      _handleDeepLink(uri);
    });

    // Handle deep link that launched the app
    _appLinks.getInitialLink().then((uri) {
      if (uri != null) _handleDeepLink(uri);
    });
  }

  void _handleDeepLink(Uri uri) {
    // Expected format: kinglive://live/{roomId}
    // or https://luxliveapi.nebulaqueststudios.com/live/{roomId}
    final segments = uri.pathSegments;
    if (segments.isNotEmpty && segments[0] == 'live' && segments.length > 1) {
      final roomId = segments[1];
      WidgetsBinding.instance.addPostFrameCallback((_) {
        AppRouter.navigatorKey.currentContext?.go('/live/$roomId');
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
      ],
      child: MaterialApp.router(
        title:                      'King Live',
        debugShowCheckedModeBanner: false,
        theme:                      AppTheme.dark,
        routerConfig:               AppRouter.router,
      ),
    );
  }
}
