// The conversation screen: each state, the two questions on the way out, and what
// is released when it goes.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:speech_coach/core/models/audio_clip.dart';
import 'package:speech_coach/core/models/enums.dart';
import 'package:speech_coach/core/providers.dart';
import 'package:speech_coach/data/chat/chat_content.dart';
import 'package:speech_coach/data/chat/chat_content_repository.dart';
import 'package:speech_coach/data/chat/chat_providers.dart';
import 'package:speech_coach/data/chat/chat_records.dart';
import 'package:speech_coach/data/chat/chat_repository.dart';
import 'package:speech_coach/data/chat/chat_settings.dart';
import 'package:speech_coach/data/coach/coach_store.dart';
import 'package:speech_coach/engine/chat/analysis/bands.dart'
    show analysisVersion;
import 'package:speech_coach/engine/chat/analysis/metrics.dart'
    show FluencyFlags;
import 'package:speech_coach/engine/chat/analysis/phoneme_events.dart';
import 'package:speech_coach/engine/chat/analysis/speech_patterns.dart';
import 'package:speech_coach/engine/chat/device/device_events.dart';
import 'package:speech_coach/engine/chat/fakes/fake_chat_audio_session.dart';
import 'package:speech_coach/engine/chat/llm/conversation_model.dart';
import 'package:speech_coach/engine/chat/llm/scripted_conversation_model.dart';
import 'package:speech_coach/engine/chat/patterns/turn_pattern_source.dart';
import 'package:speech_coach/ui/chat/chat_routes.dart';
import 'package:speech_coach/ui/chat/chat_session_screen.dart';
import 'package:speech_coach/ui/chat/chat_ui_providers.dart';
import 'package:speech_coach/ui/chat/patterns/pattern_providers.dart';
import 'package:speech_coach/ui/chat/session/device_providers.dart';
import 'package:speech_coach/ui/chat/session/keep_screen_on.dart';
import 'package:speech_coach/ui/chat/session/session_registry.dart';
import 'package:speech_coach/ui/chat/summary/answer_comment_section.dart';
import 'package:speech_coach/ui/theme/app_theme.dart';

import '../../data/chat/chat_samples.dart';
import 'chat_harness.dart';
import 'session/session_fakes.dart';

class _FlakyContent implements ChatContentRepository {
  int calls = 0;

  @override
  Future<ChatContent> load() async {
    if (calls++ == 0) throw const FormatException('bad');
    return chatContent;
  }
}

class _FailingOnce extends InMemoryChatRepository {
  bool _failed = false;

  @override
  Future<int> saveSession(record, turns) async {
    if (!_failed) {
      _failed = true;
      throw StateError('disk full');
    }
    return super.saveSession(record, turns);
  }
}

class _SlowSave extends InMemoryChatRepository {
  final release = Completer<void>();

  @override
  Future<int> saveSession(record, turns) async {
    await release.future;
    return super.saveSession(record, turns);
  }
}

class _CountingSource implements TurnPatternSource {
  int calls = 0;

  /// When set, the analysis waits for it.
  Completer<void>? gate;

  @override
  Future<List<PhonemeEvent>?> eventsFor(
    AudioClip clip, {
    bool Function()? isCancelled,
  }) async {
    calls++;
    await gate?.future;
    return const [PhonemeEvent('ə', 0, 100), PhonemeEvent('m', 100, 160)];
  }
}

class _Rig {
  final recorder = LiveRecorder();
  final voice = GatedVoice();
  final speech = ListTranscriber();
  final partner = StubPartner();
  InMemoryChatRepository history = InMemoryChatRepository();
  final awake = <Object?>[];
  final audio = FakeChatAudioSession();
  DateTime now = DateTime(2026, 12, 6, 9);
  final clips = RecordingClips();
  ChatContentRepository content = InMemoryChatContentRepository(chatContent);
  bool detection = false;
  final source = _CountingSource();
  final store = InMemoryCoachStore();

  Future<void> open(
    WidgetTester tester, {
    String? topicId,
    String title = 'Ship or fix',
    int questions = 3,
    ChatMode mode = ChatMode.scripted,
  }) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      screenChannel,
      (call) async {
        awake.add(call.arguments);
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        screenChannel,
        null,
      ),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          chatContentRepositoryProvider.overrideWithValue(content),
          audioRecorderProvider.overrideWithValue(recorder),
          voiceServiceProvider.overrideWithValue(voice),
          speechTranscriberProvider.overrideWithValue(speech),
          conversationModelProvider.overrideWithValue(partner),
          chatRepositoryProvider.overrideWithValue(history),
          chatStoreProvider.overrideWithValue(store),
          speechPatternDetectionProvider.overrideWithValue(detection),
          turnPatternSourceProvider.overrideWithValue(source),
          chatClipsProvider.overrideWithValue(clips),
          chatAudioSessionProvider.overrideWithValue(audio),
          clockProvider.overrideWithValue(() => now),
        ],
        child: MaterialApp.router(
          theme: AppTheme.light(),
          routerConfig: GoRouter(
            routes: [
              GoRoute(
                path: '/',
                builder: (context, state) => TextButton(
                  onPressed: () => context.push(
                    chatSessionPath,
                    extra: ChatSessionArgs(
                      topicId: topicId,
                      topicTitle: title,
                      persona: Persona.boardMember,
                      questions: questions,
                      mode: mode,
                    ),
                  ),
                  child: const Text('go'),
                ),
              ),
              GoRoute(
                path: chatSessionPath,
                builder: (context, state) =>
                    ChatSessionScreen(args: state.extra! as ChatSessionArgs),
              ),
              GoRoute(
                path: chatSummaryRoute,
                builder: (context, state) =>
                    Text('summary ${state.pathParameters['id']}'),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.tap(find.text('go'));
    await settle(tester);
  }

  /// Frames for transitions and the microphone guard; indicators never settle.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> tap(WidgetTester tester, String label) async {
    await tester.tap(find.text(label));
    await settle(tester);
  }

  /// Stops every open conversation, as Delete all data does.
  Future<void> wipe(WidgetTester tester) async {
    final container = ProviderScope.containerOf(
      tester.element(find.byType(ChatSessionScreen)),
    );
    await tester.runAsync(container.read(chatSessionRegistryProvider).stopAll);
    await settle(tester);
  }

  Future<void> answer(WidgetTester tester) async {
    recorder.hear(1000);
    await tester.pump();
    await tap(tester, "I've finished");
  }
}

Future<void> _lifecycle(
  WidgetTester tester,
  List<AppLifecycleState> states,
) async {
  for (final state in states) {
    tester.binding.handleAppLifecycleStateChanged(state);
  }
  await tester.pump();
}

void main() {
  testWidgets(
    'listening: question, level, text, time left and a way to finish',
    (tester) async {
      final rig = _Rig();
      final topic = chatContent.topics.first;
      await rig.open(tester, topicId: topic.id, title: topic.title);
      expect(find.text(topic.title), findsOneWidget);
      expect(find.text('Question 1 of 3'), findsOneWidget);
      expect(find.text(topic.opener), findsOneWidget);
      expect(find.text('Listening'), findsOneWidget);
      expect(find.text("I've finished"), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      expect(find.textContaining(' left'), findsOneWidget);
      expect(find.text('End'), findsNothing);
      rig.recorder.hear(1000);
      await tester.pump();
      await tester.pump();
      expect(find.text('You said'), findsOneWidget);
      expect(find.text('we should start small'), findsOneWidget);
      expect(rig.awake, [true]);

      await rig.tap(tester, "I've finished");
      expect(find.text(topic.followUps.first), findsOneWidget);
      expect(find.text('Question 2 of 3'), findsOneWidget);
      expect(find.text('End'), findsOneWidget);
    },
  );

  testWidgets('starting a conversation removes old clips', (tester) async {
    final rig = _Rig();
    await rig.open(tester);
    expect(rig.clips.cleared, 1);
  });

  testWidgets('a whole conversation is saved and opens its summary', (
    tester,
  ) async {
    final rig = _Rig();
    await rig.open(tester, title: 'Rust');
    expect(find.textContaining("Let's talk about Rust."), findsOneWidget);
    for (var i = 0; i < 3; i++) {
      await rig.answer(tester);
    }
    expect(find.text('summary 1'), findsOneWidget);
    expect(find.byType(ChatSessionScreen), findsNothing);
    expect(rig.awake, [true, false]);
    expect(rig.speech.unloads, 1);
    final saved = (await rig.history.sessions()).single;
    expect(saved.topicTitle, 'Rust');
    expect(saved.mode, ChatMode.scripted);
    expect(await rig.history.turns(saved.id!), hasLength(7));
    // The summary may write its one-off comment on this conversation, and only on
    // this one.
    final container = ProviderScope.containerOf(
      tester.element(find.text('summary 1')),
    );
    expect(container.read(freshChatSessionsProvider), {saved.id});
  });

  testWidgets('with detection off no sounds are analysed or saved', (
    tester,
  ) async {
    final rig = _Rig();
    await rig.open(tester, questions: 1);
    await rig.answer(tester);
    expect(rig.source.calls, 0);
    expect((await rig.history.sessions()).single.flagsJson, isNull);
  });

  testWidgets('with detection and the notes on, the findings are saved', (
    tester,
  ) async {
    final rig = _Rig()..detection = true;
    await rig.open(tester, questions: 2);
    await rig.answer(tester);
    await rig.answer(tester);
    expect(rig.source.calls, 2);
    final saved = (await rig.history.sessions()).single;
    final flags = decodeFlags(saved.flagsJson)!;
    expect(flags.syllables, 2);
    expect(flags.acousticFillers, isNotNull);
    expect(flags.shown, isFalse);
    expect(saved.analysisVersion, analysisVersion);
  });

  testWidgets('earlier conversations decide whether the card is shown', (
    tester,
  ) async {
    final rig = _Rig()..detection = true;
    final earlier = FluencyFlags(
      syllables: 400,
      soundRepetitionsPer100Syll: 4,
      shown: false,
    );
    await rig.history.saveSession(
      sampleSession(flagsJson: encodeFlags(earlier)),
      sampleTurns,
    );
    await rig.open(tester, questions: 1);
    await rig.answer(tester);
    // This conversation is short, so it cannot show the card whatever came before.
    final newest = (await rig.history.sessions()).first;
    expect(decodeFlags(newest.flagsJson)!.shown, isFalse);
    expect(rig.source.calls, 1);
  });

  testWidgets('with the notes switched off nothing is analysed', (
    tester,
  ) async {
    final rig = _Rig()..detection = true;
    await ChatSettingsRepository(rig.store)
        .save(const ChatSettings(fluencyNotes: false));
    await rig.open(tester, questions: 1);
    await rig.answer(tester);
    expect(rig.source.calls, 0);
    expect((await rig.history.sessions()).single.flagsJson, isNull);
  });

  testWidgets('a conversation that cannot be saved can be tried again', (
    tester,
  ) async {
    final rig = _Rig()..history = _FailingOnce();
    await rig.open(tester, questions: 1);
    await rig.answer(tester);
    expect(find.text("The conversation couldn't be saved"), findsOneWidget);
    await tester.binding.handlePopRoute();
    await rig.settle(tester);
    expect(find.text('Leave without a summary?'), findsOneWidget);
    await rig.tap(tester, 'Keep going');
    await rig.tap(tester, 'Try again');
    expect(find.text('summary 1'), findsOneWidget);
  });

  testWidgets('the partner speaking can be skipped', (tester) async {
    final rig = _Rig()..voice.hold = true;
    await rig.open(tester);
    expect(find.text('Your partner is speaking'), findsOneWidget);
    expect(find.text("I've finished"), findsNothing);
    await rig.tap(tester, 'Skip');
    expect(find.text('Listening'), findsOneWidget);
  });

  testWidgets('the model gets the prepared questions to fall back on', (
    tester,
  ) async {
    final rig = _Rig();
    await rig.open(tester, mode: ChatMode.llm);
    expect(rig.partner.guided, isA<ScriptedConversationModel>());
    final scripted = _Rig();
    await scripted.open(tester);
    expect(scripted.partner.guided, isNull);
  });

  testWidgets('writing down, then thinking', (tester) async {
    final rig = _Rig();
    await rig.open(tester, mode: ChatMode.llm);
    final recognising = rig.speech.gate = Completer<void>();
    final thinking = rig.partner.gate = Completer<void>();
    await rig.answer(tester);
    expect(find.text('Writing down your answer'), findsOneWidget);
    recognising.complete();
    await rig.settle(tester);
    expect(find.text('Thinking'), findsOneWidget);
    thinking.complete();
    await rig.settle(tester);
    expect(find.text('Listening'), findsOneWidget);
  });

  testWidgets('two misses in a row bring a hint', (tester) async {
    final rig = _Rig()..speech.texts = [''];
    await rig.open(tester);
    const hint = 'Tip: hold the phone 20 to 30 cm from your mouth.';
    await rig.answer(tester);
    expect(
      find.text("Sorry, I didn't catch that. Could you say it again?"),
      findsOneWidget,
    );
    expect(find.text(hint), findsNothing);
    await rig.answer(tester);
    expect(find.text(hint), findsOneWidget);
  });

  testWidgets('leaving the app pauses; Resume asks again', (tester) async {
    final rig = _Rig();
    await rig.open(tester);
    await _lifecycle(tester, [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]);
    await _lifecycle(tester, [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]);
    await rig.settle(tester);
    expect(find.text('Paused'), findsOneWidget);
    expect(rig.recorder.isRecording, isFalse);
    await rig.tap(tester, 'Resume');
    expect(find.text('Listening'), findsOneWidget);
    expect(rig.recorder.startCount, 2);
  });

  group('interruptions', () {
    bool resumeEnabled(WidgetTester tester) =>
        tester.widget<FilledButton>(find.byType(FilledButton)).onPressed !=
        null;

    testWidgets('a call: its own card, Resume off until it ends', (
      tester,
    ) async {
      final rig = _Rig();
      await rig.open(tester);
      rig.audio.callOn = true;
      rig.audio.emit(DeviceEvent.callStarted);
      await rig.settle(tester);
      expect(find.text('Paused for a call'), findsOneWidget);
      expect(
        find.textContaining('Nothing is recorded during a call'),
        findsOneWidget,
      );
      expect(find.text('Resume'), findsOneWidget);
      expect(resumeEnabled(tester), isFalse);
      expect(rig.recorder.isRecording, isFalse);
      // The screen no longer needs to stay on.
      expect(rig.awake, [true, false]);

      rig.audio.callOn = false;
      rig.audio.emit(DeviceEvent.callEnded);
      await rig.settle(tester);
      expect(find.text('The call has ended'), findsOneWidget);
      expect(find.text('Listening'), findsNothing);
      expect(resumeEnabled(tester), isTrue);
      await rig.tap(tester, 'Resume');
      expect(find.text('Listening'), findsOneWidget);
      expect(rig.awake, [true, false, true]);
    });

    testWidgets('another app taking the sound', (tester) async {
      final rig = _Rig();
      await rig.open(tester);
      rig.audio.emit(DeviceEvent.focusLost);
      await rig.settle(tester);
      expect(
        find.text('Paused: another app is using the sound'),
        findsOneWidget,
      );
      expect(resumeEnabled(tester), isTrue);
      rig.audio.emit(DeviceEvent.focusGained);
      await rig.settle(tester);
      expect(find.text('Listening'), findsNothing);
      await rig.tap(tester, 'Resume');
      expect(find.text('Listening'), findsOneWidget);
    });

    testWidgets('headphones off, then a new device', (tester) async {
      final rig = _Rig();
      rig.audio.currentRoute = AudioRoute.bluetooth;
      await rig.open(tester);
      rig.audio.emit(const DeviceEvent.route(AudioRoute.builtIn));
      await rig.settle(tester);
      expect(find.text('Paused: headphones disconnected'), findsOneWidget);
      await rig.tap(tester, 'Resume');
      rig.audio.emit(const DeviceEvent.route(AudioRoute.wired));
      await rig.settle(tester);
      expect(find.text('Paused: audio device changed'), findsOneWidget);
    });

    testWidgets('the pause is announced to a screen reader', (tester) async {
      final handle = tester.ensureSemantics();
      final rig = _Rig();
      await rig.open(tester);
      rig.audio.emit(DeviceEvent.focusLost);
      await rig.settle(tester);
      final node = tester.getSemantics(
        find.text('Paused: another app is using the sound'),
      );
      // Title and explanation are read together, as soon as they appear.
      expect(node.label, contains('Paused: another app is using the sound'));
      expect(node.label, contains('Tap Resume'));
      expect(node.flagsCollection.isLiveRegion, isTrue);
      handle.dispose();
    });

    testWidgets('the screen may sleep while paused and is let go of on exit', (
      tester,
    ) async {
      final rig = _Rig();
      await rig.open(tester);
      await _lifecycle(tester, [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
      ]);
      await rig.settle(tester);
      expect(rig.awake, [true, false]);
      await _lifecycle(tester, [
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]);
      await rig.tap(tester, 'Resume');
      expect(rig.awake, [true, false, true]);
      await tester.pageBack();
      await rig.settle(tester);
      await rig.tap(tester, 'Leave');
      expect(rig.awake.last, false);
      expect(rig.audio.held, isFalse);
    });

    testWidgets('a long conversation offers to wrap up, then ends itself', (
      tester,
    ) async {
      final rig = _Rig();
      await rig.open(tester, questions: 8);
      expect(find.text('Wrap up'), findsNothing);
      rig.now = rig.now.add(const Duration(minutes: 16));
      await rig.answer(tester);
      expect(
        find.text(
          "You've been talking for a while. You can end now and see your "
          'summary.',
        ),
        findsOneWidget,
      );
      await rig.tap(tester, 'Wrap up');
      expect(find.text('End and see your summary?'), findsOneWidget);
      await rig.tap(tester, 'Keep going');

      rig.now = rig.now.add(const Duration(minutes: 20));
      await rig.answer(tester);
      expect(find.text('summary 1'), findsOneWidget);
      expect((await rig.history.sessions()).single.mode, ChatMode.scripted);
    });
  });

  group('delete all data while a conversation is open', () {
    testWidgets('stops it, discards the clip and saves nothing', (
      tester,
    ) async {
      final rig = _Rig();
      await rig.open(tester);
      await rig.answer(tester);
      rig.recorder.hear(500);
      await rig.wipe(tester);
      expect(find.text('Conversation closed'), findsOneWidget);
      expect(find.textContaining('Your data was deleted'), findsOneWidget);
      expect(rig.recorder.isRecording, isFalse);
      expect(rig.audio.held, isFalse);
      expect(rig.awake.last, false);
      expect(await rig.history.sessions(), isEmpty);
      // Leaving needs no question: there is nothing to lose.
      await rig.tap(tester, 'Back');
      expect(find.byType(ChatSessionScreen), findsNothing);
      expect(await rig.history.sessions(), isEmpty);
    });

    testWidgets(
      'nothing is saved afterwards, whatever recognition still returns',
      (tester) async {
        final rig = _Rig();
        await rig.open(tester, questions: 1);
        await rig.wipe(tester);
        // Whatever the conversation does next, it keeps nothing.
        rig.speech.texts = ['too late'];
        await rig.settle(tester);
        expect(await rig.history.sessions(), isEmpty);
      },
    );

    testWidgets('waits for a save in progress, so that the deletion has it', (
      tester,
    ) async {
      final rig = _Rig();
      final slow = rig.history = _SlowSave();
      await rig.open(tester, questions: 1);
      await rig.answer(tester);
      expect(find.text('Saving your summary'), findsOneWidget);
      var done = false;
      final container = ProviderScope.containerOf(
        tester.element(find.byType(ChatSessionScreen)),
      );
      final stopped = container
          .read(chatSessionRegistryProvider)
          .stopAll()
          .then((_) => done = true);
      await tester.pump(const Duration(milliseconds: 100));
      expect(done, isFalse);
      slow.release.complete();
      await tester.runAsync(() => stopped);
      await rig.settle(tester);
      expect(done, isTrue);
      expect(await slow.sessions(), hasLength(1));
      // The deleted record's summary is never opened.
      expect(find.text('summary 1'), findsNothing);
      expect(find.text('Conversation closed'), findsOneWidget);
    });
  });

  testWidgets('Back asks before leaving and saves nothing', (tester) async {
    final rig = _Rig();
    await rig.open(tester);
    await tester.pageBack();
    await rig.settle(tester);
    expect(find.text('Leave without a summary?'), findsOneWidget);
    await rig.tap(tester, 'Keep going');
    expect(find.byType(ChatSessionScreen), findsOneWidget);
    expect(find.text('Listening'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await rig.settle(tester);
    await rig.tap(tester, 'Leave');
    expect(find.byType(ChatSessionScreen), findsNothing);
    expect(rig.recorder.isRecording, isFalse);
    expect(await rig.history.sessions(), isEmpty);
  });

  testWidgets('End asks, then finishes with the answers given', (tester) async {
    final rig = _Rig();
    await rig.open(tester);
    await rig.answer(tester);
    await rig.tap(tester, 'End');
    expect(find.text('End and see your summary?'), findsOneWidget);
    await rig.tap(tester, 'Keep going');
    expect(find.text('Listening'), findsOneWidget);
    await rig.tap(tester, 'End');
    await tester.tap(find.widgetWithText(FilledButton, 'End'));
    await rig.settle(tester);
    expect(rig.recorder.isRecording, isFalse);
    expect(find.text('summary 1'), findsOneWidget);
    final saved = (await rig.history.sessions()).single;
    expect(await rig.history.turns(saved.id!), hasLength(2));
  });

  testWidgets('an open question closes if the conversation ends by itself', (
    tester,
  ) async {
    final rig = _Rig();
    await rig.open(tester, questions: 1);
    await tester.pageBack();
    await rig.settle(tester);
    rig.recorder.hear(1000);
    rig.recorder.hear(3500, speech: false);
    await rig.settle(tester);
    expect(find.text('Leave without a summary?'), findsNothing);
    expect(find.text('summary 1'), findsOneWidget);
  });

  testWidgets('speech recognition failing offers Back only', (tester) async {
    final rig = _Rig()..speech.available = false;
    await rig.open(tester);
    expect(find.text("Speech recognition isn't working"), findsOneWidget);
    expect(find.text('End'), findsNothing);
    expect(find.text('Use prepared questions'), findsNothing);
    await rig.tap(tester, 'Back');
    expect(find.byType(ChatSessionScreen), findsNothing);
  });

  testWidgets('speech recognition failing after an answer: Back asks first', (
    tester,
  ) async {
    final rig = _Rig();
    await rig.open(tester);
    await rig.answer(tester);
    rig.speech.failing = true;
    await rig.answer(tester);
    expect(find.text("Speech recognition isn't working"), findsOneWidget);
    expect(find.text('End'), findsNothing);
    await rig.tap(tester, 'Back');
    expect(find.text('Leave without a summary?'), findsOneWidget);
  });

  testWidgets('a refused microphone is explained', (tester) async {
    final rig = _Rig()..recorder.permission = MicPermission.denied;
    await rig.open(tester);
    expect(find.text('The microphone is not allowed'), findsOneWidget);
    expect(find.text('Back'), findsOneWidget);
  });

  testWidgets('a recorder failure is explained', (tester) async {
    final rig = _Rig();
    await rig.recorder.start();
    await rig.open(tester);
    expect(find.text('Something went wrong'), findsOneWidget);
    await rig.recorder.cancel();
  });

  testWidgets('a failing partner offers the prepared questions', (
    tester,
  ) async {
    final rig = _Rig()..partner.failReply = true;
    await rig.open(tester, mode: ChatMode.llm);
    expect(find.text("The conversation partner didn't answer"), findsOneWidget);
    await rig.tap(tester, 'Use prepared questions');
    expect(find.text('Listening'), findsOneWidget);
  });

  testWidgets('content that cannot be read can be tried again', (tester) async {
    final rig = _Rig()..content = _FlakyContent();
    await rig.open(tester);
    expect(find.text("The conversation couldn't be prepared"), findsOneWidget);
    expect(rig.recorder.startCount, 0);
    await rig.tap(tester, 'Try again');
    expect(find.text('Listening'), findsOneWidget);
  });

  testWidgets('getting ready while the content loads', (tester) async {
    final rig = _Rig()..content = _NeverContent();
    await rig.open(tester);
    expect(find.text('Getting ready'), findsOneWidget);
    await tester.pageBack();
    await rig.settle(tester);
    expect(find.byType(ChatSessionScreen), findsNothing);
  });

  test('a phone that cannot keep the screen on is not a problem', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await keepScreenOn(true);
    TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger
        .setMockMethodCallHandler(
          screenChannel,
          (call) async => throw PlatformException(code: 'no'),
        );
    await keepScreenOn(false);
    TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger
        .setMockMethodCallHandler(screenChannel, null);
  });
  group('leaving or deleting while the sounds are still analysed', () {
    testWidgets('Back during the wait still saves the conversation', (
      tester,
    ) async {
      final rig = _Rig()..detection = true;
      rig.source.gate = Completer<void>();
      await rig.open(tester, questions: 1);
      await rig.answer(tester);
      expect(find.text('Saving your summary'), findsOneWidget);
      GoRouter.of(tester.element(find.byType(ChatSessionScreen))).pop();
      await rig.settle(tester);
      expect(find.byType(ChatSessionScreen), findsNothing);
      await tester.pump(const Duration(seconds: 31));
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await rig.settle(tester);
      expect(await rig.history.sessions(), hasLength(1));
      // Saved after the user left: opening it later from History must not write
      // the one-off comment.
      expect(
        ProviderScope.containerOf(tester.element(find.text('go')))
            .read(freshChatSessionsProvider),
        isEmpty,
      );
    });

    testWidgets('a wipe during the wait saves nothing', (tester) async {
      final rig = _Rig()..detection = true;
      rig.source.gate = Completer<void>();
      await rig.open(tester, questions: 1);
      await rig.answer(tester);
      await rig.wipe(tester);
      await tester.pump(const Duration(seconds: 31));
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await rig.settle(tester);
      expect(await rig.history.sessions(), isEmpty);
    });
  });
}

class _NeverContent implements ChatContentRepository {
  @override
  Future<ChatContent> load() => Completer<ChatContent>().future;
}
