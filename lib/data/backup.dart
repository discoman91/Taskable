import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../config/app_version.dart';
import '../sync/merge.dart';

/// Sauvegarde complète, sur le modèle de Snoozable : toutes les tâches
/// (terminées comprises), listes et réglages dans un seul fichier
/// `Taskable Backup AAMMJJ_HHmmSS.bak` (JSON). Le compte Google reste à
/// l'appareil.
const backupFormat = 1;

/// Réglages propres à l'appareil, ni sauvegardés ni restaurés.
bool isDeviceKey(String key) =>
    key.startsWith('google') ||
    key.startsWith('drive_') ||
    key.startsWith('flutter.');

/// `Taskable Backup 261204_153045.bak`.
String backupFileName(DateTime at) {
  String two(int n) => n.toString().padLeft(2, '0');
  return 'Taskable Backup ${two(at.year % 100)}${two(at.month)}${two(at.day)}'
      '_${two(at.hour)}${two(at.minute)}${two(at.second)}.bak';
}

Map<String, Object> _encodePrefs(SharedPreferences prefs) {
  final out = <String, Object>{};
  for (final key in prefs.getKeys()) {
    if (isDeviceKey(key)) continue;
    final v = prefs.get(key);
    if (v is bool) {
      out[key] = {'t': 'b', 'v': v};
    } else if (v is int) {
      out[key] = {'t': 'i', 'v': v};
    } else if (v is double) {
      out[key] = {'t': 'd', 'v': v};
    } else if (v is String) {
      out[key] = {'t': 's', 'v': v};
    } else if (v is List<String>) {
      out[key] = {'t': 'l', 'v': v};
    }
  }
  return out;
}

/// Texte de la sauvegarde : [data] et les préférences de l'appareil.
Future<String> buildBackup(SyncData data, DateTime now) async {
  final prefs = await SharedPreferences.getInstance();
  return const JsonEncoder.withIndent(' ').convert({
    'app': 'Taskable',
    'format': backupFormat,
    'appVersion': appVersion,
    'createdAt': now.toIso8601String(),
    'data': data.toJson(),
    'prefs': _encodePrefs(prefs),
  });
}

/// Contenu d'une sauvegarde lue.
class BackupContent {
  const BackupContent(this.data, this.prefs, this.createdAt);
  final SyncData data;
  final Map<String, Object> prefs;
  final DateTime? createdAt;
}

/// Lit [text] ; null si ce n'est pas une sauvegarde Taskable lisible.
BackupContent? parseBackup(String text) {
  try {
    final j = jsonDecode(text);
    if (j is! Map || j['app'] != 'Taskable' || j['data'] is! Map) return null;
    if (((j['format'] as num?)?.toInt() ?? 1) > backupFormat) return null;
    final data = SyncData.fromJson(j['data'] as Map<String, dynamic>);
    final prefs = <String, Object>{};
    final raw = j['prefs'];
    if (raw is Map) {
      for (final e in raw.entries) {
        if (e.value is Map && !isDeviceKey('${e.key}')) {
          prefs['${e.key}'] = e.value as Object;
        }
      }
    }
    return BackupContent(data, prefs, DateTime.tryParse('${j['createdAt']}'));
  } catch (_) {
    // Fichier quelconque, ou abîmé.
    return null;
  }
}

/// Remplace les préférences de l'appareil (hors réglages propres à lui) par
/// celles de la sauvegarde.
Future<void> applyBackupPrefs(Map<String, Object> saved) async {
  final prefs = await SharedPreferences.getInstance();
  for (final key in prefs.getKeys().toList()) {
    if (!isDeviceKey(key)) await prefs.remove(key);
  }
  for (final e in saved.entries) {
    final m = e.value as Map;
    final v = m['v'];
    switch (m['t']) {
      case 'b' when v is bool:
        await prefs.setBool(e.key, v);
      case 'i' when v is num:
        await prefs.setInt(e.key, v.toInt());
      case 'd' when v is num:
        await prefs.setDouble(e.key, v.toDouble());
      case 's' when v is String:
        await prefs.setString(e.key, v);
      case 'l' when v is List:
        await prefs.setStringList(e.key, [for (final s in v) '$s']);
    }
  }
}
