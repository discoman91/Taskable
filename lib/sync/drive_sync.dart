import 'dart:convert';

import 'package:googleapis/drive/v3.dart' as drive;
import 'package:http/http.dart' as http;

import '../config/app_config.dart';
import 'merge.dart';

/// Synchro par un fichier JSON dans l'espace caché de l'appli sur Google Drive
/// (`appDataFolder`), commun à Android et Windows.
class DriveSync {
  DriveSync(http.Client client) : _api = drive.DriveApi(client);

  final drive.DriveApi _api;

  Future<String?> _fileId() async {
    final found = await _api.files.list(
      spaces: 'appDataFolder',
      q: "name = '${AppConfig.dbFileName}'",
      orderBy: 'modifiedTime desc',
      $fields: 'files(id)',
    );
    final files = found.files;
    return files == null || files.isEmpty ? null : files.first.id;
  }

  /// Lit le fichier, le fusionne avec [local], réécrit et retourne la fusion.
  Future<SyncData> sync(SyncData local) async {
    final id = await _fileId();
    var merged = local;
    if (id != null) {
      final media =
          await _api.files.get(
                id,
                downloadOptions: drive.DownloadOptions.fullMedia,
              )
              as drive.Media;
      final text = await utf8.decodeStream(media.stream);
      if (text.trim().isNotEmpty) {
        merged = local.merge(
          SyncData.fromJson(jsonDecode(text) as Map<String, dynamic>),
        );
      }
    }
    final bytes = utf8.encode(jsonEncode(merged.toJson()));
    final media = drive.Media(
      Stream.value(bytes),
      bytes.length,
      contentType: 'application/json',
    );
    if (id == null) {
      await _api.files.create(
        drive.File(name: AppConfig.dbFileName, parents: ['appDataFolder']),
        uploadMedia: media,
      );
    } else {
      await _api.files.update(drive.File(), id, uploadMedia: media);
    }
    return merged;
  }
}
