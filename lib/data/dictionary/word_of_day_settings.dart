import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../coach/coach_store.dart';
import 'word_of_day.dart';

/// Word-of-the-day notification settings.
class WordOfDaySettings {
  /// Creates settings.
  const WordOfDaySettings({
    required this.enabled,
    required this.minutes,
    required this.count,
  });

  /// Reads stored settings; missing or bad values take their default, out-of-range
  /// numbers are clamped.
  factory WordOfDaySettings.fromJson(Map<String, Object?> json) {
    final minutes = json['minutes'], count = json['count'];
    return WordOfDaySettings(
      enabled: json['enabled'] == true,
      minutes: minutes is int
          ? minutes.clamp(0, 24 * 60 - 1)
          : defaults.minutes,
      count: count is int ? count.clamp(1, maxWordsPerDay) : defaults.count,
    );
  }

  /// Off, 08:00, one word.
  static const defaults = WordOfDaySettings(
    enabled: false,
    minutes: 8 * 60,
    count: 1,
  );

  /// Whether the daily notification is on.
  final bool enabled;

  /// Notification time, minutes after local midnight.
  final int minutes;

  /// Words per day, 1 to [maxWordsPerDay].
  final int count;

  /// A copy with the given fields replaced.
  WordOfDaySettings copyWith({bool? enabled, int? minutes, int? count}) =>
      WordOfDaySettings(
        enabled: enabled ?? this.enabled,
        minutes: minutes ?? this.minutes,
        count: count ?? this.count,
      );

  /// For storage.
  Map<String, Object?> toJson() => {
    'enabled': enabled,
    'minutes': minutes,
    'count': count,
  };

  @override
  bool operator ==(Object other) =>
      other is WordOfDaySettings &&
      other.enabled == enabled &&
      other.minutes == minutes &&
      other.count == count;

  @override
  int get hashCode => Object.hash(enabled, minutes, count);

  @override
  String toString() => 'WordOfDaySettings(${toJson()})';
}

/// The dictionary's saved settings and recently looked-up words.
class DictionarySettingsRepository {
  /// Stores in [store].
  DictionarySettingsRepository(this._store);

  /// Store keys.
  static const settingsKey = 'wordOfDay', recentKey = 'recent';

  /// Number of recent words kept.
  static const int maxRecent = 20;

  final CoachStore _store;

  /// The saved settings, or [WordOfDaySettings.defaults].
  Future<WordOfDaySettings> load() async {
    final json = await _store.read(settingsKey);
    return json == null
        ? WordOfDaySettings.defaults
        : WordOfDaySettings.fromJson(json);
  }

  /// Saves [settings].
  Future<void> save(WordOfDaySettings settings) =>
      _store.write(settingsKey, settings.toJson());

  /// Looked-up words, newest first.
  Future<List<String>> recent() async {
    final words = (await _store.read(recentKey))?['words'];
    return words is List ? words.whereType<String>().toList() : const [];
  }

  /// Puts [word] at the front of the recent list.
  Future<void> addRecent(String word) async {
    final words = [
      word,
      ...(await recent()).where((w) => w != word),
    ].take(maxRecent).toList();
    await _store.write(recentKey, {'words': words});
  }
}

/// The dictionary's own store file, so "Reset Coach data" leaves it alone.
final dictionaryStoreProvider = Provider<CoachStore>(
  (ref) => JsonFileCoachStore(fileName: 'dictionary_store.json'),
);

/// Settings and recent words.
final dictionarySettingsRepositoryProvider =
    Provider<DictionarySettingsRepository>(
      (ref) => DictionarySettingsRepository(ref.watch(dictionaryStoreProvider)),
    );
