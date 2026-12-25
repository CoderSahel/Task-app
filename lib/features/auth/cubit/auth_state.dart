part of "auth_cubit.dart";

sealed class AuthState {}

/// The app is still checking for a saved login.
final class AuthInitial extends AuthState {}

final class AuthLoggedOut extends AuthState {
  /// Why the user was logged out, when it was not their choice.
  final String? message;
  AuthLoggedOut([this.message]);
}

final class AuthLoading extends AuthState {}

final class AuthSignUp extends AuthState {}

final class AuthLoggedIn extends AuthState {
  final UserModel user;
  AuthLoggedIn(this.user);
}

final class AuthError extends AuthState {
  final String error;
  AuthError(this.error);
}
