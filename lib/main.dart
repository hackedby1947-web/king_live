import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'core/di/injection.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/bloc/auth_bloc.dart';
import 'features/notifications/bloc/notification_bloc.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor:           Colors.transparent,
    statusBarIconBrightness:  Brightness.light,
    systemNavigationBarColor: Color(0xFF0F0A1A),
  ));

  await configureDependencies();

  runApp(const KingLiveApp());
}

class KingLiveApp extends StatelessWidget {
  const KingLiveApp({super.key});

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
