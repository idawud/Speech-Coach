import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:speech_coach/app.dart';
import 'package:speech_coach/core/contracts/contracts.dart';
import 'package:speech_coach/core/fakes/fakes.dart';
import 'package:speech_coach/core/models/models.dart';
import 'package:speech_coach/ui/chat/patterns/speech_pattern_card.dart';
import 'package:speech_coach/ui/chat/chat_routes.dart';
import 'package:speech_coach/ui/chat/chat_screen.dart';
import 'package:speech_coach/ui/chat/chat_session_screen.dart';
import 'package:speech_coach/ui/chat/summary/chat_summary_screen.dart';
import 'package:speech_coach/data/chat/chat_records.dart';
import 'package:speech_coach/engine/chat/llm/conversation_model.dart';
import 'package:speech_coach/ui/coach/coach_routes.dart';
import 'package:speech_coach/ui/coach/coach_hub_screen.dart';
import 'package:speech_coach/ui/dictionary/dictionary_providers.dart';
import 'package:speech_coach/ui/dictionary/dictionary_routes.dart';
import 'package:speech_coach/ui/dictionary/dictionary_screen.dart';
import 'package:speech_coach/ui/dictionary/word_entry_screen.dart';
import 'package:speech_coach/ui/fix/fix_screen.dart';
import 'package:speech_coach/ui/home/home_screen.dart';
import 'package:speech_coach/ui/onboarding/onboarding_screen.dart';
import 'package:speech_coach/ui/practise/practise_screen.dart';
import 'package:speech_coach/ui/progress/progress_screen.dart';
import 'package:speech_coach/ui/read/read_screen.dart';
import 'package:speech_coach/ui/results/results_screen.dart';
import 'package:speech_coach/ui/settings/licences_screen.dart';
import 'package:speech_coach/ui/settings/settings_screen.dart';
import 'package:speech_coach/ui/shell/app_router.dart';

import '../chat/chat_harness.dart';
import '../dictionary/dictionary_harness.dart';
import 'harness.dart';

class _MockProgress extends Mock implements ProgressRepository {}

void main() {
  Future<GoRouter> pumpApp(WidgetTester tester, Seeded s) async {
    final container = ProviderContainer(
      overrides: [
        ...s.overrides,
        ...dictionaryOverrides(),
        chatContentOverride(),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const CoachApp()),
    );
    await tester.pumpAndSettle();
    return container.read(appRouterProvider);
  }

  testWidgets('bottom navigation switches tabs', (tester) async {
    final s = await seedEmpty();
    await pumpApp(tester, s);
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.byType(NavigationBar), findsOneWidget);
    for (final (tab, type) in [
      ('Practise', PractiseScreen),
      ('Progress', ProgressScreen),
      ('Coach', CoachScreen),
      ('Chat', ChatScreen),
      ('Dictionary', DictionaryScreen),
    ]) {
      await tester.tap(find.text(tab).last);
      await tester.pumpAndSettle();
      expect(find.byType(type), findsOneWidget);
    }
    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    expect(find.text("Start today's passage"), findsOneWidget);
  });

  testWidgets('wide windows use a navigation rail', (tester) async {
    tester.view.physicalSize = const Size(1180, 820);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final s = await seedEmpty();
    await pumpApp(tester, s);
    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    await tester.tap(find.text('Practise'));
    await tester.pumpAndSettle();
    expect(find.byType(PractiseScreen), findsOneWidget);

    await tester.tap(find.text('Coach'));
    await tester.pumpAndSettle();
    expect(find.byType(CoachScreen), findsOneWidget);

    await tester.tap(find.text('Chat').first);
    await tester.pumpAndSettle();
    expect(find.byType(ChatScreen), findsOneWidget);

    await tester.tap(find.text('Dictionary'));
    await tester.pumpAndSettle();
    expect(find.byType(DictionaryScreen), findsOneWidget);
  });

  for (final (width, scale, label) in [
    (320.0, 1.0, 'Define'),
    (320.0, 1.3, 'Define'),
    (360.0, 1.0, 'Dictionary'),
    (390.0, 1.3, 'Define'),
    (430.0, 1.0, 'Dictionary'),
  ]) {
    testWidgets('six tabs fit $width dp at text scale $scale', (tester) async {
      tester.view.physicalSize = Size(width, 700);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final s = await seedEmpty();
      final router = await pumpApp(tester, s);
      router.go(AppRoutes.progress);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final bar = find.byType(NavigationBar);
      expect(
        find.descendant(of: bar, matching: find.byType(NavigationDestination)),
        findsNWidgets(6),
      );
      double height(String text) => tester
          .getSize(find.descendant(of: bar, matching: find.text(text)).first)
          .height;
      // One line: a label broken in two is twice as tall as "Home".
      expect(height(label), height('Home'));
    });
  }

  testWidgets('router.go selects the matching tab index', (tester) async {
    final s = await seedEmpty();
    final router = await pumpApp(tester, s);
    // Branch order = _tabs order: Home 0, Practise 1, Progress 2, Coach 3, Chat 4,
    // Dictionary 5.
    for (final (path, index) in [
      (AppRoutes.home, 0),
      (AppRoutes.practise, 1),
      (AppRoutes.progress, 2),
      (coachPath, 3),
      (chatPath, 4),
      (dictionaryPath, 5),
    ]) {
      router.go(path);
      await tester.pumpAndSettle();
      final bar = tester.widget<NavigationBar>(find.byType(NavigationBar));
      expect(bar.selectedIndex, index, reason: path);
    }
    router.go(coachPath);
    await tester.pumpAndSettle();
    expect(find.byType(CoachScreen), findsOneWidget);
  });

  testWidgets('the Home gear opens Settings above the tabs, with Licences', (
    tester,
  ) async {
    final s = await seedEmpty();
    await pumpApp(tester, s);
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    expect(find.byType(SettingsScreen), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);

    await tester.scrollUntilVisible(
      find.text('Licences'),
      400,
      scrollable: find.byType(Scrollable).first,
    );
    // The last scroll-into-view needs a frame before the row can be tapped.
    await tester.pumpAndSettle();
    await tester.tap(find.text('Licences'));
    await tester.pumpAndSettle();
    expect(find.byType(LicencesScreen), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(SettingsScreen), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.byType(NavigationBar), findsOneWidget);
  });

  testWidgets('deleting all data in Settings returns to first run', (
    tester,
  ) async {
    final s = await seedHistory();
    await pumpApp(tester, s);
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Delete all data'),
      400,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Delete all data'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete everything'));
    await tester.pumpAndSettle();
    expect(find.byType(OnboardingScreen), findsOneWidget);
    expect(find.byType(SettingsScreen), findsNothing);
  });

  testWidgets('dictionary links open a day and a word', (tester) async {
    final s = await seedEmpty();
    final router = await pumpApp(tester, s);
    router.go('/dictionary?day=2026-12-05');
    await tester.pumpAndSettle();
    expect(
      tester.widget<DictionaryScreen>(find.byType(DictionaryScreen)).day,
      DateTime(2026, 12, 5),
    );
    router.go(dictionaryWordPath("can't stop"));
    await tester.pumpAndSettle();
    expect(
      tester.widget<WordEntryScreen>(find.byType(WordEntryScreen)).word,
      "can't stop",
    );
  });

  testWidgets('a tapped notification opens its day', (tester) async {
    final s = await seedEmpty();
    final taps = StreamController<String>();
    addTearDown(taps.close);
    final container = ProviderContainer(
      overrides: [
        ...s.overrides,
        ...dictionaryOverrides(),
        notificationTapsProvider.overrideWith((ref) => taps.stream),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const CoachApp()),
    );
    await tester.pumpAndSettle();
    taps.add(dictionaryDayLink(DateTime(2026, 10, 18)));
    await tester.pumpAndSettle();
    expect(
      tester.widget<DictionaryScreen>(find.byType(DictionaryScreen)).day,
      DateTime(2026, 10, 18),
    );
  });

  testWidgets('first run redirects to onboarding, then Home', (tester) async {
    final s = await seedEmpty(onboardingDone: false);
    final router = await pumpApp(tester, s);
    expect(find.byType(OnboardingScreen), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);

    // Tabs stay gated until onboarding is done.
    router.go(AppRoutes.progress);
    await tester.pumpAndSettle();
    expect(find.byType(OnboardingScreen), findsOneWidget);

    router.go(coachPath);
    await tester.pumpAndSettle();
    expect(find.byType(OnboardingScreen), findsOneWidget);
    expect(find.byType(CoachScreen), findsNothing);

    // Read is not gated (placement uses it).
    unawaited(
      router.push(
        AppRoutes.read,
        extra: ReadArgs(passageId: teaPassage.id, mode: ReadMode.placement),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(ReadScreen), findsOneWidget);
    router.pop();
    await tester.pumpAndSettle();

    await tester.tap(find.text('Get started'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sounds good'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Skip and start at level 1'));
    await tester.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.byType(NavigationBar), findsOneWidget);
  });

  testWidgets('Practise query opens a section', (tester) async {
    final s = await seedHistory();
    final router = await pumpApp(tester, s);
    router.go('${AppRoutes.practise}?tab=review');
    await tester.pumpAndSettle();
    expect(find.text('Thursday'), findsOneWidget);
  });

  testWidgets('full-screen routes open with their arguments', (tester) async {
    final s = await seedEmpty();
    final router = await pumpApp(tester, s);
    unawaited(
      router.push(AppRoutes.read, extra: ReadArgs(passageId: riverPassage.id)),
    );
    await tester.pumpAndSettle();
    expect(find.byType(ReadScreen), findsOneWidget);

    unawaited(
      router.push(
        AppRoutes.results,
        extra: ResultsArgs(result: cannedRiverAttempt),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(ResultsScreen), findsOneWidget);

    unawaited(
      router.push(AppRoutes.fix, extra: FixArgs(result: cannedRiverAttempt)),
    );
    await tester.pumpAndSettle();
    expect(find.byType(FixScreen), findsOneWidget);

    router.go(AppRoutes.onboarding);
    await tester.pumpAndSettle();
    expect(find.byType(OnboardingScreen), findsOneWidget);

    router.go(AppRoutes.licences);
    await tester.pumpAndSettle();
    expect(find.byType(LicencesScreen), findsOneWidget);

    router.go(chatPath);
    await tester.pumpAndSettle();
    unawaited(
      router.push(
        chatSessionPath,
        extra: const ChatSessionArgs(
          topicTitle: 'Build or buy',
          persona: Persona.boardMember,
          questions: 5,
          mode: ChatMode.scripted,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(ChatSessionScreen), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
  });

  testWidgets('a chat summary is full screen and needs a number', (
    tester,
  ) async {
    final s = await seedEmpty();
    final router = await pumpApp(tester, s);
    router.go(chatSummaryPath(7));
    await tester.pumpAndSettle();
    expect(find.byType(ChatSummaryScreen), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    router.go('$chatPath/summary/nine');
    await tester.pumpAndSettle();
    expect(find.byType(MissingArgumentsScreen), findsOneWidget);
  });

  testWidgets('the speech-pattern help page is full screen', (tester) async {
    final s = await seedEmpty();
    final router = await pumpApp(tester, s);
    router.go(chatSpeechHelpPath);
    await tester.pumpAndSettle();
    expect(find.byType(SpeechHelpScreen), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
  });

  testWidgets('routes without arguments show a way back home', (tester) async {
    final s = await seedEmpty();
    final router = await pumpApp(tester, s);
    for (final path in [
      AppRoutes.read,
      AppRoutes.results,
      AppRoutes.fix,
      chatSessionPath,
    ]) {
      router.go(path);
      await tester.pumpAndSettle();
      expect(find.byType(MissingArgumentsScreen), findsOneWidget);
    }
    await tester.tap(find.byType(TextButton));
    await tester.pumpAndSettle();
    expect(find.text("Start today's passage"), findsOneWidget);
  });

  group('onboardingRedirect', () {
    test('gates only the tabs', () async {
      final s = await seedEmpty(onboardingDone: false);
      expect(
        await onboardingRedirect(s.progress, AppRoutes.home),
        AppRoutes.onboarding,
      );
      expect(
        await onboardingRedirect(s.progress, AppRoutes.licences),
        AppRoutes.onboarding,
      );
      expect(
        await onboardingRedirect(s.progress, coachPath),
        AppRoutes.onboarding,
      );
      for (final path in [
        chatPath,
        chatSummaryPath(1),
        AppRoutes.settings,
        dictionaryPath,
        '$dictionaryPath/word/x',
      ]) {
        expect(
          await onboardingRedirect(s.progress, path),
          AppRoutes.onboarding,
        );
      }
      for (final path in [
        AppRoutes.onboarding,
        AppRoutes.read,
        AppRoutes.results,
        AppRoutes.fix,
        chatSessionPath,
      ]) {
        expect(await onboardingRedirect(s.progress, path), isNull);
      }
      await s.progress.saveProfile(const UserProfile(onboardingDone: true));
      expect(await onboardingRedirect(s.progress, AppRoutes.home), isNull);
    });

    test('opens the app if the profile cannot be read', () async {
      final progress = _MockProgress();
      when(progress.profile).thenThrow(StateError('db'));
      expect(await onboardingRedirect(progress, AppRoutes.home), isNull);
    });
  });

  test('ReadArgs needs a word index for sentence and word modes', () {
    expect(
      () => ReadArgs(passageId: 'x', mode: ReadMode.word),
      throwsAssertionError,
    );
    expect(
      const ReadArgs(
        passageId: 'x',
        mode: ReadMode.sentence,
        wordIndex: 3,
      ).wordIndex,
      3,
    );
    expect(FixArgs(result: cannedRiverAttempt).wordIndexes, isNull);
    expect(ResultsArgs(result: cannedRiverAttempt).levelChange, isNull);
  });
}
