import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:task_app/core/network/api_client.dart';
import 'package:task_app/core/services/token_storage.dart';
import 'package:task_app/features/auth/repository/auth_local_repository.dart';
import 'package:task_app/features/auth/repository/auth_remote_repository.dart';
import 'package:task_app/models/user_model.dart';

part 'auth_state.dart';

class AuthCubit extends Cubit<AuthState> {
  AuthCubit({
    AuthRemoteRepository? remote,
    AuthLocalRepository? local,
    TokenStorage? tokens,
  }) : _remote = remote ?? AuthRemoteRepository(),
       _local = local ?? AuthLocalRepository(),
       _tokens = tokens ?? TokenStorage(),
       super(AuthInitial());

  final AuthRemoteRepository _remote;
  final AuthLocalRepository _local;
  final TokenStorage _tokens;

  /// Opens with the saved login and does not wait for the server. If the login
  /// has expired, the first sync finds out.
  Future<void> restoreSession() async {
    try {
      final token = await _tokens.read();
      if (token == null) return emit(AuthLoggedOut());
      var user = await _local.getUser();
      if (user == null) {
        user = await _remote.getUser(token);
        await _local.saveUser(user);
      }
      emit(AuthLoggedIn(user.copyWith(token: token)));
    } on SessionExpiredException {
      await logout(message: 'Please log in again.');
    } catch (error) {
      emit(AuthLoggedOut(_describe(error)));
    }
  }

  Future<void> signUp({
    required String name,
    required String email,
    required String password,
  }) async {
    emit(AuthLoading());
    try {
      await _remote.signUp(name: name, email: email, password: password);
      emit(AuthSignUp());
    } catch (error) {
      emit(AuthError(_describe(error)));
    }
  }

  Future<void> login({required String email, required String password}) async {
    emit(AuthLoading());
    try {
      final user = await _remote.login(email: email, password: password);
      await _tokens.write(user.token);
      await _local.saveUser(user);
      emit(AuthLoggedIn(user));
    } catch (error) {
      emit(AuthError(_describe(error)));
    }
  }

  /// Forgets the login. Tasks stay on the phone under their owner's id, so
  /// anything not yet synced is still there at the next login.
  Future<void> logout({String? message}) async {
    try {
      await _tokens.clear();
      await _local.clear();
      emit(AuthLoggedOut(message));
    } catch (error) {
      emit(AuthLoggedOut('The saved login could not be removed.'));
      debugPrint('Logout failed: $error');
    }
  }

  String _describe(Object error) {
    if (error is ApiException || error is OfflineException) {
      return error.toString();
    }
    debugPrint('Unexpected error: $error');
    return 'Something went wrong. Please try again.';
  }
}
