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

  /// Premier jour de la semaine d'Android (1 = lundi … 7 = dimanche) ;
  /// lundi ailleurs.
  static Future<int> firstDayOfWeek() async =>
      await _invoke<int>('firstDayOfWeek') ?? DateTime.monday;

  /// Heures sur 24 h selon l'appareil.
  static Future<bool> is24Hour() async =>
      await _invoke<bool>('is24Hour') ??
      PlatformDispatcher.instance.alwaysUse24HourFormat;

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
