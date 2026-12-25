import 'package:task_app/core/network/api_client.dart';
import 'package:task_app/models/user_model.dart';

class AuthRemoteRepository {
  AuthRemoteRepository({ApiClient? api}) : _api = api ?? ApiClient();
  final ApiClient _api;

  Future<void> signUp({
    required String name,
    required String email,
    required String password,
  }) async {
    await _api.send(
      'POST',
      '/auth/signup',
      body: {'name': name, 'email': email, 'password': password},
    );
  }

  Future<UserModel> login({
    required String email,
    required String password,
  }) async {
    return UserModel.fromMap(
      await _api.send(
        'POST',
        '/auth/login',
        body: {'email': email, 'password': password},
      ),
    );
  }

  Future<UserModel> getUser(String token) async {
    return UserModel.fromMap(await _api.send('GET', '/auth', token: token));
  }
}
