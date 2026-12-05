/// Paths of the Dictionary tab, until `AppRoutes.dictionary` is added to the contracts
/// (see docs/contract-requests/dictionary.md).
library;

/// The Dictionary tab. Takes an optional `?day=YYYY-MM-DD` query.
const String dictionaryPath = '/dictionary';

/// The entry page of [word].
String dictionaryWordPath(String word) =>
    '$dictionaryPath/word/${Uri.encodeComponent(word)}';

/// The Dictionary tab showing the words of [day] (used as the notification payload).
String dictionaryDayLink(DateTime day) {
  final month = '${day.month}'.padLeft(2, '0');
  final date = '${day.day}'.padLeft(2, '0');
  return '$dictionaryPath?day=${day.year}-$month-$date';
}

/// The date of a `?day=` value, or null when it is missing or not a real date.
DateTime? parseDay(String? value) {
  final m = RegExp(r'^(\d{4})-(\d\d)-(\d\d)$').firstMatch(value ?? '');
  if (m == null) return null;
  final [year, month, day] = [for (var i = 1; i <= 3; i++) int.parse(m[i]!)];
  final date = DateTime(year, month, day);
  return date.month == month && date.day == day ? date : null;
}
