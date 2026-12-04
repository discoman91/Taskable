import 'package:material_ui/material_ui.dart';

/// Affichage bord à bord (imposé par Android 15+, version cible 35 et plus) :
/// le contenu passe sous la barre de navigation du système. Une liste sans
/// marge s'en écarte d'elle-même ; une liste avec une marge fixe la perd et
/// son dernier élément se cache sous la barre (ou l'encoche, téléphone en
/// paysage). [base] augmentée des marges du système à gauche, à droite et en
/// bas. Le haut est laissé : la barre d'application s'en charge.
///
/// Écran avec une barre du bas (menu de l'accueil) : `Scaffold` a déjà
/// retiré la marge du bas, rien n'est ajouté deux fois.
EdgeInsets withSystemInsets(BuildContext context, EdgeInsets base) {
  final system = MediaQuery.paddingOf(context);
  return base.copyWith(
    left: base.left + system.left,
    right: base.right + system.right,
    bottom: base.bottom + system.bottom,
  );
}
