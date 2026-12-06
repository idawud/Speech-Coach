// Shared setup for Chat widget tests: the committed content, fakes and a router with
// the chat routes.
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:speech_coach/core/fakes/fakes.dart';
import 'package:speech_coach/core/providers.dart';
import 'package:speech_coach/data/chat/chat_content.dart';
import 'package:speech_coach/data/chat/chat_content_repository.dart';
import 'package:speech_coach/data/chat/chat_providers.dart';
import 'package:speech_coach/data/chat/chat_repository.dart';
import 'package:speech_coach/data/coach/coach_store.dart';
import 'package:speech_coach/engine/chat/chat_clips.dart';
import 'package:speech_coach/engine/chat/fakes/fake_chat_model_store.dart';
import 'package:speech_coach/engine/chat/fakes/fake_conversation_model.dart';
import 'package:speech_coach/engine/chat/fakes/fake_speech_transcriber.dart';
import 'package:speech_coach/engine/chat/models/chat_model_store.dart';
import 'package:speech_coach/ui/chat/chat_routes.dart';
import 'package:speech_coach/ui/chat/chat_screen.dart';
import 'package:speech_coach/ui/chat/chat_ui_providers.dart';
import 'package:speech_coach/ui/chat/patterns/pattern_providers.dart';
import 'package:speech_coach/ui/theme/app_theme.dart';

String _read(String name) =>
    File('assets/content/chat/$name.v1.json').readAsStringSync();

/// The committed content, read from disk.
final ChatContent chatContent = ChatContent.parse(
  topics: _read('topics'),
  tips: _read('tips'),
  resources: _read('resources'),
);

/// Serves [chatContent] without touching the asset bundle.
Override chatContentOverride() => chatContentRepositoryProvider
    .overrideWithValue(InMemoryChatContentRepository(chatContent));

/// A Chat clip folder that only counts how often it was emptied.
class RecordingClips implements ChatClips {
  RecordingClips({this.failing = false});

  final bool failing;
  int cleared = 0;
  int tried = 0;

  @override
  Future<Directory> create() async => Directory.systemTemp;

  @override
  Future<void> clear() async {
    if (failing) throw const FileSystemException('locked');
    cleared++;
  }

  @override
  Future<void> tryClear() async {
    tried++;
    if (!failing) cleared++;
  }
}

/// The fakes behind one test; tweak them before pumping.
class ChatFakes {
  ChatFakes({
    Set<ChatModelKind>? downloaded,
    bool canDownload = true,
    this.support = PartnerSupport.recommended,
    this.detection = true,
  }) : models = FakeChatModelStore(
         downloaded: downloaded ?? ChatModelKind.values.toSet(),
         canDownload: canDownload,
       ) {
    final onPhone = downloaded ?? ChatModelKind.values.toSet();
    speech = FakeSpeechTranscriber(
      available: onPhone.contains(ChatModelKind.asr),
    );
    partner = FakeConversationModel(
      available: onPhone.contains(ChatModelKind.llm),
    );
  }

  final FakeChatModelStore models;
  late final FakeSpeechTranscriber speech;
  late final FakeConversationModel partner;
  final PartnerSupport support;

  /// Whether speech-pattern detection is switched on (the owner's S4 constant).
  final bool detection;

  /// Where the content comes from; the committed content when null.
  ChatContentRepository? content;
  FakeAudioRecorder recorder = FakeAudioRecorder();
  final voice = FakeVoiceService();
  InMemoryChatRepository history = InMemoryChatRepository();
  CoachStore store = InMemoryCoachStore();
  final clips = RecordingClips();
  int sideloadPrepared = 0;

  List<Override> get overrides => [
    if (content case final repository?)
      chatContentRepositoryProvider.overrideWithValue(repository)
    else
      chatContentOverride(),
    chatModelStoreProvider.overrideWithValue(models),
    speechTranscriberProvider.overrideWithValue(speech),
    conversationModelProvider.overrideWithValue(partner),
    partnerSupportProvider.overrideWithValue(support),
    audioRecorderProvider.overrideWithValue(recorder),
    voiceServiceProvider.overrideWithValue(voice),
    chatRepositoryProvider.overrideWithValue(history),
    chatStoreProvider.overrideWithValue(store),
    speechPatternDetectionProvider.overrideWithValue(detection),
    chatRandomProvider.overrideWithValue(Random(1)),
    chatClipsProvider.overrideWithValue(clips),
    chatSideloadPrepareProvider.overrideWithValue(
      () async => sideloadPrepared++,
    ),
  ];
}

/// A tall phone, so the whole chat home is built.
void tallView(WidgetTester tester) {
  tester.view.physicalSize = const Size(420, 2600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

/// The chat home and a session stub that records its arguments in [started].
Widget chatApp({
  required List<Override> overrides,
  List<ChatSessionArgs>? started,
}) {
  final router = GoRouter(
    initialLocation: chatPath,
    routes: [
      GoRoute(path: chatPath, builder: (c, s) => const ChatScreen()),
      GoRoute(
        path: chatSummaryRoute,
        builder: (c, s) =>
            Scaffold(body: Text('summary stub ${s.pathParameters['id']}')),
      ),
      GoRoute(
        path: chatSessionPath,
        builder: (c, s) {
          final args = s.extra! as ChatSessionArgs;
          if (!(started?.contains(args) ?? true)) started!.add(args);
          return const Scaffold(body: Text('session stub'));
        },
      ),
    ],
  );
  return ProviderScope(
    overrides: overrides,
    child: MaterialApp.router(theme: AppTheme.light(), routerConfig: router),
  );
}
