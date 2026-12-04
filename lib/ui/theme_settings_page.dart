import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../config/settings.dart';
import '../l10n/l10n.dart';
import 'settings_style.dart';

/// Libellés des modes d'affichage.
Map<ThemeMode, String> get themeLabels => {
  ThemeMode.light: tr('theme.light'),
  ThemeMode.dark: tr('theme.dark'),
  ThemeMode.system: tr('theme.system'),
};

/// Icônes des modes d'affichage.
const themeIcons = {
  ThemeMode.light: Icons.light_mode_outlined,
  ThemeMode.dark: Icons.dark_mode_outlined,
  ThemeMode.system: Icons.phone_android_outlined,
};

/// Fenêtre « Thème d'affichage » des Réglages (28/11/2026 : fenêtre de choix
/// au lieu d'une page) : clair, sombre ou comme l'appareil. Un appui choisit
/// et ferme ; ANNULER ne change rien.
Future<void> showThemePicker(BuildContext context) async {
  final settings = context.read<Settings>();
  final picked = await showDisplayMenuDialog<ThemeMode>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(tr('theme.title')),
      contentPadding: const EdgeInsets.only(top: 12),
      content: SettingsOptions(
        child: RadioGroup<ThemeMode>(
          groupValue: settings.themeMode,
          onChanged: (mode) => Navigator.of(context).pop(mode),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final mode in [
                ThemeMode.light,
                ThemeMode.dark,
                ThemeMode.system,
              ])
                RadioListTile<ThemeMode>(
                  value: mode,
                  title: Text(themeLabels[mode]!),
                  // Icône de chaque thème dans la couleur du thème.
                  secondary: Icon(
                    themeIcons[mode],
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(tr('common.cancelUpper')),
        ),
      ],
    ),
  );
  if (picked != null) await settings.setThemeMode(picked);
}
