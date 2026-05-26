import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../../core/api/auth_api.dart';
import '../../../core/services/realtime_service.dart';
import '../../../core/models/app_user.dart';
import 'package:google_sign_in/google_sign_in.dart';
part 'auth_event.dart';


part 'auth_state.dart';

class AuthBloc extends Bloc<AuthEvent, AuthState> {
  final AuthApi          _authApi;
  final FlutterSecureStorage _storage;
  final RealtimeService  _realtime;

  AuthBloc({
    required AuthApi           authApi,
    required FlutterSecureStorage storage,
    required RealtimeService   realtime,
  })  : _authApi  = authApi,
        _storage  = storage,
        _realtime = realtime,
        super(AuthInitial()) {
    on<AuthCheckEvent>(_onCheck);
    on<LoginEvent>(_onLogin);
    on<RegisterEvent>(_onRegister);
    on<SendOtpEvent>(_onSendOtp);
    on<VerifyOtpEvent>(_onVerifyOtp);
    on<LogoutEvent>(_onLogout);
    on<GoogleLoginEvent>(_onGoogleLogin);
    on<RefreshUserEvent>(_onRefreshUser);
  }

  Future<void> _onCheck(AuthCheckEvent e, Emitter<AuthState> emit) async {
    final token = await _storage.read(key: 'auth_token');
    if (token == null) {
      emit(AuthUnauthenticated());
      return;
    }
    try {
      final user = await _authApi.me();
      await _realtime.reconnectWithNewToken(); // connect WS after auto-login
      emit(AuthAuthenticated(user));
    } catch (_) {
      await _storage.delete(key: 'auth_token');
      emit(AuthUnauthenticated());
    }
  }

  Future<void> _onLogin(LoginEvent e, Emitter<AuthState> emit) async {
    emit(AuthLoading());
    try {
      final result = await _authApi.login(email: e.email, password: e.password);
      await _storage.write(key: 'auth_token', value: result.token);
      await _realtime.reconnectWithNewToken(); // connect WS after login
      // Save token BEFORE emitting authenticated state
      await _storage.write(key: 'auth_token', value: result.token);
      emit(AuthAuthenticated(result.user));
    } catch (ex) {
      emit(AuthError(_clean(ex)));
    }
  }

  Future<void> _onRegister(RegisterEvent e, Emitter<AuthState> emit) async {
    emit(AuthLoading());
    try {
      final result = await _authApi.register(
        username: e.username,
        email:    e.email,
        password: e.password,
      );
      await _storage.write(key: 'auth_token', value: result.token);
      await _realtime.reconnectWithNewToken(); // connect WS after register
      // Save token BEFORE emitting authenticated state
      await _storage.write(key: 'auth_token', value: result.token);
      emit(AuthAuthenticated(result.user));
    } catch (ex) {
      emit(AuthError(_clean(ex)));
    }
  }

  Future<void> _onSendOtp(SendOtpEvent e, Emitter<AuthState> emit) async {
    emit(AuthLoading());
    try {
      await _authApi.sendOtp(e.phone);
      emit(AuthOtpSent(e.phone));
    } catch (ex) {
      emit(AuthError(_clean(ex)));
    }
  }

  Future<void> _onVerifyOtp(VerifyOtpEvent e, Emitter<AuthState> emit) async {
    emit(AuthLoading());
    try {
      final result = await _authApi.verifyOtp(phone: e.phone, code: e.code);
      await _storage.write(key: 'auth_token', value: result.token);
      // Save token BEFORE emitting authenticated state
      await _storage.write(key: 'auth_token', value: result.token);
      emit(AuthAuthenticated(result.user));
    } catch (ex) {
      emit(AuthError(_clean(ex)));
    }
  }

  static final _googleSignIn = GoogleSignIn(
    scopes: ['email', 'profile'],
  );

  Future<void> _onGoogleLogin(
      GoogleLoginEvent e, Emitter<AuthState> emit) async {
    emit(AuthLoading());
    try {
      // Sign out first to force account picker — prevents auto-selecting cached account
      await _googleSignIn.signOut();
      final account = await _googleSignIn.signIn();
      if (account == null) {
        emit(AuthError('Google sign-in cancelled.'));
        return;
      }

      final auth = await account.authentication;
      final idToken = auth.idToken ?? '';

      final result = await _authApi.googleLogin(
        idToken:     idToken,
        googleId:    account.id,
        email:       account.email,
        displayName: account.displayName,
        avatarUrl:   account.photoUrl,
      );

      // Save token BEFORE emitting authenticated state
      await _storage.write(key: 'auth_token', value: result.token);
      emit(AuthAuthenticated(result.user));
    } catch (ex) {
      emit(AuthError(_clean(ex)));
    }
  }

  Future<void> _onRefreshUser(
    RefreshUserEvent e,
    Emitter<AuthState> emit,
  ) async {
    try {
      final user = await _authApi.me();
      if (state is AuthAuthenticated) {
        emit(AuthAuthenticated(user));
      }
    } catch (_) {
      // Silently fail — don't log out on refresh error
    }
  }

  Future<void> _onLogout(LogoutEvent e, Emitter<AuthState> emit) async {
    _realtime.disconnect();
    await _storage.delete(key: 'auth_token');
    try { await _authApi.logout(); } catch (_) {}
    // Sign out of Google so account picker shows on next login
    try { await _googleSignIn.signOut(); } catch (_) {}
    emit(AuthUnauthenticated());

  }

  String _clean(Object ex) {
    if (ex is DioException) {
      final data = ex.response?.data;
      if (data is Map) {
        // Extract first validation error if present
        final errors = data['errors'] as Map?;
        if (errors != null && errors.isNotEmpty) {
          final first = errors.values.first;
          if (first is List && first.isNotEmpty) return first.first.toString();
        }
        // Fall back to message field
        final msg = data['message'] as String?;
        if (msg != null && msg.isNotEmpty) return msg;
      }
      // HTTP status fallback
      final code = ex.response?.statusCode;
      if (code == 422) return 'Invalid data. Please check your inputs.';
      if (code == 409) return 'Username or email already taken.';
      if (code == 401) return 'Invalid credentials.';
      if (code == 500) return 'Server error. Please try again.';
    }
    return ex.toString()
        .replaceAll('Exception: ', '')
        .replaceAll('DioException: ', '');
  }
}