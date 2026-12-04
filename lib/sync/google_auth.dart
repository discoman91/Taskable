import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:google_sign_in_platform_interface/google_sign_in_platform_interface.dart';
import 'package:googleapis/drive/v3.dart' as drive;
import 'package:googleapis_auth/auth_io.dart' as oauth;
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config/app_config.dart';
import '../l10n/l10n.dart';

/// Échec de connexion Google, avec un message lisible.
class GoogleConnectException implements Exception {
  const GoogleConnectException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Connexion Google. Android : `google_sign_in`. Windows : autorisation dans
/// le navigateur (retour sur une adresse locale), jeton de rafraîchissement
/// gardé dans les préférences de l'appareil.
abstract class GoogleAuth {
  factory GoogleAuth.forPlatform() =>
      defaultTargetPlatform == TargetPlatform.android
      ? _AndroidAuth()
      : _DesktopAuth();

  /// Compte connecté (adresse), null : non connecté.
  Future<String?> account();

  /// Connexion avec fenêtre Google.
  Future<void> connect();

  /// Client autorisé sans aucune fenêtre ; null : connexion nécessaire.
  Future<http.Client?> client();

  Future<void> disconnect();
}

const _accountKey = 'google_account';

Future<String?> _readAccount() async =>
    (await SharedPreferences.getInstance()).getString(_accountKey);

class _AndroidAuth implements GoogleAuth {
  final _signIn = GoogleSignIn.instance;
  Future<void>? _initializing;

  Future<void> _init() async {
    if (AppConfig.googleWebClientId.isEmpty) {
      throw GoogleConnectException(tr('google.notConfigured'));
    }
    final pending = _initializing ??= _signIn.initialize(
      serverClientId: AppConfig.googleWebClientId,
    );
    try {
      await pending;
    } catch (_) {
      _initializing = null;
      rethrow;
    }
  }

  @override
  Future<String?> account() => _readAccount();

  @override
  Future<void> connect() async {
    await _init();
    try {
      final user = await _signIn.authenticate();
      await user.authorizationClient.authorizeScopes(AppConfig.googleScopes);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_accountKey, user.email);
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) {
        throw GoogleConnectException(tr('google.cancelled'));
      }
      rethrow;
    }
  }

  @override
  Future<http.Client?> client() async {
    final email = await _readAccount();
    if (email == null) return null;
    await _init();
    final tokens = await GoogleSignInPlatform.instance
        .clientAuthorizationTokensForScopes(
          ClientAuthorizationTokensForScopesParameters(
            request: AuthorizationRequestDetails(
              scopes: AppConfig.googleScopes,
              userId: null,
              email: email,
              promptIfUnauthorized: false,
            ),
          ),
        );
    return tokens == null ? null : _BearerClient(tokens.accessToken);
  }

  @override
  Future<void> disconnect() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_accountKey);
    try {
      await _init();
      await _signIn.signOut();
    } catch (e) {
      debugPrint('Déconnexion Google : $e');
    }
  }
}

class _DesktopAuth implements GoogleAuth {
  static const _credentialsKey = 'google_credentials';

  oauth.ClientId get _clientId {
    if (AppConfig.googleDesktopClientId.isEmpty) {
      throw GoogleConnectException(tr('google.notConfigured'));
    }
    return oauth.ClientId(
      AppConfig.googleDesktopClientId,
      AppConfig.googleDesktopClientSecret,
    );
  }

  @override
  Future<String?> account() => _readAccount();

  @override
  Future<void> connect() async {
    final id = _clientId;
    final base = http.Client();
    try {
      final credentials = await oauth
          .obtainAccessCredentialsViaUserConsent(
            id,
            AppConfig.googleScopes,
            base,
            (url) =>
                launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication),
          )
          .timeout(const Duration(minutes: 3));
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_credentialsKey, jsonEncode(credentials.toJson()));
      var account = 'Google';
      try {
        final about = await drive.DriveApi(
          oauth.authenticatedClient(base, credentials),
        ).about.get($fields: 'user(emailAddress)');
        account = about.user?.emailAddress ?? account;
      } catch (e) {
        debugPrint('Compte Google inconnu : $e');
      }
      await prefs.setString(_accountKey, account);
    } catch (e) {
      debugPrint('Connexion Google : $e');
      throw GoogleConnectException(tr('google.cancelled'));
    } finally {
      base.close();
    }
  }

  @override
  Future<http.Client?> client() async {
    final prefs = await SharedPreferences.getInstance();
    final stored = prefs.getString(_credentialsKey);
    if (stored == null) return null;
    final credentials = oauth.AccessCredentials.fromJson(
      jsonDecode(stored) as Map<String, dynamic>,
    );
    if (credentials.refreshToken == null) return null;
    return oauth.autoRefreshingClient(_clientId, credentials, http.Client());
  }

  @override
  Future<void> disconnect() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_credentialsKey);
    await prefs.remove(_accountKey);
  }
}

/// Ajoute le jeton d'accès à chaque requête.
class _BearerClient extends http.BaseClient {
  _BearerClient(this._token);
  final String _token;
  final _inner = http.Client();

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    request.headers['Authorization'] = 'Bearer $_token';
    return _inner.send(request);
  }

  @override
  void close() => _inner.close();
}
