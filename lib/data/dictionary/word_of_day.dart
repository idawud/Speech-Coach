/// Which words belong to which day. Worked out from the date alone, so nothing is
/// stored and the notification and the app always agree.
library;

/// Most words a day can have. Each day owns this many slots of the candidate list.
const int maxWordsPerDay = 5;

final DateTime _anchor = DateTime.utc(2026);

/// The first [count] words of [date] (only its year, month and day are used).
///
/// Days own consecutive blocks of [maxWordsPerDay] candidates, so changing [count]
/// never repeats a word; the list repeats only after it wraps.
List<String> wordsOfDay(List<String> candidates, DateTime date, int count) {
  if (candidates.isEmpty) return const [];
  // UTC calendar dates, so a clock change can't shift the day.
  final day = DateTime.utc(
    date.year,
    date.month,
    date.day,
  ).difference(_anchor).inDays;
  var n = count.clamp(0, maxWordsPerDay);
  if (n > candidates.length) n = candidates.length;
  return [
    for (var j = 0; j < n; j++)
      candidates[(day * maxWordsPerDay + j) % candidates.length],
  ];
}
