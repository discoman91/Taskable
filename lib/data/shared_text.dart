import 'urls.dart';

/// Longueurs maximales des champs de la fiche.
const _maxTitle = 1024;
const _maxNotes = 8192;

String _cut(String s, int max) => s.length <= max ? s : s.substring(0, max);

/// Titre et détails d'une tâche créée par un partage : l'objet devient le
/// titre, le corps les détails. Sans objet, la première ligne du texte sert de
/// titre (sauf si c'est une adresse). Null : rien à reprendre.
({String title, String notes})? sharedTask(String? subject, String? text) {
  var title = (subject ?? '').replaceAll(RegExp(r'\s+'), ' ').trim();
  var notes = (text ?? '').replaceAll('\r\n', '\n').trim();
  if (title.isEmpty && notes.isEmpty) return null;
  if (title.isEmpty) {
    final end = notes.indexOf('\n');
    final first = (end < 0 ? notes : notes.substring(0, end)).trim();
    final address = findUrls(first).length == 1 && !first.contains(' ');
    if (!address && first.length <= _maxTitle) {
      title = first;
      notes = end < 0 ? '' : notes.substring(end).trim();
    }
  } else if (notes == title) {
    notes = '';
  }
  return (title: _cut(title, _maxTitle), notes: _cut(notes, _maxNotes));
}
