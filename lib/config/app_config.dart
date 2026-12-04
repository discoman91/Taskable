/// Configuration de l'application.
///
/// Les identifiants Google sont injectés à la compilation via
/// `--dart-define-from-file=config.json` (voir config.example.json et
/// docs/GOOGLE.md).
class AppConfig {
  AppConfig._();

  static const appName = 'Taskable';

  /// « Demande de support » (Réglages › À propos).
  static const supportEmail = 'bjacobberger@gmail.com';

  /// Fichier JSON de synchro, caché dans l'espace de l'appli sur Drive.
  static const dbFileName = 'taskable_db.json';

  /// Durée de conservation des suppressions (pour les propager).
  static const tombstoneRetention = Duration(days: 30);

  /// Android : identifiant OAuth « Application Web » (`serverClientId`).
  static const googleWebClientId = String.fromEnvironment(
    'GOOGLE_WEB_CLIENT_ID',
  );

  /// Windows : identifiant OAuth « Application de bureau » et son secret.
  static const googleDesktopClientId = String.fromEnvironment(
    'GOOGLE_DESKTOP_CLIENT_ID',
  );
  static const googleDesktopClientSecret = String.fromEnvironment(
    'GOOGLE_DESKTOP_CLIENT_SECRET',
  );

  /// Synchro (espace caché de l'appli sur Drive) et lecture de Google Tasks.
  static const googleScopes = <String>[
    'https://www.googleapis.com/auth/drive.appdata',
    'https://www.googleapis.com/auth/tasks.readonly',
  ];

  static const windowsAppUserModelId = 'Benoit.Taskable';
  static const windowsGuid = '8c1f0a52-3e6d-4b7a-9a41-2d5e7c9b1f36';
}
