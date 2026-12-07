import 'package:flutter_test/flutter_test.dart';
import 'package:taskable/data/shared_text.dart';

void main() {
  test('partage : objet en titre, corps en détails', () {
    expect(sharedTask(' Réunion ', 'Bonjour,\r\nà demain.\r\n'), (
      title: 'Réunion',
      notes: 'Bonjour,\nà demain.',
    ));
  });

  test('sans objet : première ligne en titre, sauf une adresse', () {
    expect(sharedTask(null, 'Acheter du pain\ncomplet'), (
      title: 'Acheter du pain',
      notes: 'complet',
    ));
    expect(sharedTask('', 'https://exemple.fr/a'), (
      title: '',
      notes: 'https://exemple.fr/a',
    ));
    expect(sharedTask(null, '  '), isNull);
  });
}
