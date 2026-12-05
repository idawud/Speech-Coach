// The summary: priorities with their links, figures with labels, the underlined
// transcript, and the states around them.
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:speech_coach/core/models/enums.dart';
import 'package:speech_coach/data/chat/chat_records.dart';
import 'package:speech_coach/data/chat/chat_repository.dart';
import 'package:speech_coach/engine/chat/analysis/metrics.dart';
import 'package:speech_coach/engine/chat/analysis/priorities.dart';
import 'package:speech_coach/ui/chat/chat_routes.dart';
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
  longPausesPerMin: 3,
  fillersPer100: 9,
  hedgesPer100: 1,
  repetitionsPer100: 0,
  meanAnswerSec: 45,
  maxRegionWords: 20,
  leadWithPointRate: 0.5,
  exampleRate: 0,
  mattr: 0.7,
  intensifiersPer100: 0,
  talkShare: 0.8,
);

final String _json = jsonEncode(_metrics.toJson());

class _FailingOnce extends InMemoryChatRepository {
  bool _failed = false;

  @override
  Future<ChatSessionRecord?> session(int id) async {
    if (!_failed) {
      _failed = true;
      throw StateError('locked');
    }
    return super.session(id);
  }
}

class _Never extends InMemoryChatRepository {
  @override
  Future<ChatSessionRecord?> session(int id) => Completer<Never>().future;
}

class _Rig {
  final fakes = ChatFakes();
  final opened = <Uri>[];
  final started = <ChatSessionArgs>[];
  bool opens = true;
  late GoRouter router;

  Future<void> open(
    WidgetTester tester, {
    String? metrics,
    bool direct = false,
  }) async {
    tallView(tester);
    await fakes.history.saveSession(
      sampleSession(metricsJson: metrics ?? _json),
      sampleTurns,
    );
    router = GoRouter(
      initialLocation: direct ? chatSummaryPath(1) : chatPath,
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
          path: chatSessionPath,
          builder: (c, s) {
            started.add(s.extra! as ChatSessionArgs);
            return const Scaffold(body: Text('session stub'));
          },
        ),
      ],
    );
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
    if (!direct) unawaited(router.push(chatSummaryPath(1)));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }
}

void main() {
  testWidgets('priorities, figures, transcript and the caveat', (tester) async {
    final rig = _Rig();
    await rig.open(tester);
    expect(find.text('Rewrite or refactor'), findsOneWidget);
    expect(find.text('1 Dec 2026'), findsOneWidget);
    // Fillers (work on it) first, then the two that are only "OK".
    final top = priorities(_metrics);
    expect(top, hasLength(3));
    for (final p in top) {
      final tip = chatContent.tip(p.tipId)!;
      expect(find.text(tip.title), findsOneWidget);
      expect(find.text(tip.how), findsOneWidget);
    }
    expect(find.text('9.0 per 100 words'), findsOneWidget);
    expect(find.text('150 words per minute'), findsOneWidget);
    expect(find.text('45 seconds on average'), findsOneWidget);
    expect(find.text('50% of answers'), findsOneWidget);
    expect(find.text('3.0 per minute'), findsOneWidget);
    expect(find.text('Work on it'), findsOneWidget);
    expect(find.text('OK'), findsNWidgets(2));
    expect(find.text('Good'), findsNWidgets(5));
    // Each label comes with an icon of its own shape.
    expect(find.byIcon(Icons.error_outline), findsOneWidget);
    expect(find.byIcon(Icons.change_history), findsNWidgets(2));
    expect(
      find.textContaining('rules of thumb, not a judgement'),
      findsOneWidget,
    );
    expect(find.text('Filler (solid line)'), findsOneWidget);
    expect(find.text('Hedge (dotted line)'), findsOneWidget);
    expect(find.text('Repetition (wavy line)'), findsOneWidget);
    expect(find.text('Would you back it?'), findsOneWidget);
    expect(
      find.textContaining('um I would not', findRichText: true),
      findsOneWidget,
    );
    expect(
      find.text(
        'Counts come from automatic transcription on your phone and can be '
        'wrong.',
      ),
      findsOneWidget,
    );
    // Nothing is opened until tapped.
    expect(rig.opened, isEmpty);
  });

  testWidgets('a link opens on tap, and says when it cannot', (tester) async {
    final rig = _Rig();
    await rig.open(tester);
    final link = find.textContaining('Open www.toastmasters.org').first;
    await tester.ensureVisible(link);
    await tester.tap(link);
    await tester.pumpAndSettle();
    expect(rig.opened.single.host, 'www.toastmasters.org');
    expect(find.textContaining("Couldn't open the link"), findsNothing);
    rig.opens = false;
    await tester.tap(link);
    await tester.pumpAndSettle();
    expect(find.textContaining("Couldn't open the link"), findsOneWidget);
  });

  testWidgets('Practise this topic again starts it with the same partner', (
    tester,
  ) async {
    final rig = _Rig();
    await rig.open(tester);
    await tester.ensureVisible(find.text('Practise this topic again'));
    await tester.tap(find.text('Practise this topic again'));
    await tester.pumpAndSettle();
    expect(find.text('session stub'), findsOneWidget);
    final args = rig.started.first;
    expect(args.topicId, 'sw-rewrite-or-refactor');
    expect(args.persona, sampleSession().persona);
    expect(args.questions, 5);
    expect(args.mode, ChatMode.scripted);
    expect(args.topicBrief, isNotEmpty);
  });

  testWidgets('Practise again goes to the chat home when it cannot start', (
    tester,
  ) async {
    final rig = _Rig()..fakes.recorder.permission = MicPermission.denied;
    await rig.open(tester);
    await tester.ensureVisible(find.text('Practise this topic again'));
    await tester.tap(find.text('Practise this topic again'));
    await tester.pumpAndSettle();
    expect(find.text('chat home'), findsOneWidget);
    expect(rig.started, isEmpty);
  });

  testWidgets('Done goes back, or to the chat home when opened directly', (
    tester,
  ) async {
    for (final direct in [false, true]) {
      final rig = _Rig();
      await tester.pumpWidget(const SizedBox());
      await rig.open(tester, direct: direct);
      await tester.ensureVisible(find.text('Done'));
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      expect(find.text('chat home'), findsOneWidget);
    }
  });

  testWidgets('nothing stands out', (tester) async {
    final rig = _Rig();
    await rig.open(
      tester,
      metrics: jsonEncode(
        _metrics
            .copyWith(
              fillersPer100: 0,
              longPausesPerMin: 0,
              leadWithPointRate: 1,
              speakingMs: 0,
            )
            .toJson(),
      ),
    );
    expect(find.textContaining('Nothing stands out'), findsOneWidget);
    expect(find.text('Not measured'), findsNWidgets(3));
  });

  testWidgets('unreadable figures still show the transcript', (tester) async {
    final rig = _Rig();
    await rig.open(tester, metrics: 'not json');
    expect(
      find.text('There are no figures for this conversation.'),
      findsOneWidget,
    );
    expect(find.text('Figures'), findsNothing);
    expect(find.text('Would you back it?'), findsOneWidget);
  });

  testWidgets('loading', (tester) async {
    final rig = _Rig()..fakes.history = _Never();
    await rig.open(tester);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  testWidgets('a failed read can be tried again', (tester) async {
    final rig = _Rig()..fakes.history = _FailingOnce();
    await rig.open(tester);
    expect(find.text("The summary couldn't be opened"), findsOneWidget);
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('Would you back it?'), findsOneWidget);
  });

  testWidgets('a conversation that is gone', (tester) async {
    final rig = _Rig();
    await rig.open(tester);
    unawaited(rig.router.push(chatSummaryPath(99)));
    await tester.pumpAndSettle();
    expect(find.text("This conversation isn't here any more"), findsOneWidget);
    await tester.tap(find.text('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Would you back it?'), findsOneWidget);
  });
}
