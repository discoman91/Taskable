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
- Icônes : `tool/generate_icon.py` (une par couleur de `AppAccent`) ; une couleur de
  plus s'ajoute aussi à `LauncherIcon.kt`, au manifeste et au runner Windows.
- « Créer un rappel Snoozable » : intent `com.benoit.snoozable.NEW_REMINDER` + extras
  `title` et `taskId` (gardé par le rappel dans `source` = `taskable:<id>`), lus par
  `MainActivity.kt` de `..\Snoozable`.
- **Pas d'échéance, d'alerte, de répétition ni de tâche parente / sous-tâche** (retirées à
  la demande de Benoît) ; leurs colonnes restent dans la base, inutilisées.
- Largeur tablette (`twoColumnMinWidth`) : `task_board.dart`, une colonne par liste.
- Compiler Windows seulement si Benoît le demande expressément.
- Vocabulaire : « Terminer », « terminée » ; jamais « Achever » (contrairement à Snoozable).
- Ne pas commiter `config.json`.
