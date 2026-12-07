/// [items] dans l'ordre des identifiants [order] ; ceux qui n'y sont pas
/// suivent, dans leur ordre d'origine.
List<T> inOrder<T>(List<T> items, List<String> order, String Function(T) id) {
  final rank = {for (var i = 0; i < order.length; i++) order[i]: i};
  return [
    for (final key in order)
      for (final item in items)
        if (id(item) == key) item,
    for (final item in items)
      if (!rank.containsKey(id(item))) item,
  ];
}

/// [moved] prend la place de [target] : après elle en allant vers la droite,
/// avant elle vers la gauche.
List<String> takePlace(List<String> ids, String moved, String target) {
  final at = ids.indexOf(target);
  if (moved == target || at < 0 || !ids.contains(moved)) return ids;
  return [...ids]
    ..remove(moved)
    ..insert(at, moved);
}
