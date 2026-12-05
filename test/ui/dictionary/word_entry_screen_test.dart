import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:speech_coach/core/fakes/fakes.dart';
import 'package:speech_coach/core/models/models.dart';
import 'package:speech_coach/core/providers.dart';
import 'package:speech_coach/data/coach/coach_store.dart';
import 'package:speech_coach/data/dictionary/dictionary.dart';
import 'package:speech_coach/data/dictionary/dictionary_repository.dart';
import 'package:speech_coach/data/dictionary/word_of_day_settings.dart';

import '../../data/dictionary/sample_dictionary.dart';
import 'dictionary_harness.dart';

class _BrokenVoice extends FakeVoiceService {
  @override
  Future<void> speak(String text, {double rate = 1.0}) async =>
      throw StateError('no engine');
}

/// Speaks until [finish] is completed.
class _SlowVoice extends FakeVoiceService {
  final finish = Completer<void>();

  @override
  Future<void> speak(String text, {double rate = 1.0}) => finish.future;
}

class _Broken implements DictionaryRepository {
  bool fail = true;

  @override
  Future<Dictionary> load() async =>
      fail ? throw const FormatException('bad') : sampleDictionary();
}

void main() {
  late FakeVoiceService voice;
  late InMemoryCoachStore store;

  setUp(() {
    voice = FakeVoiceService();
    store = InMemoryCoachStore();
  });

  Future<void> pump(
    WidgetTester tester,
    String word, {
    DictionaryRepository? repository,
  }) async {
    tester.view.physicalSize = const Size(600, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      dictionaryApp(
        location: '/dictionary/word/$word',
        overrides: [
          ...dictionaryOverrides(repository: repository, store: store),
          voiceServiceProvider.overrideWithValue(voice),
          contentRepositoryProvider.overrideWithValue(
            FakeContentRepository(
              lexicon: const {
                'bath': [
                  PhonemeSpec(ipa: 'b'),
                  PhonemeSpec(ipa: 'ɑː', stress: 1),
                  PhonemeSpec(ipa: 'θ'),
                ],
              },
            ),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('shows IPA, definitions and examples, and plays them', (
    tester,
  ) async {
    await pump(tester, 'bath');
    expect(find.text('/bˈɑːθ/'), findsOneWidget);
    expect(find.text('noun'), findsOneWidget);
    expect(find.text('1. a soaking and washing in a tub'), findsOneWidget);
    expect(find.text('He has a good bath every morning'), findsOneWidget);
    expect(find.text('From your reading passages'), findsNothing);
    expect(find.textContaining('No British voice'), findsNothing);
    for (final tooltip in ['Play bath', 'Play slowly', 'Play example']) {
      await tester.tap(find.byTooltip(tooltip));
      await tester.pumpAndSettle();
    }
    expect(voice.spoken, [
      ('bath', 1.0),
      ('bath', 0.6),
      ('He has a good bath every morning', 1.0),
    ]);
  });

  testWidgets('groups parts of speech and labels passage examples; no IPA '
      'line when unknown', (tester) async {
    await pump(tester, 'castle');
    expect(find.text('noun'), findsOneWidget);
    expect(find.text('verb'), findsOneWidget);
    expect(find.text('2. move the king in chess'), findsOneWidget);
    expect(find.text('From your reading passages'), findsOneWidget);
    expect(find.textContaining('/'), findsNothing);
  });

  testWidgets('shows both casings of a word under their own headings', (
    tester,
  ) async {
    await pump(
      tester,
      'BATH',
      repository: InMemoryDictionaryRepository(
        dictionaryFrom({
          ...sampleDictionaryJson(),
          'entries': {
            'Bath': [
              {
                'p': 'n',
                'd': 'a city in England',
                'x': ['We went to Bath'],
                's': 'w',
              },
            ],
            'bath': [
              {
                'p': 'n',
                'd': 'a wash in a tub',
                'x': ['Run a bath'],
                's': 'w',
              },
            ],
          },
        }),
      ),
    );
    expect(find.text('bath'), findsOneWidget);
    expect(find.text('Bath'), findsOneWidget);
    expect(find.text('/bˈɑːθ/'), findsNWidgets(2));
    expect(find.text('1. a wash in a tub'), findsOneWidget);
    expect(find.text('1. a city in England'), findsOneWidget);
    await tester.tap(find.byTooltip('Play example').last);
    await tester.pumpAndSettle();
    expect(voice.spoken, [('We went to Bath', 1.0)]);
  });

  testWidgets('a base word shown too has its own IPA and play button', (
    tester,
  ) async {
    await pump(
      tester,
      'castle',
      repository: InMemoryDictionaryRepository(
        dictionaryFrom({
          ...sampleDictionaryJson(),
          'forms': {'castle': 'bath'},
        }),
      ),
    );
    // Only "bath" is in the content lexicon: its IPA must not appear twice.
    expect(find.text('/bˈɑːθ/'), findsOneWidget);
    await tester.tap(find.byTooltip('Play bath'));
    await tester.pumpAndSettle();
    expect(voice.spoken, [('bath', 1.0)]);
  });

  testWidgets('no IPA for a word Britfone lacks, but it still plays', (
    tester,
  ) async {
    await pump(
      tester,
      'bath',
      repository: InMemoryDictionaryRepository(
        dictionaryFrom({
          ...sampleDictionaryJson(),
          'noIpa': ['bath'],
        }),
      ),
    );
    expect(find.textContaining('/'), findsNothing);
    await tester.tap(find.byTooltip('Play bath'));
    await tester.pumpAndSettle();
    expect(voice.spoken, [('bath', 1.0)]);
  });

  testWidgets('numbers every example button', (tester) async {
    await pump(tester, 'ran');
    expect(find.text('run'), findsOneWidget);
    expect(find.byTooltip('Play example'), findsNWidgets(2));
    await tester.tap(find.byTooltip('Play example').last);
    await tester.pumpAndSettle();
    expect(voice.spoken, [('They run every day', 1.0)]);
  });

  testWidgets('says when there is no example', (tester) async {
    await pump(tester, 'child');
    expect(find.text('No example sentence for this word yet.'), findsOneWidget);
  });

  testWidgets('not found: near matches and hear it anyway', (tester) async {
    await pump(tester, 'bith');
    expect(
      find.text("'bith' isn't in the offline dictionary."),
      findsOneWidget,
    );
    await tester.tap(find.byTooltip('Play bith'));
    await tester.pumpAndSettle();
    expect(voice.spoken, [('bith', 1.0)]);
    await tester.tap(find.widgetWithText(ActionChip, 'bath'));
    await tester.pumpAndSettle();
    expect(find.text('1. a soaking and washing in a tub'), findsOneWidget);
    expect(await DictionarySettingsRepository(store).recent(), ['bath']);
  });

  testWidgets('notes a missing British voice and keeps the buttons on', (
    tester,
  ) async {
    voice = FakeVoiceService(britishVoice: false);
    await pump(tester, 'bath');
    expect(
      find.textContaining('No British voice is installed'),
      findsOneWidget,
    );
    await tester.tap(find.byTooltip('Play bath'));
    await tester.pumpAndSettle();
    expect(voice.spoken, hasLength(1));
  });

  testWidgets('the button turns to stop while speaking', (tester) async {
    final slow = _SlowVoice();
    voice = slow;
    await pump(tester, 'bath');
    await tester.tap(find.byTooltip('Play bath'));
    await tester.pump();
    expect(find.byTooltip('Stop'), findsOneWidget);
    await tester.tap(find.byTooltip('Stop'));
    await tester.pump();
    expect(find.byTooltip('Play bath'), findsOneWidget);
    expect(slow.stopCount, 1);
    slow.finish.complete();
  });

  testWidgets('a voice failure returns the button to play', (tester) async {
    voice = _BrokenVoice();
    await pump(tester, 'bath');
    await tester.tap(find.byTooltip('Play bath'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Play bath'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('shows an error with a retry', (tester) async {
    final repository = _Broken();
    await pump(tester, 'bath', repository: repository);
    expect(find.text("The dictionary couldn't be opened"), findsOneWidget);
    repository.fail = false;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('1. a soaking and washing in a tub'), findsOneWidget);
  });
}
