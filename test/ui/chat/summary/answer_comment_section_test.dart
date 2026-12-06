// The "AI opinion" on the summary: when it appears, and every way it stays away.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:speech_coach/data/chat/chat_records.dart';
import 'package:speech_coach/data/chat/chat_settings.dart';
import 'package:speech_coach/engine/chat/llm/answer_comment.dart';
import 'package:speech_coach/ui/chat/chat_routes.dart';
import 'package:speech_coach/ui/chat/session/session_registry.dart';
import 'package:speech_coach/ui/chat/summary/answer_comment_section.dart';
import 'package:speech_coach/ui/chat/summary/chat_summary_screen.dart';
import 'package:speech_coach/ui/theme/app_theme.dart';

import '../../../data/chat/chat_samples.dart';
import '../chat_harness.dart';

class _Rig {
  final fakes = ChatFakes();
  late ProviderContainer container;

  Future<void> open(
    WidgetTester tester, {
    ChatMode mode = ChatMode.llm,
    bool fresh = true,
    ChatSettings? settings,
  }) async {
    tallView(tester);
    await fakes.history.saveSession(
      sampleSession(metricsJson: '{}').copyWith(mode: mode),
      sampleTurns,
    );
    // The comment is off by default; most tests turn it on.
    await ChatSettingsRepository(fakes.store)
        .save(settings ?? const ChatSettings(contentComment: true));
    final router = GoRouter(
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
      ],
    );
    final app = ProviderScope(
      overrides: fakes.overrides,
      child: Consumer(
        builder: (context, ref, _) {
          container = ProviderScope.containerOf(context);
          if (fresh) ref.read(freshChatSessionsProvider).add(1);
          return MaterialApp.router(
            theme: AppTheme.light(),
            routerConfig: router,
          );
        },
      ),
    );
    await tester.pumpWidget(app);
  }

  Future<void> settle(WidgetTester tester, [int ms = 1000]) async {
    for (var i = 0; i < ms ~/ 100; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }
}

void main() {
  testWidgets('shows the labelled comment with two points, once', (
    tester,
  ) async {
    final rig = _Rig();
    await rig.open(tester);
    await rig.settle(tester);
    expect(find.text(answerCommentLabel), findsOneWidget);
    expect(
      find.textContaining('1. You gave a clear first step.'),
      findsOneWidget,
    );
    expect(find.textContaining('2. The cost trade-off'), findsOneWidget);
    expect(find.textContaining('shown once and is not saved'), findsOneWidget);
    // The comment was made from the transcript.
    expect(rig.fakes.partner.commented, hasLength(1));
    // The model is let go of when done.
    expect(rig.fakes.partner.loaded, isFalse);
    // The summary did not wait for it, and its first build shows the rest.
    expect(find.text('Transcript'), findsOneWidget);
  });

  testWidgets('a slow comment can be skipped and leaves nothing', (
    tester,
  ) async {
    final rig = _Rig();
    rig.fakes.partner.commentDelay = const Duration(seconds: 15);
    await rig.open(tester);
    await rig.settle(tester);
    expect(find.text(answerCommentLabel), findsOneWidget);
    expect(find.text('Skip'), findsOneWidget);
    expect(find.text('Transcript'), findsOneWidget);
    await tester.tap(find.text('Skip'));
    await rig.settle(tester);
    expect(find.text(answerCommentLabel), findsNothing);
    expect(find.text('Skip'), findsNothing);
    expect(rig.fakes.partner.commentsCancelled, 1);
    await tester.pump(const Duration(seconds: 30));
  });

  testWidgets('gives up quietly after 20 seconds', (tester) async {
    final rig = _Rig();
    rig.fakes.partner.commentDelay = const Duration(minutes: 5);
    await rig.open(tester);
    await rig.settle(tester);
    expect(find.text('Skip'), findsOneWidget);
    await tester.pump(answerCommentBudget + const Duration(seconds: 1));
    await rig.settle(tester);
    expect(find.text(answerCommentLabel), findsNothing);
    expect(rig.fakes.partner.commentsCancelled, 1);
  });

  testWidgets('nothing when the checks fail or the model writes nothing', (
    tester,
  ) async {
    final rig = _Rig();
    rig.fakes.partner.comment = null;
    await rig.open(tester);
    await rig.settle(tester);
    expect(find.text(answerCommentLabel), findsNothing);
  });

  testWidgets('never in guided mode', (tester) async {
    final rig = _Rig();
    await rig.open(tester, mode: ChatMode.scripted);
    await rig.settle(tester);
    expect(find.text(answerCommentLabel), findsNothing);
    expect(rig.fakes.partner.commented, isEmpty);
    expect(rig.fakes.partner.loaded, isFalse);
  });

  testWidgets('not when the summary is opened again later', (tester) async {
    final rig = _Rig();
    await rig.open(tester, fresh: false);
    await rig.settle(tester);
    expect(find.text(answerCommentLabel), findsNothing);
    expect(rig.fakes.partner.commented, isEmpty);
  });

  testWidgets('not when the switch is off, and the model is not touched', (
    tester,
  ) async {
    final rig = _Rig();
    await rig.open(tester, settings: const ChatSettings(contentComment: false));
    await rig.settle(tester);
    expect(find.text(answerCommentLabel), findsNothing);
    expect(rig.fakes.partner.commented, isEmpty);
    expect(rig.fakes.partner.loaded, isFalse);
    // A model the closing conversation left loaded is let go of, once.
    expect(rig.fakes.partner.unloads, 1);
    // Taken even so: it is shown once or never.
    expect(rig.container.read(freshChatSessionsProvider), isEmpty);
  });

  testWidgets('nothing flashes while it is decided not to write one', (
    tester,
  ) async {
    for (final off in [true, false]) {
      final rig = _Rig();
      if (!off) rig.fakes.partner.available = false;
      await rig.open(
        tester,
        settings: off ? const ChatSettings(contentComment: false) : null,
      );
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.text('Skip'), findsNothing);
        expect(find.byType(CircularProgressIndicator), findsNothing);
        expect(find.text(answerCommentLabel), findsNothing);
      }
      expect(rig.fakes.partner.unloads, 1);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('the card is a live region, above the transcript', (
    tester,
  ) async {
    final rig = _Rig();
    await rig.open(tester);
    await rig.settle(tester);
    final live = find.ancestor(
      of: find.text(answerCommentLabel),
      matching: find.byWidgetPredicate(
        (w) => w is Semantics && w.properties.liveRegion == true,
      ),
    );
    expect(live, findsOneWidget);
    expect(
      tester.getTopLeft(find.text(answerCommentLabel)).dy,
      lessThan(tester.getTopLeft(find.text('Transcript')).dy),
    );
  });

  testWidgets('not when the model is no longer on the phone', (tester) async {
    final rig = _Rig();
    rig.fakes.partner.available = false;
    await rig.open(tester);
    await rig.settle(tester);
    expect(find.text(answerCommentLabel), findsNothing);
    expect(rig.fakes.partner.commented, isEmpty);
  });

  testWidgets('leaving the summary cancels it', (tester) async {
    final rig = _Rig();
    rig.fakes.partner.commentDelay = const Duration(seconds: 15);
    await rig.open(tester);
    await rig.settle(tester);
    expect(find.text('Skip'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    expect(rig.fakes.partner.commentsCancelled, 1);
    await tester.pump(const Duration(seconds: 30));
    expect(rig.fakes.partner.loaded, isFalse);
  });

  testWidgets('deleting all data stops it and removes it', (tester) async {
    final rig = _Rig();
    await rig.open(tester);
    await rig.settle(tester, 300);
    expect(find.text(answerCommentLabel), findsOneWidget);
    // Comment on screen (the fake is instant); stop everything as Delete all does.
    await tester.runAsync(
      () => rig.container.read(chatSessionRegistryProvider).stopAll(),
    );
    await rig.settle(tester);
    expect(find.text(answerCommentLabel), findsNothing);
    expect(find.textContaining('clear first step'), findsNothing);
    expect(rig.fakes.partner.loaded, isFalse);
  });
}
