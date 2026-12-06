// The speech-pattern card, the help page and the Settings switch, with detection
// switched on and off.
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:speech_coach/data/chat/chat_content.dart';
import 'package:speech_coach/data/chat/chat_content_repository.dart';
import 'package:speech_coach/data/chat/chat_settings.dart';
import 'package:speech_coach/engine/chat/analysis/metrics.dart';
import 'package:speech_coach/engine/chat/analysis/speech_patterns.dart';
import 'package:speech_coach/ui/chat/chat_routes.dart';
import 'package:speech_coach/ui/chat/chat_settings_section.dart';
import 'package:speech_coach/ui/chat/patterns/speech_pattern_card.dart';
import 'package:speech_coach/ui/chat/summary/chat_summary_screen.dart';
import 'package:speech_coach/ui/theme/app_theme.dart';

import '../../../data/chat/chat_samples.dart';
import '../chat_harness.dart';

const _metrics = SessionMetrics(
  turns: 1,
  words: 100,
  speakingMs: 40000,
  wpm: 150,
  pausesPerMin: 1,
  longPausesPerMin: 1,
  fillersPer100: 1,
  hedgesPer100: 1,
  repetitionsPer100: 0,
  meanAnswerSec: 45,
  maxRegionWords: 20,
  leadWithPointRate: 0.9,
  exampleRate: 0,
  mattr: 0.7,
  intensifiersPer100: 0,
  talkShare: 0.8,
);

String _flags({bool shown = true, double rate = 3.6}) => encodeFlags(
  FluencyFlags(
    syllables: 420,
    soundRepetitionsPer100Syll: rate,
    acousticFillers: 2,
    shown: shown,
  ),
);

const _cardText =
    'We noticed some repeated sounds (about 4 per 100 syllables). This app '
    "can't diagnose anything and often mis-hears. If you've noticed this "
    'yourself and it bothers you, a speech and language therapist can help.';

/// Words the app must never use about the person (links' own titles, which name
/// organisations, are not part of these texts).
final _banned = RegExp(
  r'stammer|stutter|disorder|diagnosis|you have a|your stammer|condition',
  caseSensitive: false,
);

class _Rig {
  _Rig({this.detection = true});

  final bool detection;
  bool opens = true;
  late final fakes = ChatFakes(detection: detection);
  final opened = <Uri>[];
  late GoRouter router;

  Future<void> summary(
    WidgetTester tester, {
    String? flags,
    ChatSettings? settings,
    ChatContentRepository? content,
  }) async {
    tallView(tester);
    if (settings != null) {
      await ChatSettingsRepository(fakes.store).save(settings);
    }
    await fakes.history.saveSession(
      sampleSession(
        metricsJson: jsonEncode(_metrics.toJson()),
        flagsJson: flags,
        analysisVersion: 2,
      ),
      sampleTurns,
    );
    router = GoRouter(
      initialLocation: chatSummaryPath(1),
      routes: [
        GoRoute(
          path: chatPath,
          builder: (c, s) => const Scaffold(body: Text('chat home')),
        ),
        GoRoute(
          path: chatSummaryRoute,
          builder: (c, s) =>
              ChatSummaryScreen(id: int.parse(s.pathParameters['id']!)),
        ),
        GoRoute(
          path: chatSpeechHelpPath,
          builder: (c, s) => const SpeechHelpScreen(),
        ),
      ],
    );
    await _pump(tester, content: content);
  }

  Future<void> help(
    WidgetTester tester, {
    ChatContentRepository? content,
  }) async {
    tallView(tester);
    router = GoRouter(
      initialLocation: chatSpeechHelpPath,
      routes: [
        GoRoute(
          path: chatSpeechHelpPath,
          builder: (c, s) => const SpeechHelpScreen(),
        ),
      ],
    );
    await _pump(tester, content: content);
  }

  Future<void> _pump(
    WidgetTester tester, {
    ChatContentRepository? content,
  }) async {
    fakes.content = content;
    final overrides = <Override>[
      ...fakes.overrides,
      chatLinkOpenerProvider.overrideWithValue((url) async {
        opened.add(url);
        return opens;
      }),
    ];
    await tester.pumpWidget(
      ProviderScope(
        overrides: overrides,
        child: MaterialApp.router(
          theme: AppTheme.light(),
          routerConfig: router,
        ),
      ),
    );
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }
}

class _Failing implements ChatContentRepository {
  @override
  Future<ChatContent> load() async => throw const FormatException('bad');
}

class _Never implements ChatContentRepository {
  @override
  Future<ChatContent> load() => Completer<ChatContent>().future;
}

Iterable<String> _texts(WidgetTester tester) => [
  for (final t in tester.widgetList<Text>(find.byType(Text)))
    if (t.data != null) t.data!,
  for (final t in tester.widgetList<RichText>(find.byType(RichText)))
    t.text.toPlainText(),
];

void main() {
  group('the card on the summary', () {
    testWidgets('shows the plan\'s wording, the four links and two buttons', (
      tester,
    ) async {
      final rig = _Rig();
      await rig.summary(tester, flags: _flags());
      expect(find.byKey(const Key('speech-pattern-card')), findsOneWidget);
      expect(find.text(_cardText), findsOneWidget);
      expect(find.text('Speech patterns'), findsOneWidget);
      for (final title in [
        'NHS: stammering',
        'STAMMA: get help',
        'ASLTIP: find a therapist',
        'RCSLT: speech and language therapy',
      ]) {
        expect(find.text(title), findsOneWidget);
      }
      expect(find.text('About these notes'), findsOneWidget);
      expect(find.text('Turn these notes off'), findsOneWidget);
      // Nothing opens until it is tapped.
      expect(rig.opened, isEmpty);
    });

    testWidgets('links open only on a tap, and only the approved ones', (
      tester,
    ) async {
      final rig = _Rig();
      await rig.summary(tester, flags: _flags());
      await tester.ensureVisible(find.text('NHS: stammering'));
      await tester.tap(find.text('NHS: stammering'));
      await tester.pump();
      await tester.ensureVisible(
        find.text('RCSLT: speech and language therapy'),
      );
      await tester.tap(find.text('RCSLT: speech and language therapy'));
      await tester.pump();
      expect(rig.opened.map((u) => u.toString()), [
        'https://www.nhs.uk/conditions/stammering/',
        'https://www.rcslt.org/speech-and-language-therapy/',
      ]);
    });

    testWidgets('a link that cannot be opened says so', (tester) async {
      final rig = _Rig()..opens = false;
      await rig.summary(tester, flags: _flags());
      await tester.ensureVisible(find.text('STAMMA: get help'));
      await tester.tap(find.text('STAMMA: get help'));
      await tester.pump();
      expect(
        find.text("Couldn't open the link: https://stamma.org/get-help"),
        findsOneWidget,
      );
    });

    testWidgets('the wording never names a stammer, disorder or diagnosis', (
      tester,
    ) async {
      final rig = _Rig();
      await rig.summary(tester, flags: _flags());
      final card = find.byKey(const Key('speech-pattern-card'));
      final texts = [
        for (final t in tester.widgetList<Text>(
          find.descendant(of: card, matching: find.byType(Text)),
        ))
          if (t.data != null) t.data!,
      ];
      // The links' own titles name the organisations, which is the plan's.
      final mine = texts.where(
        (t) => !t.startsWith('NHS:') && !t.startsWith('STAMMA:'),
      );
      expect(mine, isNotEmpty);
      for (final text in mine) {
        expect(_banned.hasMatch(text), isFalse, reason: text);
      }
    });

    testWidgets('the rate is rounded', (tester) async {
      await _Rig().summary(tester, flags: _flags(rate: 7.4));
      expect(
        find.textContaining('(about 7 per 100 syllables)'),
        findsOneWidget,
      );
    });

    testWidgets('About these notes opens the help page', (tester) async {
      final rig = _Rig();
      await rig.summary(tester, flags: _flags());
      await tester.ensureVisible(find.text('About these notes'));
      await tester.tap(find.text('About these notes'));
      await tester.pumpAndSettle();
      expect(find.byType(SpeechHelpScreen), findsOneWidget);
    });

    testWidgets('Turn these notes off saves the choice and hides the card', (
      tester,
    ) async {
      final rig = _Rig();
      await rig.summary(tester, flags: _flags());
      await tester.ensureVisible(find.text('Turn these notes off'));
      await tester.tap(find.text('Turn these notes off'));
      await tester.pumpAndSettle();
      expect(
        (await ChatSettingsRepository(rig.fakes.store).load()).fluencyNotes,
        isFalse,
      );
      expect(find.byKey(const Key('speech-pattern-card')), findsNothing);
    });

    for (final (name, rig, flags, settings) in [
      ('detection not validated', _Rig(detection: false), _flags(), null),
      (
        'the switch is off',
        _Rig(),
        _flags(),
        const ChatSettings(fluencyNotes: false),
      ),
      ('the findings say not to show it', _Rig(), _flags(shown: false), null),
      ('there are no findings', _Rig(), null, null),
      ('the findings cannot be read', _Rig(), 'garbage', null),
    ]) {
      testWidgets('is hidden when $name', (tester) async {
        await rig.summary(tester, flags: flags, settings: settings);
        expect(find.byKey(const Key('speech-pattern-card')), findsNothing);
        expect(find.text('Speech patterns'), findsNothing);
        expect(find.textContaining('repeated sounds'), findsNothing);
        // The rest of the summary is unchanged.
        expect(find.text('Transcript'), findsOneWidget);
      });
    }
  });

  group('the help page', () {
    testWidgets('says what it is, its limits and the emergency line', (
      tester,
    ) async {
      final rig = _Rig();
      await rig.help(tester);
      expect(find.text('About speech-pattern notes'), findsOneWidget);
      expect(find.textContaining("It can't diagnose anything"), findsOneWidget);
      expect(find.textContaining('stretched sounds'), findsOneWidget);
      expect(
        find.textContaining('each answer is checked on your phone'),
        findsOneWidget,
      );
      expect(find.textContaining('deleted within seconds'), findsOneWidget);
      expect(find.textContaining('After a conversation'), findsNothing);
      expect(find.textContaining('at least 300 syllables'), findsOneWidget);
      expect(find.textContaining("hasn't been checked"), findsOneWidget);
      expect(
        find.text('If your speech changes suddenly, call 999.'),
        findsOneWidget,
      );
      expect(find.textContaining('turn these notes off'), findsOneWidget);
      for (final text in _texts(tester)) {
        expect(
          _banned.hasMatch(
            text.replaceAll(RegExp(r'NHS: \w+|STAMMA: [\w ]+'), ''),
          ),
          isFalse,
          reason: text,
        );
      }
    });

    testWidgets('lists only approved links, opened only on a tap', (
      tester,
    ) async {
      final rig = _Rig();
      await rig.help(tester);
      expect(rig.opened, isEmpty);
      for (final title in [
        'NHS: stammering',
        'STAMMA: get help',
        'ASLTIP: find a therapist',
        'RCSLT: speech and language therapy',
      ]) {
        await tester.ensureVisible(find.text(title));
        await tester.tap(find.text(title));
        await tester.pump();
      }
      expect(rig.opened.map((u) => u.toString()), [
        'https://www.nhs.uk/conditions/stammering/',
        'https://stamma.org/get-help',
        'https://asltip.com/find-a-speech-therapist/',
        'https://www.rcslt.org/speech-and-language-therapy/',
      ]);
      // Only the plan's four organisations: nothing about slurred speech.
      expect(find.textContaining('dysarthria'), findsNothing);
      expect(find.textContaining('slurred'), findsNothing);
    });

    testWidgets('while the links load, and when they cannot', (tester) async {
      final loading = _Rig();
      await loading.help(tester, content: _Never());
      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      expect(
        find.text('If your speech changes suddenly, call 999.'),
        findsOneWidget,
      );

      final failing = _Rig();
      await failing.help(tester, content: _Failing());
      expect(find.byKey(const Key('speech-help-no-links')), findsOneWidget);
      expect(
        find.text('If your speech changes suddenly, call 999.'),
        findsOneWidget,
      );
    });
  });

  group('Settings', () {
    Future<void> settings(WidgetTester tester, ChatFakes fakes) async {
      tallView(tester);
      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (c, s) => const Scaffold(
              body: SingleChildScrollView(child: ChatSettingsSection()),
            ),
          ),
          GoRoute(
            path: chatSpeechHelpPath,
            builder: (c, s) => const SpeechHelpScreen(),
          ),
        ],
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: fakes.overrides,
          child: MaterialApp.router(
            theme: AppTheme.light(),
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('the switch and the help row show once detection is on', (
      tester,
    ) async {
      await settings(tester, ChatFakes());
      expect(find.text('Speech-pattern notes'), findsOneWidget);
      expect(find.byKey(const Key('chat-fluency-notes')), findsOneWidget);
      await tester.tap(find.text('About speech-pattern notes'));
      await tester.pumpAndSettle();
      expect(find.byType(SpeechHelpScreen), findsOneWidget);
    });

    testWidgets('they are hidden while detection is not validated', (
      tester,
    ) async {
      await settings(tester, ChatFakes(detection: false));
      expect(find.byKey(const Key('chat-fluency-notes')), findsNothing);
      expect(find.text('Speech-pattern notes'), findsNothing);
      expect(find.text('About speech-pattern notes'), findsNothing);
    });
  });

  test('the switch and the validation decide together', () {
    const on = ChatSettings();
    const off = ChatSettings(fluencyNotes: false);
    expect(speechNotesOn(validated: true, settings: on), isTrue);
    expect(speechNotesOn(validated: true, settings: off), isFalse);
    expect(speechNotesOn(validated: false, settings: on), isFalse);
    expect(speechPatternCardText(3), contains('about 3 per 100 syllables'));
  });
}
