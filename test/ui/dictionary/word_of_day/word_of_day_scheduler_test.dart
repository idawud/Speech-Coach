import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:speech_coach/data/coach/coach_store.dart';
import 'package:speech_coach/data/dictionary/dictionary.dart';
import 'package:speech_coach/data/dictionary/dictionary_repository.dart';
import 'package:speech_coach/data/dictionary/word_of_day.dart';
import 'package:speech_coach/data/dictionary/word_of_day_settings.dart';
import 'package:speech_coach/ui/dictionary/word_of_day/local_notifications_word_of_day_scheduler.dart';
import 'package:speech_coach/ui/dictionary/word_of_day/word_of_day_controller.dart';
import 'package:speech_coach/ui/dictionary/word_of_day/word_of_day_scheduler.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../../../data/dictionary/sample_dictionary.dart';
import 'recording_word_of_day_scheduler.dart';

typedef Booked = ({
  int id,
  tz.TZDateTime at,
  String title,
  String body,
  String bigText,
  String payload,
});

class FakeWordNotifications implements WordNotifications {
  String zone = 'Europe/London';
  bool allow = true;
  bool failInit = false;
  int initCount = 0;

  /// Booked, not yet delivered.
  final Map<int, Booked> booking = {};

  /// Delivered and still in the tray.
  final Map<int, Booked> tray = {};
  final List<int> cancelled = [];

  void deliver(int id) => tray[id] = booking.remove(id)!;

  @override
  Future<Map<int, String?>> pending() async => {
    for (final b in booking.values) b.id: b.payload,
    1: null, // the daily reminder
  };

  @override
  Future<Set<int>> shown() async => tray.keys.toSet();

  @override
  Future<void> initialize() async {
    initCount++;
    if (failInit) throw StateError('init');
  }

  @override
  Future<String> localTimeZone() async => zone;

  @override
  Future<bool> requestPermission() async => allow;

  @override
  Future<void> scheduleOnce({
    required int id,
    required String title,
    required String body,
    required String bigText,
    required String payload,
    required tz.TZDateTime at,
  }) async => booking[id] = (
    id: id,
    at: at,
    title: title,
    body: body,
    bigText: bigText,
    payload: payload,
  );

  @override
  Future<void> cancel(int id) async {
    cancelled.add(id);
    booking.remove(id);
    tray.remove(id); // as on Android and iOS
  }
}

class _GatedRepository implements DictionaryRepository {
  _GatedRepository(this.gate);
  final Future<Dictionary> gate;

  @override
  Future<Dictionary> load() => gate;
}

const _on = WordOfDaySettings(enabled: true, minutes: 8 * 60, count: 1);

void main() {
  setUpAll(tzdata.initializeTimeZones);

  late FakeWordNotifications plugin;
  var now = DateTime.utc(2026, 10, 20, 6); // 07:00 BST
  final dictionary = sampleDictionary();

  LocalNotificationsWordOfDayScheduler make() =>
      LocalNotificationsWordOfDayScheduler(
        notifications: plugin,
        now: () => now,
      );

  setUp(() {
    plugin = FakeWordNotifications();
    now = DateTime.utc(2026, 10, 20, 6);
  });

  List<Booked> booked() =>
      plugin.booking.values.toList()..sort((a, b) => a.id - b.id);

  const idFor = LocalNotificationsWordOfDayScheduler.idFor;
  // 20 October 2026 is day 292 counted from 1 January 2026.
  const today = 2292;

  test('books 28 days from today when the time is still ahead', () async {
    await make().schedule(_on, dictionary);
    final all = booked();
    expect(all.map((b) => b.id), [for (var i = 0; i < 28; i++) today + i]);
    expect(all.first.at.toUtc(), DateTime.utc(2026, 10, 20, 7));
    expect(all.first.payload, '/dictionary?day=2026-10-20&at=0800');
    expect(all.last.payload, '/dictionary?day=2026-11-16&at=0800');
    final word = wordsOfDay(
      dictionary.wordOfDayCandidates,
      DateTime(2026, 10, 20),
      1,
    ).single;
    expect(all.first.title, 'Word of the day: $word');
    expect(all.first.body, dictionary.lookup(word)!.senses.first.definition);
    expect(all.first.bigText, all.first.body);
  });

  test('leaves today out once its time has passed', () async {
    now = DateTime.utc(2026, 10, 20, 7); // exactly 08:00 BST
    await make().schedule(_on, dictionary);
    expect(booked(), hasLength(27));
    expect(booked().first.id, today + 1);
    expect(booked().first.payload, '/dictionary?day=2026-10-21&at=0800');
  });

  test('keeps 08:00 on the wall clock across the end of BST', () async {
    await make().schedule(_on, dictionary);
    final all = booked();
    expect(all.every((b) => b.at.hour == 8 && b.at.minute == 0), isTrue);
    expect(all[4].at.toUtc(), DateTime.utc(2026, 10, 24, 7)); // BST
    expect(all[5].at.toUtc(), DateTime.utc(2026, 10, 25, 8)); // GMT
  });

  test('more words a day change the content and replace the old', () async {
    final s = make();
    await s.schedule(_on, dictionary);
    await s.schedule(_on.copyWith(count: 3, minutes: 21 * 60 + 5), dictionary);
    final all = booked();
    expect(all, hasLength(28));
    final first = all.first;
    expect((first.at.hour, first.at.minute), (21, 5));
    expect(first.title, 'Your 3 words for today');
    final words = wordsOfDay(
      dictionary.wordOfDayCandidates,
      DateTime(2026, 10, 20),
      3,
    );
    expect(first.body, words.join(', '));
    expect(first.bigText.split('\n'), hasLength(3));
    expect(first.bigText, startsWith('${words.first} ('));
    expect(plugin.initCount, 1);
  });

  test('long definitions are cut', () {
    final entry = DictionaryEntry(
      word: 'long',
      senses: [DictionarySense(partOfSpeech: 'a', definition: 'x' * 150)],
    );
    expect(
      LocalNotificationsWordOfDayScheduler.formatBody([entry]),
      '${'x' * 99}…',
    );
    final lines = LocalNotificationsWordOfDayScheduler.formatBigText([
      entry,
      entry,
    ]).split('\n');
    expect(lines.first, hasLength(80));
    expect(lines.first, startsWith('long (adjective): x'));
  });

  test('cancel only touches its own ids, never the reminder', () async {
    final s = make();
    await s.schedule(_on, dictionary);
    plugin.cancelled.clear();
    await s.cancelAll();
    expect(plugin.cancelled, [for (var i = 0; i < 28; i++) today + i]);
    expect(plugin.cancelled, isNot(contains(1)));
    expect(plugin.booking, isEmpty);
  });

  test('ids belong to dates and wrap within their range', () {
    expect(idFor(DateTime(2026)), 2000);
    expect(idFor(DateTime(2026, 10, 20, 23, 59)), today);
    expect(idFor(DateTime(2028, 9, 26)), 2999);
    expect(idFor(DateTime(2028, 9, 27)), 2000);
    expect(idFor(DateTime(2025, 12, 31)), 2999);
  });

  test('re-booking leaves a delivered notification in the tray', () async {
    final s = make();
    await s.schedule(_on, dictionary);
    plugin.deliver(today);
    now = DateTime.utc(2026, 10, 20, 11); // opening the app later
    plugin.cancelled.clear();
    await s.schedule(_on, dictionary);
    expect(plugin.tray.keys, [today]);
    expect(plugin.cancelled, isNot(contains(today)));
    expect(booked().first.id, today + 1);
    expect(booked(), hasLength(27)); // the rest of the 28 days

    // A new time and count rebook what is pending, without a second copy today.
    await s.schedule(_on.copyWith(minutes: 21 * 60, count: 3), dictionary);
    expect(plugin.tray.keys, [today]);
    expect(plugin.booking.keys, isNot(contains(today)));
    expect(booked(), hasLength(27));
    expect(booked().every((b) => b.at.hour == 21), isTrue);
    expect(booked().first.title, 'Your 3 words for today');

    // Switching off cancels what is pending and nothing else.
    await s.schedule(WordOfDaySettings.defaults, dictionary);
    expect(plugin.booking, isEmpty);
    expect(plugin.tray.keys, [today]);
    await s.cancelAll();
    expect(plugin.tray.keys, [today]);
  });

  test(
    "yesterday's unread notification survives and today is booked",
    () async {
      final s = make();
      await s.schedule(_on, dictionary);
      plugin.deliver(today);
      now = DateTime.utc(2026, 10, 21, 6);
      await s.schedule(_on, dictionary);
      expect(plugin.tray.keys, [today]);
      expect(booked().first.id, today + 1);
    },
  );

  test('a late alarm is left to arrive, unless switched off', () async {
    final s = make();
    await s.schedule(_on, dictionary);
    now = DateTime.utc(2026, 10, 20, 7, 5); // 08:05, not yet delivered
    plugin.cancelled.clear();
    await s.schedule(_on, dictionary);
    expect(plugin.cancelled, isNot(contains(today)));
    expect(booked().first.id, today);
    expect(booked().first.payload, '/dictionary?day=2026-10-20&at=0800');
    await s.schedule(WordOfDaySettings.defaults, dictionary);
    expect(plugin.booking, isEmpty);
  });

  test('moving the time to one already past drops today', () async {
    final s = make();
    await s.schedule(_on.copyWith(minutes: 21 * 60), dictionary);
    now = DateTime.utc(2026, 10, 20, 9); // 10:00
    await s.schedule(_on, dictionary);
    expect(booked().first.id, today + 1);
    expect(booked(), hasLength(27));
  });

  test('switched off or without candidates books nothing', () async {
    await make().schedule(WordOfDaySettings.defaults, dictionary);
    expect(plugin.booking, isEmpty);
    expect(plugin.cancelled, isEmpty);
    final empty = dictionaryFrom({
      ...sampleDictionaryJson(),
      'wordOfDay': <Object?>[],
    });
    await make().schedule(_on, empty);
    expect(plugin.booking, isEmpty);
  });

  test('overlapping calls run in order', () async {
    final s = make();
    await Future.wait([s.schedule(_on, dictionary), s.cancelAll()]);
    expect(plugin.booking, isEmpty);
  });

  test('an unknown time zone uses the current offset', () async {
    plugin.zone = 'Nowhere/Atlantis';
    now = DateTime(2026, 7, 1, 7);
    await make().schedule(_on, dictionary);
    expect(booked().first.at.location.name, 'Local');
    expect(booked().first.at.hour, 8);
  });

  test('asks for permission and retries a failed set-up', () async {
    plugin.failInit = true;
    final s = make();
    expect(s.isSupported, isTrue);
    await expectLater(s.requestPermission(), throwsStateError);
    plugin.failInit = false;
    expect(await s.requestPermission(), isTrue);
    plugin.allow = false;
    expect(await s.requestPermission(), isFalse);
    expect(plugin.initCount, 2);
  });

  test('local notifications on phones, nothing elsewhere', () async {
    expect(
      platformWordOfDayScheduler(mobile: true),
      isA<LocalNotificationsWordOfDayScheduler>(),
    );
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final s = container.read(wordOfDaySchedulerProvider);
    expect(s, isA<UnavailableWordOfDayScheduler>());
    expect(s.isSupported, isFalse);
    expect(await s.requestPermission(), isFalse);
    await s.schedule(_on, dictionary);
    await s.cancelAll();
  });

  group('wordOfDayRestoreProvider', () {
    Future<ProviderContainer> containerWith(
      RecordingWordOfDayScheduler scheduler, {
      WordOfDaySettings? saved,
      DictionaryRepository? repository,
    }) async {
      final store = InMemoryCoachStore();
      if (saved != null) {
        await DictionarySettingsRepository(store).save(saved);
      }
      final container = ProviderContainer(
        overrides: [
          wordOfDaySchedulerProvider.overrideWithValue(scheduler),
          dictionaryStoreProvider.overrideWithValue(store),
          dictionaryRepositoryProvider.overrideWithValue(
            repository ?? InMemoryDictionaryRepository(dictionary),
          ),
        ],
      );
      return container;
    }

    Future<RecordingWordOfDayScheduler> restore({
      WordOfDaySettings? saved,
      bool supported = true,
      bool fail = false,
    }) async {
      final scheduler = RecordingWordOfDayScheduler(
        supported: supported,
        fail: fail,
      );
      final container = await containerWith(scheduler, saved: saved);
      addTearDown(container.dispose);
      await container.read(wordOfDayRestoreProvider.future);
      return scheduler;
    }

    test('schedules only when switched on and supported', () async {
      expect((await restore(saved: _on)).scheduled, [_on]);
      expect((await restore()).scheduled, isEmpty);
      expect(
        (await restore(saved: WordOfDaySettings.defaults)).scheduled,
        isEmpty,
      );
      expect((await restore(saved: _on, supported: false)).scheduled, isEmpty);
    });

    test('cancels what is pending when switched off', () async {
      for (final saved in [null, WordOfDaySettings.defaults]) {
        final scheduler = await restore(saved: saved);
        expect(scheduler.cancelCount, 1);
        expect(scheduler.scheduled, isEmpty);
      }
      expect((await restore(supported: false)).cancelCount, 0);
    });

    for (final delete in [false, true]) {
      test('${delete ? 'Delete all' : 'a switch-off'} during a slow restore '
          'is not undone by it', () async {
        final gate = Completer<Dictionary>();
        final scheduler = RecordingWordOfDayScheduler()..booked = true;
        final container = await containerWith(
          scheduler,
          saved: _on,
          repository: _GatedRepository(gate.future),
        );
        addTearDown(container.dispose);
        final done = container.read(wordOfDayRestoreProvider.future);
        await pumpEventQueue();
        final controller = container.read(wordOfDayControllerProvider);
        await (delete ? controller.reset() : controller.switchOff(_on));
        gate.complete(dictionary);
        await done;
        expect(scheduler.scheduled, isEmpty);
        expect(scheduler.booked, isFalse);
        final stored = await container
            .read(dictionarySettingsRepositoryProvider)
            .load();
        expect(stored.enabled, isFalse);
      });
    }

    test('logs a failure instead of throwing', () async {
      final logs = <String?>[];
      final old = debugPrint;
      debugPrint = (m, {wrapWidth}) => logs.add(m);
      addTearDown(() => debugPrint = old);
      await restore(saved: _on, fail: true);
      expect(logs.join(), contains('could not schedule'));
    });

    for (final fail in [true, false]) {
      test('disposed mid-way (load ${fail ? 'fails' : 'succeeds'}) does '
          'nothing', () async {
        final gate = Completer<Dictionary>();
        final scheduler = RecordingWordOfDayScheduler();
        final container = await containerWith(
          scheduler,
          saved: _on,
          repository: _GatedRepository(gate.future),
        );
        final sub = container.listen(wordOfDayRestoreProvider, (_, _) {});
        await pumpEventQueue();
        sub.close();
        container.dispose();
        if (fail) {
          gate.completeError(StateError('gone'));
        } else {
          gate.complete(dictionary);
        }
        await pumpEventQueue();
        expect(scheduler.scheduled, isEmpty);
      });
    }
  });
}
