import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../data/dictionary/dictionary.dart';
import '../../data/dictionary/dictionary_repository.dart';
import '../../data/dictionary/word_of_day.dart';
import '../../data/dictionary/word_of_day_settings.dart';
import '../fix/sound_marks.dart';
import '../settings/local_notifications_init.dart';
import 'word_of_day/word_of_day_scheduler.dart';

/// The dictionary, loaded on first use and then kept in memory.
final dictionaryProvider = FutureProvider<Dictionary>(
  (ref) => ref.watch(dictionaryRepositoryProvider).load(),
  retry: _noRetry,
);

// A load error is shown with a "Try again" button instead of retried silently.
Duration? _noRetry(int retryCount, Object error) => null;

/// What the entry page shows for one query.
class WordLookup {
  /// Creates a result.
  const WordLookup({
    required this.query,
    this.entries = const [],
    this.ipa = const {},
    this.nearMatches = const [],
  });

  /// The text looked up.
  final String query;

  /// The dictionary entries, best first; empty when not found. More than one when
  /// words differ only in capitals ("march", "March").
  final List<DictionaryEntry> entries;

  /// British pronunciation between slashes, by lower-case headword, for the entries
  /// with [DictionaryEntry.hasPronunciation].
  final Map<String, String> ipa;

  /// Similar headwords, when not found.
  final List<String> nearMatches;
}

/// Looks a word up in the dictionary and gets its British IPA from Britfone.
final wordLookupProvider = FutureProvider.autoDispose
    .family<WordLookup, String>((ref, query) async {
      final content = ref.watch(contentRepositoryProvider);
      final dictionary = await ref.watch(dictionaryProvider.future);
      final entries = dictionary.lookupAll(query);
      final ipa = <String, String>{};
      // Only words Britfone has: for others the lookup would guess from a stem.
      for (final entry in entries.where((e) => e.hasPronunciation)) {
        final word = entry.word.toLowerCase();
        if (ipa.containsKey(word)) continue;
        try {
          final words = await content.lookup(entry.word);
          if (words.length == 1 && words.single.scorable) {
            ipa[word] = expectedIpa(words.single);
          }
        } on Object catch (e) {
          debugPrint('Dictionary: no pronunciation ($e).');
        }
      }
      return WordLookup(
        query: query,
        entries: entries,
        ipa: ipa,
        nearMatches: entries.isEmpty ? dictionary.nearMatches(query) : const [],
      );
    }, retry: _noRetry);

/// The saved word-of-the-day settings.
final wordOfDaySettingsProvider = FutureProvider.autoDispose<WordOfDaySettings>(
  (ref) => ref.watch(dictionarySettingsRepositoryProvider).load(),
  retry: _noRetry,
);

/// The words of a day (only its date is used), as many as the saved count.
final wordsOfDayProvider = FutureProvider.autoDispose
    .family<List<DictionaryEntry>, DateTime>((ref, day) async {
      final settings = ref.watch(wordOfDaySettingsProvider.future);
      final dictionary = await ref.watch(dictionaryProvider.future);
      final words = wordsOfDay(
        dictionary.wordOfDayCandidates,
        day,
        (await settings).count,
      );
      return [for (final word in words) ?dictionary.lookup(word)];
    }, retry: _noRetry);

/// Recently looked-up words, newest first.
final recentWordsProvider = FutureProvider.autoDispose<List<String>>(
  (ref) => ref.watch(dictionarySettingsRepositoryProvider).recent(),
  retry: _noRetry,
);

/// App paths from tapped notifications: first the one that started the app, if any,
/// then taps while it runs. Nothing on platforms without notifications.
final notificationTapsProvider = StreamProvider<String>((ref) async* {
  if (!ref.watch(wordOfDaySchedulerProvider).isSupported) return;
  try {
    final plugin = FlutterLocalNotificationsPlugin();
    await ensureNotificationsInitialized(plugin);
    final launch = await launchPayload(plugin);
    if (launch != null) yield launch;
  } on Object catch (e) {
    debugPrint('Notifications: taps are not available ($e).');
    return;
  }
  yield* notificationTaps;
}, retry: _noRetry);
