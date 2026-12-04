import 'package:material_ui/material_ui.dart';

import '../data/database.dart';
import '../data/lists.dart';

/// Icône d'une liste : blanche, sur un disque de sa couleur.
class ListAvatar extends StatelessWidget {
  const ListAvatar({
    super.key,
    required this.icon,
    required this.color,
    this.size = 40,
  });

  ListAvatar.of(TaskList list, {Key? key, double size = 40})
    : this(key: key, icon: list.icon, color: list.color, size: size);

  /// Clé de [listIcons].
  final String icon;
  final int color;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(color: Color(color), shape: BoxShape.circle),
    alignment: Alignment.center,
    child: Icon(
      listIcons[icon] ?? Icons.label_rounded,
      color: Colors.white,
      size: size * 0.58,
    ),
  );
}
