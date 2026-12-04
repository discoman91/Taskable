import '../l10n/l10n.dart';

/// Taille du texte de l'application (réglage « Taille du texte ») : points
/// ajoutés (ou enlevés) à chaque taille de police, avant le réglage
/// d'accessibilité du système. Échelle du 28/11/2026 : « Petite » -1,
/// « Normale » +1 (par défaut), « Grande » +2 (Normale + 1).
enum FontSizeOption {
  small(-1),
  normal(1),
  // Grande : Normale + 2 depuis le 30/11/2026 (avant + 1).
  large(3);

  const FontSizeOption(this.points);

  final double points;

  /// Points ajoutés en plus dans le formulaire d'un rappel : 2 de moins que
  /// le reste de l'appli, quelle que soit la taille.
  double get formPoints => -2;

  String get label => tr('fontSize.$name');

  static FontSizeOption fromName(String? name) =>
      values.asNameMap()[name] ?? normal;
}
