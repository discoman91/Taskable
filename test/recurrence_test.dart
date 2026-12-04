import 'package:flutter_test/flutter_test.dart';
import 'package:taskable/data/database.dart';
import 'package:taskable/data/recurrence.dart';

void main() {
  test('mensuel : le jour voulu est ramené à la fin du mois', () {
    final next = nextOccurrence(
      DateTime(2027, 1, 31),
      repeat: Repeat.monthly,
      days: 31,
    );
    expect(next, DateTime(2027, 2, 28));
    expect(
      nextOccurrence(next!, repeat: Repeat.monthly, days: 31),
      DateTime(2027, 3, 31),
    );
  });

  test('hebdomadaire : jour coché suivant puis semaine suivante', () {
    // Lundi et jeudi ; le 7 décembre 2026 est un lundi.
    const days = 0x09;
    final thursday = nextOccurrence(
      DateTime(2026, 12, 7, 9),
      repeat: Repeat.weekly,
      days: days,
    );
    expect(thursday, DateTime(2026, 12, 10, 9));
    expect(
      nextOccurrence(thursday!, repeat: Repeat.weekly, days: days),
      DateTime(2026, 12, 14, 9),
    );
  });
}
