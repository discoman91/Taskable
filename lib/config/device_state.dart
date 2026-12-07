import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Paramètres de l'appareil lus par le canal de `MainActivity` (Android).
class DeviceState {
  DeviceState._();

  static const _channel = MethodChannel('taskable/system');

  static Future<T?> _invoke<T>(String method) async {
    if (defaultTargetPlatform != TargetPlatform.android) return null;
    try {
      return await _channel.invokeMethod<T>(method);
    } on PlatformException catch (e) {
      debugPrint('$method indisponible : $e');
    } on MissingPluginException {
      // Tests.
    }
    return null;
  }

  /// Android : objet et texte partagés vers Taskable, lus une seule fois.
  static Future<({String? subject, String? text})?> takeShared() async {
    final map = await _invoke<Map<Object?, Object?>>('takeShared');
    return map == null
        ? null
        : (subject: map['subject'] as String?, text: map['text'] as String?);
  }

  /// [action] appelée quand un partage arrive, application déjà lancée.
  static void onShared(VoidCallback? action) {
    if (defaultTargetPlatform != TargetPlatform.android) return;
    _channel.setMethodCallHandler(
      action == null
          ? null
          : (call) async {
              if (call.method == 'shared') action();
            },
    );
  }

  /// Android avec un service de reconnaissance vocale.
  static Future<bool> canDictate() async =>
      await _invoke<bool>('canDictate') ?? false;

  /// Écran de reconnaissance vocale du système : texte dit, ou null (annulé,
  /// rien compris). [language] : « fr-FR », « en-US »…
  static Future<String?> dictate(String language) async {
    if (defaultTargetPlatform != TargetPlatform.android) return null;
    try {
      final text = await _channel.invokeMethod<String>('dictate', {
        'language': language,
      });
      return (text == null || text.trim().isEmpty) ? null : text.trim();
    } on PlatformException catch (e) {
      debugPrint('Dictée impossible : $e');
    } on MissingPluginException {
      // Tests.
    }
    return null;
  }

  /// Heures sur 24 h selon l'appareil.
  static Future<bool> is24Hour() async =>
      await _invoke<bool>('is24Hour') ??
      PlatformDispatcher.instance.alwaysUse24HourFormat;

  /// Icône assortie à la couleur [accent] (nom de `AppAccent`) : celle du
  /// lanceur sur Android, de la fenêtre et de la barre des tâches sur Windows.
  static Future<void> setAppIcon(String accent) async {
    try {
      await _channel.invokeMethod<void>('setAppIcon', {'accent': accent});
    } catch (e) {
      debugPrint('Icône inchangée : $e');
    }
  }

  /// Android : ouvre Snoozable sur un nouveau rappel intitulé [title], qui
  /// garde l'identifiant [taskId] de la tâche ; faux si Snoozable n'est pas
  /// installé.
  static Future<bool> createSnoozableReminder(
    String title, {
    required String taskId,
  }) async {
    if (defaultTargetPlatform != TargetPlatform.android) return false;
    try {
      return await _channel.invokeMethod<bool>('createSnoozableReminder', {
            'title': title,
            'taskId': taskId,
          }) ??
          false;
    } catch (e) {
      debugPrint('Ouverture de Snoozable impossible : $e');
      return false;
    }
  }

  /// Android : enregistre [content] dans Téléchargements ; null : échec.
  static Future<({String label, String uri})?> saveToDownloads(
    String name, {
    required String content,
    String mime = 'application/octet-stream',
  }) async {
    try {
      final saved = await _channel.invokeMapMethod<String, String>(
        'saveToDownloads',
        {'name': name, 'content': content, 'mime': mime},
      );
      if (saved == null) return null;
      return (label: saved['label'] ?? name, uri: saved['uri'] ?? '');
    } catch (e) {
      debugPrint('Enregistrement impossible : $e');
      return null;
    }
  }
}
