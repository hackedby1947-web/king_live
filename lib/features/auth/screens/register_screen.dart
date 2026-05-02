import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../bloc/auth_bloc.dart';
import 'login_screen.dart' show AuthBg;

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _usernameCtrl = TextEditingController();
  final _emailCtrl    = TextEditingController();
  final _passCtrl     = TextEditingController();
  bool _obscure = true;
  bool _agreed  = false;

  @override
  void dispose() {
    _usernameCtrl.dispose();
    _emailCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<AuthBloc, AuthState>(
      listener: (ctx, state) {
        if (state is AuthAuthenticated) ctx.go('/home');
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
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 20),
                    IconButton(
                      icon: const Icon(Icons.arrow_back_ios,
                          color: Colors.white70),
                      onPressed: () => context.pop(),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Create Account',
                      style: TextStyle(
                        color:      Colors.white,
                        fontSize:   28,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Join the King Live Pro community',
                      style: TextStyle(
                        color:   Color(0xFF9B59B6),
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 32),
                    _field(
                      controller: _usernameCtrl,
                      label:      'Username',
                      hint:       'Choose a unique username',
                      icon:       Icons.person_outline,
                    ),
                    const SizedBox(height: 14),
                    _field(
                      controller:   _emailCtrl,
                      label:        'Email',
                      icon:         Icons.email_outlined,
                      keyboardType: TextInputType.emailAddress,
                    ),
                    const SizedBox(height: 14),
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
                    const SizedBox(height: 20),
                    Row(
                      children: [
                        Checkbox(
                          value:    _agreed,
                          onChanged: (v) => setState(() => _agreed = v!),
                          fillColor: WidgetStateProperty.resolveWith((s) =>
                              s.contains(WidgetState.selected)
                                  ? const Color(0xFFFFD700)
                                  : Colors.white24),
                        ),
                        Expanded(
                          child: RichText(
                            text: const TextSpan(
                              style: TextStyle(
                                  color: Colors.white54, fontSize: 12),
                              children: [
                                TextSpan(text: 'I agree to the '),
                                TextSpan(
                                  text:  'Terms of Service',
                                  style: TextStyle(color: Color(0xFFFFD700)),
                                ),
                                TextSpan(text: ' and '),
                                TextSpan(
                                  text:  'Privacy Policy',
                                  style: TextStyle(color: Color(0xFFFFD700)),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    BlocBuilder<AuthBloc, AuthState>(
                      builder: (_, s) => SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed:
                              (s is AuthLoading || !_agreed) ? null : _submit,
                          child: s is AuthLoading
                              ? const SizedBox(
                                  height: 20,
                                  width:  20,
                                  child:  CircularProgressIndicator(
                                    color:       Colors.black,
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Text(
                                  'Create Account',
                                  style: TextStyle(
                                    fontSize:   16,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Text(
                          'Already have an account? ',
                          style: TextStyle(color: Colors.white54),
                        ),
                        GestureDetector(
                          onTap: () => context.pop(),
                          child: const Text(
                            'Login',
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
          ],
        ),
      ),
    );
  }

  Widget _field({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    String? hint,
    TextInputType? keyboardType,
  }) =>
      TextField(
        controller:   controller,
        keyboardType: keyboardType,
        style:        const TextStyle(color: Colors.white),
        decoration:   InputDecoration(
          labelText: label,
          hintText:  hint,
          prefixIcon: Icon(icon, color: const Color(0xFF9B59B6)),
        ),
      );

  void _submit() {
    if (_usernameCtrl.text.isEmpty ||
        _emailCtrl.text.isEmpty ||
        _passCtrl.text.isEmpty) return;

    context.read<AuthBloc>().add(RegisterEvent(
          username: _usernameCtrl.text.trim(),
          email:    _emailCtrl.text.trim(),
          password: _passCtrl.text,
        ));
  }
}
