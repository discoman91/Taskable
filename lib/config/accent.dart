import 'package:material_ui/material_ui.dart';

import '../l10n/l10n.dart';

/// Couleur principale de l'application (Réglages › Affichage › « Couleur de
/// l'application ») : orange par défaut (celui de l'icône), ou vert, bleu,
/// jaune, rouge, violet, rose, turquoise, indigo, marron. Sert de base au thème et aux éléments mis en avant
/// (sélection, boutons REPORTER, jour choisi…). [current] est tenu à jour par
/// `Settings`.
enum AppAccent {
  orange(0xFFE8670D),
  green(0xFF2E7D32),
  blue(0xFF1565C0),
  yellow(0xFFF2B705),
  red(0xFFC62828),
  // Cinq couleurs de plus (28/11/2026).
  purple(0xFF7B1FA2),
  pink(0xFFD81B60),
  teal(0xFF00897B),
  indigo(0xFF3949AB),
  brown(0xFF6D4C41);

  const AppAccent(this.value);

  final int value;

  Color get color => Color(value);

  String get label => tr('accent.$name');

  /// Couleur en vigueur.
  static AppAccent current = orange;

  static AppAccent fromName(String? name) => values.asNameMap()[name] ?? orange;
}
