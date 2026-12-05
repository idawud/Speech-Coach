import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/dictionary/dictionary_repository.dart';
import '../../../data/dictionary/word_of_day_settings.dart';
import 'word_of_day_scheduler.dart';

/// Every change to the word-of-the-day notifications and their settings, one at a
/// time, so that what is booked follows the last thing the user asked for. It holds
/// its collaborators itself, so a change finishes even if the screen that started it
/// has gone.
class WordOfDayController {
  /// Creates the controller.
  WordOfDayController({
    required this._scheduler,
    required this._settings,
    required this._dictionaries,
    required this._store,
  });

  final WordOfDayScheduler _scheduler;
  final DictionarySettingsRepository _settings;
  final DictionaryRepository _dictionaries;
  final Future<void> Function() _store;

  /// Tail of the operation queue.
  Future<void> _queue = Future<void>.value();

  Future<void> _enqueue(Future<void> Function() action) {
    final next = _queue.then((_) => action());
    _queue = next.catchError((Object _) {});
    return next;
  }

  /// Books [settings] and then saves them. On failure nothing is saved, and if the
  /// saved setting is off whatever was part-booked is cancelled.
  Future<void> apply(WordOfDaySettings settings) => _enqueue(() async {
    try {
      await _scheduler.schedule(settings, await _dictionaries.load());
      await _settings.save(settings);
    } on Object {
      try {
        if (!(await _settings.load()).enabled) await _scheduler.cancelAll();
      } on Object {
        // The next start cancels again.
      }
      rethrow;
    }
  });

  /// Saves [settings] as off, then cancels what is pending.
  Future<void> switchOff(WordOfDaySettings settings) => _enqueue(() async {
    await _settings.save(settings.copyWith(enabled: false));
    try {
      await _scheduler.cancelAll();
    } on Exception {
      // Nothing to cancel on this device, or the next start cancels again.
    }
  });

  /// For "Delete all data": cancels what is pending and clears the saved settings
  /// and recent words.
  Future<void> reset() => _enqueue(() async {
    try {
      await _scheduler.cancelAll();
    } on Exception {
      // Stale words matter less than deleting the data.
    }
    await _store();
  });

  /// Start-up: tops up the coming days when on, cancels what is pending when off.
  /// [stopped] says the caller has gone, in which case nothing more is done.
  Future<void> restore({required bool Function() stopped}) async {
    if ((await _settings.load()).enabled) {
      // Read outside the queue: it is slow and must not hold up the user.
      final dictionary = await _dictionaries.load();
      if (stopped()) return;
      await _enqueue(() async {
        // The setting may have changed while the dictionary was loading.
        final now = await _settings.load();
        if (stopped()) return;
        await (now.enabled
            ? _scheduler.schedule(now, dictionary)
            : _scheduler.cancelAll());
      });
    } else {
      await _enqueue(() async {
        final now = await _settings.load();
        if (stopped() || now.enabled) return;
        await _scheduler.cancelAll();
      });
    }
  }
}

/// The one controller of the app.
final wordOfDayControllerProvider = Provider<WordOfDayController>((ref) {
  final store = ref.watch(dictionaryStoreProvider);
  return WordOfDayController(
    scheduler: ref.watch(wordOfDaySchedulerProvider),
    settings: ref.watch(dictionarySettingsRepositoryProvider),
    dictionaries: ref.watch(dictionaryRepositoryProvider),
    store: store.clear,
  );
});
