import 'dart:convert';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../config/device_state.dart';
import '../config/settings.dart';
import '../data/backup.dart';
import '../data/task_store.dart';
import '../l10n/l10n.dart';
import 'language_settings_page.dart' show rebuildAllScreens;
import 'settings_style.dart';
import 'task_actions.dart';

/// Réglages › Sauvegarde sur fichier : sauvegarde complète et restauration
/// d'un fichier .bak.
class BackupPage extends StatelessWidget {
  const BackupPage({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(tr('backup.menu.title'))),
    body: settingsTileTheme(
      context,
      child: ListView(
        children: [
          ListTile(
            leading: const Icon(Icons.sd_storage_outlined),
            title: Text(tr('backup.export.title')),
            subtitle: Text(tr('settings.backup.export.short')),
            trailing: const SettingsTrailing(Icons.chevron_right),
            onTap: () => exportBackup(context),
          ),
          ListTile(
            leading: const Icon(Icons.restore),
            title: Text(tr('backup.restore.title')),
            subtitle: Text(tr('settings.backup.restore.short')),
            trailing: const SettingsTrailing(Icons.chevron_right),
            onTap: () => restoreBackup(context),
          ),
        ],
      ),
    ),
  );
}

void _tell(ScaffoldMessengerState messenger, String text) => messenger
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(text)));

/// Enregistre [text] sous [name] : dans Téléchargements (Android), ou à
/// l'endroit choisi (Windows). Rend l'emplacement ; null : annulé ou échec.
Future<String?> _writeFile(String name, String text) async {
  if (defaultTargetPlatform == TargetPlatform.android) {
    return (await DeviceState.saveToDownloads(name, content: text))?.label;
  }
  final location = await getSaveLocation(suggestedName: name);
  if (location == null) return null;
  await XFile.fromData(
    utf8.encode(text),
    mimeType: 'application/octet-stream',
  ).saveTo(location.path);
  return location.path;
}

/// Sauvegarde complète : tout dans un fichier .bak.
Future<void> exportBackup(BuildContext context) async {
  final store = context.read<TaskStore>();
  final messenger = ScaffoldMessenger.of(context);
  final ok = await confirm(
    context,
    title: tr('backup.export.title'),
    body: tr('backup.export.confirm'),
    action: tr('backup.export.action'),
  );
  if (!ok) return;
  final now = DateTime.now();
  try {
    final where = await _writeFile(
      backupFileName(now),
      await buildBackup(await store.exportData(), now),
    );
    if (where != null) {
      _tell(messenger, tr('backup.export.saved', {'where': where}));
    } else if (defaultTargetPlatform == TargetPlatform.android) {
      _tell(messenger, tr('backup.export.failed'));
    }
  } catch (e) {
    debugPrint('Sauvegarde : $e');
    _tell(messenger, tr('backup.export.failed'));
  }
}

/// Restauration : choix du fichier, confirmation (tout est remplacé), puis
/// tâches, listes et réglages rechargés.
Future<void> restoreBackup(BuildContext context) async {
  final store = context.read<TaskStore>();
  final settings = context.read<Settings>();
  final messenger = ScaffoldMessenger.of(context);
  final file = await openFile();
  if (file == null) return;
  BackupContent? backup;
  try {
    backup = parseBackup(await file.readAsString());
  } catch (e) {
    debugPrint('Lecture de la sauvegarde : $e');
  }
  if (backup == null) {
    _tell(messenger, tr('backup.invalid'));
    return;
  }
  if (!context.mounted) return;
  final count = backup.data.tasks.length;
  final ok = await confirm(
    context,
    title: tr('backup.restore.title'),
    body: tr('backup.restore.confirm', {'n': count}),
    action: tr('backup.restore.action'),
    style: pauseButtonStyle(),
  );
  if (!ok) return;
  await applyBackupPrefs(backup.prefs);
  await store.restoreData(backup.data);
  await settings.load();
  await settings.refreshRegion();
  rebuildAllScreens();
  store.rescheduleAlerts();
  _tell(messenger, tr('backup.restore.done', {'n': count}));
}
