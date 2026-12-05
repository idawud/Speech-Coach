import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:speech_coach/data/coach/coach_store.dart';
import 'package:speech_coach/data/dictionary/word_of_day_settings.dart';
import 'package:speech_coach/ui/dictionary/word_of_day/word_of_day_scheduler.dart';
import 'package:speech_coach/ui/dictionary/word_of_day/word_of_day_settings_section.dart';

import '../dictionary_harness.dart';
import 'recording_word_of_day_scheduler.dart';

const _on = WordOfDaySettings(enabled: true, minutes: 480, count: 1);

void main() {
  late InMemoryCoachStore store;
  late RecordingWordOfDayScheduler scheduler;

  setUp(() {
    store = InMemoryCoachStore();
    scheduler = RecordingWordOfDayScheduler();
  });

  Future<void> pump(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...dictionaryOverrides(store: store),
          wordOfDaySchedulerProvider.overrideWithValue(scheduler),
        ],
        child: const MaterialApp(
          home: Scaffold(body: WordOfDaySettingsSection()),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<WordOfDaySettings> saved() =>
      DictionarySettingsRepository(store).load();
  Future<void> save(WordOfDaySettings s) =>
      DictionarySettingsRepository(store).save(s);

  SwitchListTile toggle(WidgetTester tester) =>
      tester.widget<SwitchListTile>(find.byType(SwitchListTile));
  ListTile tile(WidgetTester tester, String title) =>
      tester.widget<ListTile>(find.widgetWithText(ListTile, title));

  Future<void> switchIt(WidgetTester tester) async {
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
  }

  testWidgets('off by default: 08:00, one word, not adjustable', (
    tester,
  ) async {
    await pump(tester);
    expect(toggle(tester).value, isFalse);
    expect(find.text('8:00 AM'), findsOneWidget);
    expect(tile(tester, 'Time').enabled, isFalse);
    expect(tile(tester, 'Words per day').enabled, isFalse);
    expect(find.textContaining('every 4 weeks'), findsOneWidget);
  });

  testWidgets('switching on schedules the defaults and saves them', (
    tester,
  ) async {
    await pump(tester);
    await switchIt(tester);
    expect(scheduler.scheduled, [_on]);
    expect(await saved(), _on);
    expect(toggle(tester).value, isTrue);
    expect(tile(tester, 'Time').enabled, isTrue);
  });

  testWidgets('denied permission leaves it off with a message', (tester) async {
    scheduler.allow = false;
    await pump(tester);
    await switchIt(tester);
    expect(
      find.textContaining('Notifications are off for this app'),
      findsOneWidget,
    );
    expect(scheduler.scheduled, isEmpty);
    expect(await saved(), WordOfDaySettings.defaults);
    expect(toggle(tester).value, isFalse);
  });

  testWidgets('changing the time reschedules', (tester) async {
    await save(_on);
    await pump(tester);
    await tester.tap(find.text('Time'));
    await tester.pumpAndSettle();
    expect(find.text('Word of the day'), findsNWidgets(2)); // picker title
    await tester.tap(find.text('PM'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(scheduler.scheduled, [_on.copyWith(minutes: 20 * 60)]);
    expect((await saved()).minutes, 20 * 60);
    expect(find.text('8:00 PM'), findsOneWidget);

    await tester.tap(find.text('Time'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(scheduler.scheduled, hasLength(1));
  });

  testWidgets('changing the count reschedules', (tester) async {
    await save(_on);
    await pump(tester);
    await tester.tap(find.byType(DropdownButton<int>));
    await tester.pumpAndSettle();
    expect(find.text('6'), findsNothing);
    await tester.tap(find.text('5').last);
    await tester.pumpAndSettle();
    expect(scheduler.scheduled, [_on.copyWith(count: 5)]);
    expect((await saved()).count, 5);
  });

  testWidgets('switching off cancels, even when cancelling fails', (
    tester,
  ) async {
    for (final fail in [false, true]) {
      await save(_on);
      scheduler = RecordingWordOfDayScheduler(fail: fail);
      await tester.pumpWidget(const SizedBox());
      await pump(tester);
      await switchIt(tester);
      expect(scheduler.cancelCount, 1);
      expect((await saved()).enabled, isFalse);
      expect(toggle(tester).value, isFalse);
    }
  });

  testWidgets('a failed permission request or schedule says so', (
    tester,
  ) async {
    scheduler.fail = true;
    await pump(tester);
    await switchIt(tester);
    expect(find.textContaining("couldn't be set"), findsOneWidget);
    expect((await saved()).enabled, isFalse);

    await save(_on);
    scheduler = RecordingWordOfDayScheduler(fail: true);
    await tester.pumpWidget(const SizedBox());
    await pump(tester);
    await tester.tap(find.byType(DropdownButton<int>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('2').last);
    await tester.pumpAndSettle();
    expect(find.textContaining("couldn't be set"), findsOneWidget);
    expect((await saved()).count, 1);
  });

  testWidgets('saves even when the section has gone before scheduling ends', (
    tester,
  ) async {
    final gate = Completer<void>();
    scheduler.gate = gate.future;
    await pump(tester);
    await tester.tap(find.byType(Switch));
    await tester.pump();
    await tester.pumpWidget(const SizedBox()); // scrolled away or left
    gate.complete();
    await tester.pumpAndSettle();
    expect(scheduler.scheduled, [_on]);
    expect(await saved(), _on);
  });

  testWidgets('a part-booked switch-on is cancelled', (tester) async {
    scheduler.failAfterBooking = true;
    await pump(tester);
    await switchIt(tester);
    expect(find.textContaining("couldn't be set"), findsOneWidget);
    expect((await saved()).enabled, isFalse);
    expect(scheduler.booked, isFalse);
  });

  testWidgets('unsupported platforms cannot switch it on', (tester) async {
    scheduler = RecordingWordOfDayScheduler(supported: false);
    await pump(tester);
    expect(find.text('Available on Android and iOS.'), findsOneWidget);
    expect(toggle(tester).onChanged, isNull);
    expect(tile(tester, 'Time').enabled, isFalse);
  });
}
