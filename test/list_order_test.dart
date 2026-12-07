import 'package:flutter_test/flutter_test.dart';
import 'package:taskable/data/list_order.dart';

void main() {
  test('colonnes : ordre choisi, les nouvelles à la suite', () {
    expect(inOrder(['a', 'b', 'c'], ['c', 'x', 'a'], (s) => s), [
      'c',
      'a',
      'b',
    ]);
  });

  test('colonne glissée vers la droite puis vers la gauche', () {
    expect(takePlace(['a', 'b', 'c'], 'a', 'c'), ['b', 'c', 'a']);
    expect(takePlace(['a', 'b', 'c'], 'c', 'a'), ['c', 'a', 'b']);
    expect(takePlace(['a', 'b'], 'a', 'a'), ['a', 'b']);
  });
}
