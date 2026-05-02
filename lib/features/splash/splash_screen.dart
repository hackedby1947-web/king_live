import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../auth/bloc/auth_bloc.dart';
import '../chat/bloc/chat_bloc.dart';
import '../../core/services/app_version_service.dart';
import '../../core/di/injection.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  late AnimationController _crownCtrl;
  late AnimationController _textCtrl;
  late AnimationController _glowCtrl;

  late Animation<double> _crownScale;
  late Animation<double> _crownOpacity;
  late Animation<double> _textOpacity;
  late Animation<Offset>  _textSlide;
  late Animation<double> _glowRadius;

  @override
  void initState() {
    super.initState();

    _crownCtrl = AnimationController(
      vsync:    this,
      duration: const Duration(milliseconds: 1200),
    );
    _textCtrl = AnimationController(
      vsync:    this,
      duration: const Duration(milliseconds: 800),
    );
    _glowCtrl = AnimationController(
      vsync:    this,
      duration: const Duration(milliseconds: 1500),
    )..repeat(reverse: true);

    _crownScale = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _crownCtrl, curve: Curves.elasticOut),
    );
    _crownOpacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _crownCtrl,
        curve: const Interval(0.0, 0.5, curve: Curves.easeIn),
      ),
    );
    _textOpacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _textCtrl, curve: Curves.easeIn),
    );
    _textSlide = Tween<Offset>(
      begin: const Offset(0, 0.3),
      end:   Offset.zero,
    ).animate(CurvedAnimation(parent: _textCtrl, curve: Curves.easeOutCubic));
    _glowRadius = Tween<double>(begin: 60.0, end: 100.0).animate(
      CurvedAnimation(parent: _glowCtrl, curve: Curves.easeInOut),
    );

    _run();
  }

  Future<void> _run() async {
    await Future.delayed(const Duration(milliseconds: 300));
    await _crownCtrl.forward();
    await Future.delayed(const Duration(milliseconds: 200));
    await _textCtrl.forward();
    // Min splash duration — then wait for auth check to complete
    await Future.delayed(const Duration(milliseconds: 800));
    if (!mounted) return;
    // AuthBloc was already given AuthCheckEvent in main.dart.
    // Wait for it to resolve (max 5 s) then route.
    final authBloc = context.read<AuthBloc>();
    if (authBloc.state is AuthInitial || authBloc.state is AuthLoading) {
      await authBloc.stream.firstWhere(
        (s) => s is AuthAuthenticated || s is AuthUnauthenticated,
      ).timeout(
        const Duration(seconds: 5),
        onTimeout: () => AuthUnauthenticated(),
      );
    }
    if (!mounted) return;

    // Check app version — show update/maintenance dialog if needed
    try {
      final versionService = AppVersionService(client: getIt());
      final versionResult  = await versionService.check();
      if (!mounted) return;
      if (versionResult.needsAction) {
        final canProceed = await handleVersionCheck(context, versionResult);
        if (!canProceed || !mounted) return;
      }
    } catch (_) {
      // Version check failed — allow app to proceed normally
    }

    if (!mounted) return;
    final state = authBloc.state;
    if (state is AuthAuthenticated) {
      // Fetch unread count on login so badge is correct from the start
      try {
        context.read<ChatBloc>().add(FetchUnreadCountEvent());
      } catch (_) {}
      context.go('/home');
    } else {
      context.go('/auth');
    }
  }

  @override
  void dispose() {
    _crownCtrl.dispose();
    _textCtrl.dispose();
    _glowCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(0.0, -0.2),
            radius: 1.4,
            colors: [Color(0xFF1A0A2E), Color(0xFF0A0515)],
          ),
        ),
        child: Stack(
          children: [
            Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // Crown
                  AnimatedBuilder(
                    animation: _crownCtrl,
                    builder:   (_, __) => AnimatedBuilder(
                      animation: _glowCtrl,
                      builder:   (_, __) => Transform.scale(
                        scale: _crownScale.value,
                        child: Opacity(
                          opacity: _crownOpacity.value,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              Container(
                                width:  _glowRadius.value * 2,
                                height: _glowRadius.value * 2,
                                decoration: BoxDecoration(
                                  shape:      BoxShape.circle,
                                  boxShadow: [
                                    BoxShadow(
                                      color:       const Color(0xFF6C3483)
                                          .withOpacity(0.4),
                                      blurRadius:  _glowRadius.value,
                                      spreadRadius: _glowRadius.value / 3,
                                    ),
                                  ],
                                ),
                              ),
                              Image.asset(
                                'assets/images/dexo_logo.png',
                                width: 240,
                                height: 192,
                                fit: BoxFit.contain,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 32),

                  // Text
                  SlideTransition(
                    position: _textSlide,
                    child: FadeTransition(
                      opacity: _textOpacity,
                      child: Column(
                        children: [
                          ShaderMask(
                            shaderCallback: (b) => const LinearGradient(
                              colors: [
                                Color(0xFFFFD700),
                                Color(0xFFFFA500),
                                Color(0xFFFFD700),
                              ],
                            ).createShader(b),
                            child: const Text(
                              'KING LIVE PRO',
                              style: TextStyle(
                                fontFamily:  'Georgia',
                                fontSize:    32,
                                fontWeight:  FontWeight.w900,
                                letterSpacing: 12,
                                color:       Colors.white,
                              ),
                            ),
                          ),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Container(
                                width:  40,
                                height: 1,
                                color: const Color(0xFF6C3483)
                                    .withOpacity(0.6),
                              ),
                              const SizedBox(width: 12),
                              Container(
                                width:  8,
                                height: 8,
                                decoration: const BoxDecoration(
                                  color:  Color(0xFFFF3366),
                                  shape:  BoxShape.circle,
                                  boxShadow: [
                                    BoxShadow(
                                      color:       Color(0xFFFF3366),
                                      blurRadius:  8,
                                      spreadRadius: 2,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12),
                              Text(
                                'LIVE',
                                style: TextStyle(
                                  fontSize:    24,
                                  fontWeight:  FontWeight.w300,
                                  letterSpacing: 18,
                                  color: const Color(0xFFC39BD3)
                                      .withOpacity(0.9),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Container(
                                width:  40,
                                height: 1,
                                color: const Color(0xFF6C3483)
                                    .withOpacity(0.6),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 60),
                  FadeTransition(
                    opacity: _textOpacity,
                    child: SizedBox(
                      width: 120,
                      child: LinearProgressIndicator(
                        backgroundColor: const Color(0xFF2D1B4E),
                        valueColor: const AlwaysStoppedAnimation<Color>(
                          Color(0xFFFFD700),
                        ),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Positioned(
              bottom: 40,
              left:   0,
              right:  0,
              child: FadeTransition(
                opacity: _textOpacity,
                child: const Text(
                  'v1.0.0',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Color(0xFF6C3483), fontSize: 12, letterSpacing: 2),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CrownIcon extends StatelessWidget {
  final double size;
  const _CrownIcon({required this.size});

  @override
  Widget build(BuildContext context) => CustomPaint(
        size:    Size(size, size * 0.8),
        painter: _CrownPainter(),
      );
}

class _CrownPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final gold = Paint()
      ..shader = LinearGradient(
        begin:  Alignment.topCenter,
        end:    Alignment.bottomCenter,
        colors: const [Color(0xFFFFE066), Color(0xFFFFB300), Color(0xFFE65100)],
      ).createShader(Rect.fromLTWH(0, 0, w, h));

    final path = Path()
      ..moveTo(0, h)
      ..lineTo(0, h * 0.45)
      ..lineTo(w * 0.22, h * 0.7)
      ..lineTo(w * 0.35, h * 0.15)
      ..lineTo(w * 0.5, h * 0.5)
      ..lineTo(w * 0.65, h * 0.15)
      ..lineTo(w * 0.78, h * 0.7)
      ..lineTo(w, h * 0.45)
      ..lineTo(w, h)
      ..close();

    canvas.drawPath(path, gold);

    final basePaint = Paint()
      ..shader = const LinearGradient(
        colors: [Color(0xFFFFE066), Color(0xFFFFB300)],
      ).createShader(Rect.fromLTWH(0, h * 0.82, w, h * 0.18));
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(0, h * 0.82, w, h * 0.18),
        const Radius.circular(4),
      ),
      basePaint,
    );

    _jewel(canvas, Offset(w * 0.5, h * 0.45), 8, const Color(0xFFFF3366));
    _jewel(canvas, Offset(w * 0.22, h * 0.62), 5, const Color(0xFF4488FF));
    _jewel(canvas, Offset(w * 0.78, h * 0.62), 5, const Color(0xFF00CC66));
    _ball(canvas, Offset(w * 0.35, h * 0.15), 5, const Color(0xFFFFE066));
    _ball(canvas, Offset(w * 0.5, h * 0.04), 7, const Color(0xFFFFD700));
    _ball(canvas, Offset(w * 0.65, h * 0.15), 5, const Color(0xFFFFE066));
  }

  void _jewel(Canvas c, Offset o, double r, Color color) {
    c.drawCircle(o, r,
        Paint()
          ..color = color
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4));
    c.drawCircle(o, r * 0.7, Paint()..color = color.withOpacity(0.9));
  }

  void _ball(Canvas c, Offset o, double r, Color color) {
    c.drawCircle(o, r + 2,
        Paint()
          ..color = color
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3));
    c.drawCircle(o, r, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}
