import 'package:material_ui/material_ui.dart';

import '../app.dart' show appColor;
import '../l10n/l10n.dart';

/// Vues du menu du bas.
enum HomeView {
  tasks('tab.tasks', Icons.task_alt_outlined, Icons.task_alt),
  lists('settings.lists', Icons.list_alt_outlined, Icons.list_alt),
  done('tab.done', Icons.archive_outlined, Icons.archive),
  settings('tab.settings', Icons.settings_outlined, Icons.settings);

  const HomeView(this._labelKey, this.icon, this.selectedIcon);
  final String _labelKey;
  String get label => tr(_labelKey);
  final IconData icon;
  final IconData selectedIcon;
}

/// Menu du bas, style de Snoozable : Tâches et Listes à gauche, bouton
/// rond « + » (nouvelle tâche) au centre, Terminées et Réglages à droite ;
/// pastille derrière l'icône de la vue affichée.
class BottomMenu extends StatelessWidget {
  const BottomMenu({
    super.key,
    required this.current,
    required this.onSelect,
    required this.onAdd,
  });

  final HomeView current;
  final ValueChanged<HomeView> onSelect;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    Widget item(HomeView view) {
      final selected = view == current;
      return InkWell(
        onTap: () => onSelect(view),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Pastille derrière l'icône choisie, comme NavigationBar.
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: selected
                      ? scheme.secondaryContainer
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(
                  selected ? view.selectedIcon : view.icon,
                  color: selected
                      ? scheme.onSecondaryContainer
                      : scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                view.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: selected ? scheme.onSurface : scheme.onSurfaceVariant,
                  fontWeight: selected ? FontWeight.w600 : null,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Material(
      color: scheme.surfaceContainer,
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            Expanded(child: item(HomeView.tasks)),
            Expanded(child: item(HomeView.lists)),
            // Nouvelle tâche : bouton rond au centre.
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Tooltip(
                message: tr('tab.new'),
                child: FloatingActionButton(
                  heroTag: null,
                  elevation: 2,
                  shape: const CircleBorder(),
                  backgroundColor: appColor,
                  foregroundColor: Colors.white,
                  onPressed: onAdd,
                  child: const Icon(Icons.add, size: 30),
                ),
              ),
            ),
            Expanded(child: item(HomeView.done)),
            Expanded(child: item(HomeView.settings)),
          ],
        ),
      ),
    );
  }
}
