import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../config/app_config.dart';

/// Les tâches n'ont plus d'échéance : annule les alertes programmées par une
/// version précédente de l'application.
Future<void> cancelOldAlerts() async {
  try {
    final plugin = FlutterLocalNotificationsPlugin();
    await plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@drawable/ic_notification'),
        windows: WindowsInitializationSettings(
          appName: AppConfig.appName,
          appUserModelId: AppConfig.windowsAppUserModelId,
          guid: AppConfig.windowsGuid,
        ),
      ),
    );
    await plugin.cancelAll();
  } catch (e) {
    debugPrint('Annulation des anciennes alertes : $e');
  }
}
