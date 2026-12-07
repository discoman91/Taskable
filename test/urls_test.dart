import 'package:flutter_test/flutter_test.dart';
import 'package:taskable/data/urls.dart';

void main() {
  test('adresses des détails, sans la ponctuation qui les suit', () {
    expect(
      findUrls(
        'Voir https://exemple.fr/a?b=1, puis (www.exemple.org/page).\n'
        'https://fr.wikipedia.org/wiki/Mars_(planète) https://exemple.fr/a?b=1',
      ),
      [
        'https://exemple.fr/a?b=1',
        'https://www.exemple.org/page',
        'https://fr.wikipedia.org/wiki/Mars_(planète)',
      ],
    );
  });

  test('texte sans adresse', () {
    expect(findUrls('Écrire à ada@www.exemple.fr, voir www. et http://'), []);
  });
}
