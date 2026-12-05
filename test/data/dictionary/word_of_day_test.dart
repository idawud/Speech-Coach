import 'package:flutter_test/flutter_test.dart';
import 'package:speech_coach/data/dictionary/word_of_day.dart';

void main() {
  final words = [for (var i = 0; i < 12000; i++) 'w$i'];
  int index(String w) => int.parse(w.substring(1));

  test('no word repeats over 2,000 days at five a day', () {
    final seen = <String>{};
    for (var i = 0; i < 2000; i++) {
      final day = wordsOfDay(words, DateTime(2026, 1, 1 + i), 5);
      expect(day, hasLength(5));
      seen.addAll(day);
    }
    expect(seen, hasLength(10000));
  });

  test('changing the count only uses more or fewer of the day slots', () {
    final date = DateTime(2026, 12, 5);
    final five = wordsOfDay(words, date, 5);
    for (var n = 1; n <= 5; n++) {
      expect(wordsOfDay(words, date, n), five.sublist(0, n));
    }
    final next = wordsOfDay(words, DateTime(2026, 12, 6), 5);
    expect(next.toSet().intersection(five.toSet()), isEmpty);
    expect(wordsOfDay(words, date, 9), hasLength(maxWordsPerDay));
    expect(wordsOfDay(words, date, 0), isEmpty);
  });

  test('the time of day does not matter', () {
    expect(
      wordsOfDay(words, DateTime(2026, 3, 1, 23, 59), 2),
      wordsOfDay(words, DateTime.utc(2026, 3, 1), 2),
    );
  });

  test('dates before the anchor wrap to the end of the list', () {
    expect(wordsOfDay(words, DateTime(2025, 12, 31), 2), ['w11995', 'w11996']);
    expect(wordsOfDay(words, DateTime(2026), 2), ['w0', 'w1']);
  });

  test('clock-change days get consecutive slots', () {
    for (final (month, day) in [(3, 28), (10, 31)]) {
      final firsts = [
        for (var d = day - 1; d <= day + 1; d++)
          index(wordsOfDay(words, DateTime(2027, month, d), 1).single),
      ];
      expect(firsts[1] - firsts[0], 5);
      expect(firsts[2] - firsts[1], 5);
    }
  });

  test('short and empty lists', () {
    expect(wordsOfDay(const [], DateTime(2026), 3), isEmpty);
    expect(wordsOfDay(const ['a', 'b'], DateTime(2026), 5), ['a', 'b']);
  });
}
