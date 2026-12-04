# CLAUDE.md — Taskable

Application Flutter de gestion de tâches, **Windows** et **Android**. Utilisateur : Benoît.
Interface et commentaires en **français**, identifiants de code en anglais.
Architecture et codes visuels repris de `..\Snoozable`.

## Règles

- Rien de `flutter pub get`, `build_runner`, builds ou Gradle dans le bac à sable de
  Claude : utiliser un onglet Terminal. Compiler seulement à la demande de Benoît.
- Import Material : `package:material_ui/material_ui.dart`, jamais `flutter/material.dart`.
- Pages et fenêtres des Réglages : `scaledRoute` et `showScaledDialog`.
- Textes : `lib/l10n/strings.dart` (une entrée par ligne, 13 langues). Ne pas le passer
  à `dart format`.
- Base : drift ; après un changement de `lib/data/database.dart`,
  `dart run build_runner build` (et `schemaVersion` + migration une fois publiée).
- Suppressions logiques (`deleted`) pour la synchro ; tâches Google supprimées
  mémorisées (`google_ignored`).
- Ne pas commiter `config.json`.
