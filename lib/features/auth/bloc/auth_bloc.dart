import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../../core/api/auth_api.dart';
import '../../../core/services/realtime_service.dart';
import '../../../core/models/app_user.dart';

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
      emit(AuthAuthenticated(result.user));
    } catch (ex) {
      emit(AuthError(_clean(ex)));
    }
  }

  Future<void> _onLogout(LogoutEvent e, Emitter<AuthState> emit) async {
    _realtime.disconnect(); // disconnect WS before clearing token
    await _storage.delete(key: 'auth_token');
    try { await _authApi.logout(); } catch (_) {}
    emit(AuthUnauthenticated());
  }

  String _clean(Object ex) =>
      ex.toString().replaceAll('Exception: ', '').replaceAll('DioException: ', '');
}
