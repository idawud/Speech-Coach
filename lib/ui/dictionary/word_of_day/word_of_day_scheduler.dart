import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/dictionary/dictionary.dart';
import '../../../data/dictionary/dictionary_repository.dart';
import '../../../data/dictionary/word_of_day_settings.dart';
import 'local_notifications_word_of_day_scheduler.dart';

/// Schedules the word-of-the-day notifications. Everything stays on the device.
abstract interface class WordOfDayScheduler {
  /// Whether this build can show notifications at all.
  bool get isSupported;

  /// Asks for permission to show notifications. True when allowed.
  Future<bool> requestPermission();

  /// Replaces every pending word notification with the coming days' words for
  /// [settings]; only cancels when the feature is off.
  Future<void> schedule(WordOfDaySettings settings, Dictionary dictionary);

  /// Cancels every word notification. The daily reminder is left alone.
  Future<void> cancelAll();
}

/// For platforms without local notifications (desktop, `flutter test` hosts).
class UnavailableWordOfDayScheduler implements WordOfDayScheduler {
  /// Creates the scheduler.
  const UnavailableWordOfDayScheduler();

  @override
  bool get isSupported => false;

  @override
  Future<bool> requestPermission() async => false;

  @override
  Future<void> schedule(
    WordOfDaySettings settings,
    Dictionary dictionary,
  ) async {}

  @override
  Future<void> cancelAll() async {}
}

/// The word-of-the-day scheduler for this platform. Override in tests.
final wordOfDaySchedulerProvider = Provider<WordOfDayScheduler>(
  (ref) => platformWordOfDayScheduler(),
);

/// Tops up the coming notifications once at start-up. Never asks for permission and
/// never throws: a failure only means no new words until the next launch.
final wordOfDayRestoreProvider = FutureProvider<void>((ref) async {
  final scheduler = ref.read(wordOfDaySchedulerProvider);
  if (!scheduler.isSupported) return;
  var disposed = false;
  ref.onDispose(() => disposed = true);
  try {
    final repository = ref.read(dictionarySettingsRepositoryProvider);
    final dictionaries = ref.read(dictionaryRepositoryProvider);
    final settings = await repository.load();
    if (disposed || !settings.enabled) return;
    final dictionary = await dictionaries.load();
    if (disposed) return;
    await scheduler.schedule(settings, dictionary);
  } on Object catch (e) {
    if (disposed) return;
    debugPrint('Word of the day: could not schedule ($e).');
  }
});
