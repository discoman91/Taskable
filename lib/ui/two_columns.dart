import 'package:material_ui/material_ui.dart';

/// Largeur (points logiques) à partir de laquelle les listes passent sur
/// deux colonnes : téléphone déplié, fenêtre Windows. Téléphone plié : une.
const twoColumnMinWidth = 700.0;

/// Liste sur une colonne, ou sur deux si la largeur le permet. Sur deux
/// colonnes, l'ordre se lit ligne par ligne (1 | 2, puis 3 | 4…), les
/// éléments d'une ligne étant alignés en haut.
class AdaptiveColumnsList extends StatelessWidget {
  const AdaptiveColumnsList({
    super.key,
    required this.itemCount,
    required this.itemBuilder,
    this.padding,
    this.footer,
  });

  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;
  final EdgeInsetsGeometry? padding;

  /// Élément affiché tout en bas, sur toute la largeur.
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final extra = footer == null ? 0 : 1;
        if (constraints.maxWidth < twoColumnMinWidth) {
          return ListView.builder(
            padding: padding,
            itemCount: itemCount + extra,
            itemBuilder: (context, i) =>
                i < itemCount ? itemBuilder(context, i) : footer!,
          );
        }
        final rows = (itemCount + 1) ~/ 2;
        return ListView.builder(
          padding: padding,
          itemCount: rows + extra,
          itemBuilder: (context, row) {
            if (row == rows) return footer!;
            final left = row * 2;
            final right = left + 1;
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: itemBuilder(context, left)),
                Expanded(
                  child: right < itemCount
                      ? itemBuilder(context, right)
                      : const SizedBox.shrink(),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

/// Répartit des blocs de tailles différentes sur deux colonnes équilibrées :
/// chaque bloc, dans l'ordre, va dans la colonne la moins remplie (selon
/// [weight], par exemple le nombre de lignes). Retourne (gauche, droite).
(List<T>, List<T>) balanceColumns<T>(List<T> items, int Function(T) weight) {
  final left = <T>[];
  final right = <T>[];
  var leftWeight = 0;
  var rightWeight = 0;
  for (final item in items) {
    if (leftWeight <= rightWeight) {
      left.add(item);
      leftWeight += weight(item);
    } else {
      right.add(item);
      rightWeight += weight(item);
    }
  }
  return (left, right);
}
