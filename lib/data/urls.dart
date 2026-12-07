/// Adresses web écrites dans un texte : `http://`, `https://` ou `www.`.
final _url = RegExp(
  r'(?:https?://|(?<![\w@./-])www\.)[^\s<>"«»]+',
  caseSensitive: false,
);

/// Ponctuation qui suit une adresse sans en faire partie.
const _trailing = '.,;:!?\'’]}';

/// Adresses de [text], dans l'ordre, sans doublon ; `www.` complété en https.
List<String> findUrls(String text) =>
    {for (final match in _url.allMatches(text)) ?_clean(match[0]!)}.toList();

String? _clean(String raw) {
  var url = raw;
  while (url.isNotEmpty) {
    final last = url[url.length - 1];
    // Parenthèse fermante : gardée si elle en ferme une de l'adresse.
    final extra =
        last == ')' && ')'.allMatches(url).length > '('.allMatches(url).length;
    if (!extra && !_trailing.contains(last)) break;
    url = url.substring(0, url.length - 1);
  }
  if (url.toLowerCase().startsWith('www.')) url = 'https://$url';
  final host = Uri.tryParse(url)?.host ?? '';
  return host.isEmpty || host.toLowerCase() == 'www' ? null : url;
}
