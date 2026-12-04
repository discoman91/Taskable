import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Options du fichier `taskable.ini` (racine du projet), embarqué dans
/// l'application à la compilation.
class AppFlags {
  AppFlags._();

  /// Menu « Développeur » des Réglages (`[developpeur] afficher=oui`).
  static bool developer = false;

  /// Lit le fichier ; absent ou illisible : menu masqué.
  static Future<void> load() async {
    try {
      final ini = await rootBundle.loadString('taskable.ini');
      developer = parseFlag(ini, 'developpeur', 'afficher');
    } catch (e) {
      debugPrint('Lecture de taskable.ini impossible : $e');
    }
  }

  /// Vrai si, dans [ini], la clé [key] de la section [section] vaut « oui »
  /// (ou true, 1). Lignes « ; » ou « # » : commentaires.
  static bool parseFlag(String ini, String section, String key) {
    var current = '';
    for (final raw in ini.split('\n')) {
      final line = raw.trim().toLowerCase();
      if (line.startsWith(';') || line.startsWith('#')) continue;
      if (line.startsWith('[') && line.endsWith(']')) {
        current = line.substring(1, line.length - 1).trim();
        continue;
      }
      final sep = line.indexOf('=');
      if (sep < 0 || current != section) continue;
      if (line.substring(0, sep).trim() == key) {
        final value = line.substring(sep + 1).trim().replaceAll('"', '');
        return const {'oui', 'true', '1'}.contains(value.trim());
      }
    }
    return false;
  }
}
