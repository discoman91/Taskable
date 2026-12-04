import 'package:material_ui/material_ui.dart';

import '../app.dart' show AddPointsTextScaler;

/// Police [points] plus petite (négatif) ou plus grande pour [child].
class ShiftedText extends StatelessWidget {
  const ShiftedText({super.key, required this.points, required this.child});

  final double points;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    return MediaQuery(
      data: media.copyWith(
        textScaler: AddPointsTextScaler(media.textScaler, points),
      ),
      child: child,
    );
  }
}

/// Réglages et tous leurs sous-menus : police 1 point plus petite que le
/// reste de l'application (28/11/2026). Posée sur l'écran Réglages
/// (`HomePage`) ; les pages et fenêtres qu'il ouvre en héritent
/// ([scaledRoute], [showScaledDialog]).
class SettingsText extends StatelessWidget {
  const SettingsText({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => ShiftedText(points: -1, child: child);
}

/// Points des options des fenêtres et pages de choix des Réglages (motifs de
/// Vibration, taille du texte, couleur, durée, langue…) : une seule taille
/// pour toutes (28/11/2026), 2 points de moins que leur écran.
const settingsOptionPoints = -2.0;

/// Hauteur minimale d'une ligne de choix des Réglages : l'écart de la
/// fenêtre « Durée de l'alerte », retenu pour toutes les listes d'options
/// (28/11/2026) : 34 points, sans marge, densité resserrée, case compacte.
const settingsOptionTileHeight = 34.0;

/// Options d'une fenêtre ou page de choix des Réglages : taille commune
/// [settingsOptionPoints], lignes resserrées comme « Durée de l'alerte ».
class SettingsOptions extends StatelessWidget {
  const SettingsOptions({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ShiftedText(
      points: settingsOptionPoints,
      child: Theme(
        // Case à cocher compacte (sans zone d'appui agrandie).
        data: theme.copyWith(
          radioTheme: theme.radioTheme.copyWith(
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
        ),
        child: ListTileTheme.merge(
          minTileHeight: settingsOptionTileHeight,
          minVerticalPadding: 0,
          visualDensity: const VisualDensity(vertical: -4),
          child: child,
        ),
      ),
    );
  }
}

/// Réglages › Affichage et tous ses sous-menus (Mode d'affichage, Autres,
/// Langue, fenêtres de choix) : encore 1 point de moins que les Réglages.
class DisplayMenuText extends StatelessWidget {
  const DisplayMenuText({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => ShiftedText(points: -1, child: child);
}

/// Taille du texte de [from] appliquée à [child] (page ou fenêtre ouverte
/// depuis [from] : elle reçoit sinon celle de toute l'application).
Widget _withTextScaleOf(
  TextScaler scaler,
  BuildContext context,
  Widget child,
) => MediaQuery(
  data: MediaQuery.of(context).copyWith(textScaler: scaler),
  child: child,
);

/// [MaterialPageRoute] dont la page garde la taille du texte de l'écran qui
/// l'ouvre ([context]) : sous-menus des Réglages ([SettingsText]).
MaterialPageRoute<T> scaledRoute<T>(
  BuildContext context,
  WidgetBuilder builder,
) {
  final scaler = MediaQuery.textScalerOf(context);
  return MaterialPageRoute<T>(
    builder: (route) => _withTextScaleOf(scaler, route, builder(route)),
  );
}

/// [showDialog] dont la fenêtre garde la taille du texte de l'écran qui
/// l'ouvre ([context]) : fenêtres des Réglages ([SettingsText]). Ailleurs,
/// sans effet (même taille que l'application).
Future<T?> showScaledDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
}) {
  final scaler = MediaQuery.textScalerOf(context);
  return showDialog<T>(
    context: context,
    barrierDismissible: barrierDismissible,
    // Le titre garde la taille unique des titres de fenêtre
    // ([DialogTitleSize]), malgré la police réduite héritée de l'écran.
    builder: (dialog) => _CompensatedDialogTitle(
      rootScaler: MediaQuery.textScalerOf(dialog),
      scaler: scaler,
      child: _withTextScaleOf(scaler, dialog, Builder(builder: builder)),
    ),
  );
}

/// Taille unique du titre de toutes les fenêtres (popups) de l'appli, en
/// points avant la taille du texte choisie (28/11/2026) : 18, au lieu de 24
/// (`headlineSmall`). Posée sur toute l'appli par [DialogTitleSize].
const dialogTitleSize = 18.0;

/// Thème du titre des fenêtres : [dialogTitleSize], partout (posé dans
/// `MaterialApp.builder`, au-dessus du navigateur : toutes les fenêtres en
/// héritent).
class DialogTitleSize extends StatelessWidget {
  const DialogTitleSize({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      _dialogTitleTheme(context, dialogTitleSize, child);
}

Widget _dialogTitleTheme(BuildContext context, double size, Widget child) {
  final theme = Theme.of(context);
  final base = theme.textTheme.headlineSmall;
  if (base == null) return child;
  return Theme(
    data: theme.copyWith(
      dialogTheme: theme.dialogTheme.copyWith(
        titleTextStyle: base.copyWith(fontSize: size),
      ),
    ),
    child: child,
  );
}

/// Fenêtre ouverte depuis un écran à police réduite ([showScaledDialog]) :
/// son titre est agrandi d'autant, pour rester à [dialogTitleSize] comme
/// dans toutes les autres fenêtres.
class _CompensatedDialogTitle extends StatelessWidget {
  const _CompensatedDialogTitle({
    required this.rootScaler,
    required this.scaler,
    required this.child,
  });

  /// Taille du texte de l'appli ; [scaler] : celle de l'écran d'origine.
  final TextScaler rootScaler;
  final TextScaler scaler;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    // Écart en points entre l'écran d'origine et l'appli, ramené à la police
    // avant agrandissement (le réglage du système multiplie les tailles).
    final perPoint =
        rootScaler.scale(dialogTitleSize + 1) -
        rootScaler.scale(dialogTitleSize);
    if (perPoint <= 0) return child;
    final gap =
        (scaler.scale(dialogTitleSize) - rootScaler.scale(dialogTitleSize)) /
        perPoint;
    return _dialogTitleTheme(context, dialogTitleSize - gap, child);
  }
}

/// Fenêtre du menu Affichage : garde la taille de son écran, déjà réduite
/// ([SettingsText] puis [DisplayMenuText]).
Future<T?> showDisplayMenuDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
}) => showScaledDialog<T>(context: context, builder: builder);

/// Lignes des Réglages (et de leurs sous-pages) : l'icône propre à chaque
/// réglage dans la couleur du thème choisie, le détail en petite police
/// grise. Les icônes de droite (›, crayon) restent grises ([SettingsTrailing]).
Widget settingsTileTheme(
  BuildContext context, {
  required Widget child,
  double? minTileHeight,
  double? minVerticalPadding,
}) {
  final theme = Theme.of(context);
  final scheme = theme.colorScheme;
  return Theme(
    // Interrupteurs (Ne pas déranger…) dans la couleur du thème, même
    // désactivés : bord et pastille de cette couleur.
    data: theme.copyWith(
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? scheme.onPrimary
              : scheme.primary,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? scheme.primary
              : scheme.surfaceContainerHighest,
        ),
        trackOutlineColor: WidgetStatePropertyAll(scheme.primary),
      ),
    ),
    child: ListTileTheme.merge(
      minTileHeight: minTileHeight,
      minVerticalPadding: minVerticalPadding,
      iconColor: scheme.primary,
      subtitleTextStyle: theme.textTheme.bodySmall?.copyWith(
        color: scheme.onSurfaceVariant,
      ),
      child: child,
    ),
  );
}

/// Icône à droite d'un réglage (› ou crayon) : grise, pour que seule
/// l'icône du réglage, à gauche, soit dans la couleur du thème.
class SettingsTrailing extends StatelessWidget {
  const SettingsTrailing(this.icon, {super.key});

  final IconData icon;

  @override
  Widget build(BuildContext context) =>
      Icon(icon, color: Theme.of(context).colorScheme.onSurfaceVariant);
}
