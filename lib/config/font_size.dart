import '../l10n/l10n.dart';

/// Taille du texte de l'application (réglage « Taille du texte ») : points
/// ajoutés (ou enlevés) à chaque taille de police, avant le réglage
/// d'accessibilité du système. « Normale » (par défaut) : les tailles du thème
/// (16 pour les éléments principaux, 13 pour le reste) ; « Petite » -2,
/// « Grande » +2.
enum FontSizeOption {
  small(-2),
  normal(0),
  // Grande : Normale + 2.
  large(2);

  const FontSizeOption(this.points);

  final double points;

  String get label => tr('fontSize.$name');

  static FontSizeOption fromName(String? name) =>
      values.asNameMap()[name] ?? normal;
}
