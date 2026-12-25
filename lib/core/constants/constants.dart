class Constants {
  /// Change it with `--dart-define=API_URL=http://10.0.2.2:8000`.
  static const backendUri = String.fromEnvironment(
    'API_URL',
    defaultValue: 'https://task-app-api-sahel.onrender.com',
  );
}
