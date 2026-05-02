import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../bloc/auth_bloc.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double>   _fade;

  final _emailCtrl = TextEditingController();
  final _passCtrl  = TextEditingController();
  bool _obscure  = true;
  bool _isPhone  = false;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync:    this,
      duration: const Duration(milliseconds: 800),
    );
    _fade = CurvedAnimation(parent: _ctrl, curve: Curves.easeOut);
    _ctrl.forward();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _emailCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<AuthBloc, AuthState>(
      listener: (ctx, state) {
        if (state is AuthAuthenticated) ctx.go('/home');
        if (state is AuthOtpSent)        ctx.push('/otp?phone=${state.phone}');
        if (state is AuthError) {
          ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(
            content:         Text(state.message),
            backgroundColor: const Color(0xFFE74C3C),
          ));
        }
      },
      child: Scaffold(
        backgroundColor: const Color(0xFF0F0A1A),
        body: Stack(
          children: [
            const AuthBg(),
            SafeArea(
              child: FadeTransition(
                opacity: _fade,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 28),
                  child: Column(
                    children: [
                      const SizedBox(height: 60),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Image.asset('assets/images/dexo_logo.png',
                              width: 44, height: 44, fit: BoxFit.contain),
                          const SizedBox(width: 12),
                          ShaderMask(
                            shaderCallback: (b) => const LinearGradient(
                              colors: [Color(0xFFFFD700), Color(0xFFFFA500)],
                            ).createShader(b),
                            child: const Text(
                              'KING LIVE PRO',
                              style: TextStyle(
                                fontSize:    32,
                                fontWeight:  FontWeight.w900,
                                letterSpacing: 3,
                                color:       Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Live. Connect. Dominate.',
                        style: TextStyle(
                          color:       Color(0xFF9B59B6),
                          fontSize:    14,
                          letterSpacing: 1,
                        ),
                      ),
                      const SizedBox(height: 50),
                      _Toggle(
                        isPhone:  _isPhone,
                        onChange: (v) => setState(() => _isPhone = v),
                      ),
                      const SizedBox(height: 20),
                      TextField(
                        controller:   _emailCtrl,
                        keyboardType: _isPhone
                            ? TextInputType.phone
                            : TextInputType.emailAddress,
                        style: const TextStyle(color: Colors.white),
                        decoration: InputDecoration(
                          labelText: _isPhone ? 'Phone Number' : 'Email',
                          prefixIcon: Icon(
                            _isPhone
                                ? Icons.phone_outlined
                                : Icons.email_outlined,
                            color: const Color(0xFF9B59B6),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      if (!_isPhone) ...[
                        TextField(
                          controller:  _passCtrl,
                          obscureText: _obscure,
                          style: const TextStyle(color: Colors.white),
                          decoration: InputDecoration(
                            labelText: 'Password',
                            prefixIcon: const Icon(
                              Icons.lock_outline,
                              color: Color(0xFF9B59B6),
                            ),
                            suffixIcon: IconButton(
                              icon: Icon(
                                _obscure
                                    ? Icons.visibility_off_outlined
                                    : Icons.visibility_outlined,
                                color: Colors.white38,
                              ),
                              onPressed: () =>
                                  setState(() => _obscure = !_obscure),
                            ),
                          ),
                        ),
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton(
                            onPressed: () {},
                            child: const Text(
                              'Forgot password?',
                              style: TextStyle(color: Color(0xFF9B59B6)),
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 24),
                      BlocBuilder<AuthBloc, AuthState>(
                        builder: (_, s) => SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: s is AuthLoading ? null : _submit,
                            child: s is AuthLoading
                                ? const SizedBox(
                                    height: 20,
                                    width:  20,
                                    child:  CircularProgressIndicator(
                                      color:       Colors.black,
                                      strokeWidth: 2,
                                    ),
                                  )
                                : Text(
                                    _isPhone ? 'Send OTP' : 'Login',
                                    style: const TextStyle(
                                      fontSize:   16,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),
                      const Row(children: [
                        Expanded(child: Divider(color: Colors.white12)),
                        Padding(
                          padding: EdgeInsets.symmetric(horizontal: 12),
                          child: Text(
                            'or continue with',
                            style: TextStyle(color: Colors.white38, fontSize: 12),
                          ),
                        ),
                        Expanded(child: Divider(color: Colors.white12)),
                      ]),
                      const SizedBox(height: 20),
                      _GoogleSignInButton(
                        onTap: () => context
                            .read<AuthBloc>()
                            .add(GoogleLoginEvent()),
                      ),
                      const SizedBox(height: 32),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Text(
                            "Don't have an account? ",
                            style: TextStyle(color: Colors.white54),
                          ),
                          GestureDetector(
                            onTap: () => context.push('/register'),
                            child: const Text(
                              'Register',
                              style: TextStyle(
                                color:      Color(0xFFFFD700),
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 40),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _submit() {
    if (_isPhone) {
      if (_emailCtrl.text.isEmpty) return;
      context.read<AuthBloc>().add(SendOtpEvent(_emailCtrl.text.trim()));
    } else {
      if (_emailCtrl.text.isEmpty || _passCtrl.text.isEmpty) return;
      context.read<AuthBloc>().add(LoginEvent(
            email:    _emailCtrl.text.trim(),
            password: _passCtrl.text,
          ));
    }
  }
}

// ── Shared sub-widgets ────────────────────────────────────────────────────────

class AuthBg extends StatelessWidget {
  const AuthBg();

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: MediaQuery.of(context).size, painter: _AuthBgPainter());
}

class _AuthBgPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..style = PaintingStyle.fill;
    p.color = const Color(0xFF6C3483).withOpacity(0.15);
    canvas.drawCircle(Offset(size.width * 0.8, -size.height * 0.05), 200, p);
    p.color = const Color(0xFFFFD700).withOpacity(0.08);
    canvas.drawCircle(Offset(size.width * 0.15, size.height * 0.25), 60, p);
    canvas.drawCircle(Offset(size.width * 0.85, size.height * 0.65), 80, p);
  }

  @override
  bool shouldRepaint(covariant CustomPainter o) => false;
}

class _Toggle extends StatelessWidget {
  final bool isPhone;
  final ValueChanged<bool> onChange;
  const _Toggle({required this.isPhone, required this.onChange});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color:        Colors.white10,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Expanded(
            child: GestureDetector(
              onTap: () => onChange(false),
              child: _Tab(label: 'Email', selected: !isPhone),
            ),
          ),
          Expanded(
            child: GestureDetector(
              onTap: () => onChange(true),
              child: _Tab(label: 'Phone', selected: isPhone),
            ),
          ),
        ],
      ),
    );
  }
}

class _Tab extends StatelessWidget {
  final String label;
  final bool   selected;
  const _Tab({required this.label, required this.selected});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(vertical: 11),
        decoration: BoxDecoration(
          color:        selected ? const Color(0xFF6C3483) : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            color:      selected ? Colors.white : Colors.white38,
            fontWeight: selected ? FontWeight.bold : FontWeight.normal,
            fontSize:   13,
          ),
        ),
      );
}

class _SocialBtn extends StatelessWidget {
  final String icon;
  final String label;
  final VoidCallback onTap;
  const _SocialBtn({required this.icon, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color:        Colors.white10,
            borderRadius: BorderRadius.circular(12),
            border:       Border.all(color: Colors.white12),
          ),
          child: Row(
            children: [
              Text(icon, style: const TextStyle(fontSize: 18)),
              const SizedBox(width: 6),
              Text(label, style: const TextStyle(color: Colors.white70, fontSize: 12)),
            ],
          ),
        ),
      );
}

// ── Google Sign-In Button ─────────────────────────────────────────────────────

class _GoogleSignInButton extends StatelessWidget {
  final VoidCallback onTap;
  const _GoogleSignInButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width:   double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 20),
        decoration: BoxDecoration(
          color:        Colors.white,
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color:      Colors.black.withOpacity(0.15),
              blurRadius: 8,
              offset:     const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Official Google "G" logo using colored squares
            SizedBox(
              width:  24,
              height: 24,
              child: CustomPaint(painter: _GoogleLogoPainter()),
            ),
            const SizedBox(width: 12),
            const Text(
              'Continue with Google',
              style: TextStyle(
                color:      Color(0xFF3C4043),
                fontSize:   15,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.2,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GoogleLogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..style = PaintingStyle.fill;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;

    // Blue arc (top)
    paint.color = const Color(0xFF4285F4);
    canvas.drawArc(Rect.fromCircle(center: center, radius: radius),
        -1.6, 3.14, true, paint);

    // Red arc (top-left)
    paint.color = const Color(0xFFEA4335);
    canvas.drawArc(Rect.fromCircle(center: center, radius: radius),
        -1.6, -1.57, true, paint);

    // Yellow arc (bottom-left)
    paint.color = const Color(0xFFFBBC05);
    canvas.drawArc(Rect.fromCircle(center: center, radius: radius),
        1.57, 1.57, true, paint);

    // Green arc (bottom-right)
    paint.color = const Color(0xFF34A853);
    canvas.drawArc(Rect.fromCircle(center: center, radius: radius),
        3.14, 1.57, true, paint);

    // White center circle
    paint.color = Colors.white;
    canvas.drawCircle(center, radius * 0.58, paint);

    // Blue bar (the horizontal part of G)
    paint.color = const Color(0xFF4285F4);
    canvas.drawRect(
      Rect.fromLTWH(center.dx, center.dy - radius * 0.15,
          radius * 0.95, radius * 0.3),
      paint,
    );
  }

  @override
  bool shouldRepaint(_) => false;
}
