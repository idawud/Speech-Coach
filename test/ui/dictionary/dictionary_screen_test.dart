import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:speech_coach/core/fakes/fakes.dart';
import 'package:speech_coach/core/providers.dart';
import 'package:speech_coach/data/coach/coach_store.dart';
import 'package:speech_coach/data/dictionary/dictionary.dart';
import 'package:speech_coach/data/dictionary/dictionary_repository.dart';
import 'package:speech_coach/data/dictionary/word_of_day.dart';
import 'package:speech_coach/data/dictionary/word_of_day_settings.dart';
import 'package:speech_coach/ui/dictionary/dictionary_screen.dart';
import 'package:speech_coach/ui/dictionary/word_entry_screen.dart';

import '../../data/dictionary/sample_dictionary.dart';
import 'dictionary_harness.dart';

class _Repository implements DictionaryRepository {
  _Repository(this.answer);
  Future<Dictionary> Function() answer;

  @override
  Future<Dictionary> load() => answer();
}

void main() {
  late InMemoryCoachStore store;
  late FakeVoiceService voice;

  setUp(() {
    store = InMemoryCoachStore();
    voice = FakeVoiceService();
  });

  Future<void> pump(
    WidgetTester tester, {
    String location = '/dictionary',
    DictionaryRepository? repository,
    bool settle = true,
  }) async {
    tester.view.physicalSize = const Size(600, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      dictionaryApp(
        location: location,
        overrides: [
          ...dictionaryOverrides(repository: repository, store: store),
          voiceServiceProvider.overrideWithValue(voice),
          contentRepositoryProvider.overrideWithValue(FakeContentRepository()),
          clockProvider.overrideWithValue(dictionaryNow),
        ],
      ),
    );
    settle ? await tester.pumpAndSettle() : await tester.pump();
  }

  List<String> words(DateTime day, [int count = 1]) =>
      wordsOfDay(sampleDictionary().wordOfDayCandidates, day, count);

  testWidgets('shows a loading state while the dictionary opens', (
    tester,
  ) async {
    final gate = Completer<Dictionary>();
    await pump(
      tester,
      repository: _Repository(() => gate.future),
      settle: false,
    );
    expect(find.text('Opening the dictionary…'), findsOneWidget);
  });

  testWidgets('shows an error with a retry', (tester) async {
    final repository = _Repository(
      () async => throw const FormatException('bad'),
    );
    await pump(tester, repository: repository);
    expect(find.text("The dictionary couldn't be opened"), findsOneWidget);
    repository.answer = () async => sampleDictionary();
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('Word of the day'), findsOneWidget);
  });

  testWidgets("empty search shows today's word and no recent words", (
    tester,
  ) async {
    await pump(tester);
    final word = words(dictionaryNow()).single;
    expect(find.text('Word of the day'), findsOneWidget);
    expect(find.text(word), findsOneWidget);
    expect(find.text('Words you look up appear here'), findsOneWidget);
    await tester.tap(find.byTooltip('Play $word'));
    await tester.pumpAndSettle();
    expect(voice.spoken, [(word, 1.0)]);
  });

  testWidgets('suggests words, opens one and remembers it', (tester) async {
    await pump(tester);
    await tester.enterText(find.byType(TextField), 'ch');
    await tester.pumpAndSettle();
    expect(find.text('child'), findsOneWidget);
    expect(find.text('Word of the day'), findsNothing);
    await tester.tap(find.text('child'));
    await tester.pumpAndSettle();
    expect(find.byType(WordEntryScreen), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '');
    await tester.pumpAndSettle();
    expect(find.text('Recent'), findsOneWidget);
    expect(find.widgetWithIcon(ListTile, Icons.history), findsOneWidget);
    await tester.tap(find.widgetWithIcon(ListTile, Icons.history));
    await tester.pumpAndSettle();
    expect(find.byType(WordEntryScreen), findsOneWidget);
  });

  testWidgets('says when no word starts with the text', (tester) async {
    await pump(tester);
    await tester.enterText(find.byType(TextField), 'xq');
    await tester.pumpAndSettle();
    expect(find.text("No words start with 'xq'."), findsOneWidget);
  });

  testWidgets('submitting looks the text up; punctuation alone does not', (
    tester,
  ) async {
    await pump(tester);
    Future<void> submit(String text) async {
      await tester.enterText(find.byType(TextField), text);
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
    }

    await submit('..');
    expect(find.byType(WordEntryScreen), findsNothing);
    await submit('blorft');
    expect(
      find.text("'blorft' isn't in the offline dictionary."),
      findsOneWidget,
    );
    expect(
      await DictionarySettingsRepository(store).recent(),
      isEmpty,
      reason: 'unknown words are not remembered',
    );
    await tester.pageBack();
    await tester.pumpAndSettle();
    await submit('ran');
    expect(find.text('run'), findsOneWidget);
    expect(await DictionarySettingsRepository(store).recent(), ['run']);
  });

  testWidgets('a ?day= link shows that day with the saved count', (
    tester,
  ) async {
    await DictionarySettingsRepository(store)
        .save(const WordOfDaySettings(enabled: true, minutes: 480, count: 3));
    await pump(tester, location: '/dictionary?day=2026-12-03');
    expect(find.text('Words for 3 Dec'), findsOneWidget);
    for (final word in words(DateTime(2026, 12, 3), 3)) {
      expect(find.text(word), findsOneWidget);
    }
    expect(find.text('Get these as a daily notification'), findsNothing);
    await tester.tap(find.text(words(DateTime(2026, 12, 3)).single));
    await tester.pumpAndSettle();
    expect(find.byType(WordEntryScreen), findsOneWidget);
  });

  testWidgets("a ?day= link for today keeps today's heading", (tester) async {
    await pump(tester, location: '/dictionary?day=2026-12-05');
    expect(find.text('Word of the day'), findsOneWidget);
  });

  testWidgets('offers the notification settings while off', (tester) async {
    await pump(tester);
    await tester.tap(find.text('Get these as a daily notification'));
    await tester.pumpAndSettle();
    expect(find.text('settings stub'), findsOneWidget);
    expect(find.byType(DictionaryScreen), findsNothing);

    // Pushed, not switched to: back returns to the Dictionary.
    final context = tester.element(find.text('settings stub'));
    GoRouter.of(context).pop();
    await tester.pumpAndSettle();
    expect(find.byType(DictionaryScreen), findsOneWidget);
  });

  testWidgets('hides the card without any candidates', (tester) async {
    await pump(
      tester,
      repository: InMemoryDictionaryRepository(
        dictionaryFrom({...sampleDictionaryJson(), 'wordOfDay': <Object?>[]}),
      ),
    );
    expect(find.text('Word of the day'), findsNothing);
    expect(find.text('Words you look up appear here'), findsOneWidget);
  });
}
