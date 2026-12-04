// Numéro de version, augmenté à chaque compilation (compile.ps1, F5 dans
// VS Code) :
//
//     dart tool/bump_version.dart
//
// Dans pubspec.yaml, « 0.1.4+5 » devient « 0.1.5+6 » (version Android et
// Windows) ; lib/config/app_version.dart reprend « 0.1.5 » (écran « À propos »).
import 'dart:io';

final _version = RegExp(
  r'^version: (\d+)\.(\d+)\.(\d+)\+(\d+)[ \t]*(?=\r?$)',
  multiLine: true,
);

/// Contenu de pubspec.yaml avec la version suivante, et cette version.
({String pubspec, String version}) bumpVersion(String pubspec) {
  final m = _version.firstMatch(pubspec);
  if (m == null) {
    throw const FormatException('version: x.y.z+n absente de pubspec.yaml');
  }
  final version = '${m[1]}.${m[2]}.${int.parse(m[3]!) + 1}';
  final build = int.parse(m[4]!) + 1;
  return (
    pubspec: pubspec.replaceRange(m.start, m.end, 'version: $version+$build'),
    version: version,
  );
}

void main() {
  final root = File.fromUri(Platform.script).parent.parent.path;
  final file = File('$root/pubspec.yaml');
  final next = bumpVersion(file.readAsStringSync());
  file.writeAsStringSync(next.pubspec);
  File('$root/lib/config/app_version.dart').writeAsStringSync(
    '// Fichier GÉNÉRÉ à chaque compilation par tool/bump_version.dart.\n'
    "const appVersion = '${next.version}';\n",
  );
  stdout.writeln('Version ${next.version}');
}
