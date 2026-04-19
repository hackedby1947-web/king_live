part of 'auth_bloc.dart';

abstract class AuthEvent {}

class AuthCheckEvent extends AuthEvent {}

class LoginEvent extends AuthEvent {
  final String email;
  final String password;
  LoginEvent({required this.email, required this.password});
}

class RegisterEvent extends AuthEvent {
  final String username;
  final String email;
  final String password;
  RegisterEvent({
    required this.username,
    required this.email,
    required this.password,
  });
}

class SendOtpEvent extends AuthEvent {
  final String phone;
  SendOtpEvent(this.phone);
}

class VerifyOtpEvent extends AuthEvent {
  final String phone;
  final String code;
  VerifyOtpEvent({required this.phone, required this.code});
}

class GoogleLoginEvent extends AuthEvent {}

class LogoutEvent extends AuthEvent {}

class RefreshUserEvent extends AuthEvent {}
