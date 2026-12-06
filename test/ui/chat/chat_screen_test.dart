// Every state of the chat home.
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:speech_coach/core/fakes/fakes.dart';
import 'package:speech_coach/core/models/models.dart';
import 'package:speech_coach/data/chat/chat_content.dart';
import 'package:speech_coach/data/chat/chat_content_repository.dart';
import 'package:speech_coach/data/chat/chat_providers.dart';
import 'package:speech_coach/data/chat/chat_records.dart';
import 'package:speech_coach/data/chat/chat_settings.dart';
import 'package:speech_coach/data/coach/coach_store.dart';
import 'package:speech_coach/engine/chat/analysis/metrics_calculator.dart';
import 'package:speech_coach/engine/chat/fakes/fake_chat_model_store.dart';
import 'package:speech_coach/engine/chat/llm/conversation_model.dart';
import 'package:speech_coach/engine/chat/models/chat_model_store.dart';
import 'package:speech_coach/ui/chat/chat_history_list.dart';
import 'package:speech_coach/ui/chat/chat_model_card.dart';
import 'package:speech_coach/ui/chat/chat_routes.dart';
import 'package:speech_coach/ui/chat/chat_screen.dart';
import 'package:speech_coach/ui/chat/chat_ui_providers.dart';

import '../../data/chat/chat_samples.dart';
import '../../engine/chat/analysis/turns.dart';
import 'chat_harness.dart';

class _BrokenRecorder extends FakeAudioRecorder {
  @override
  Future<MicPermission> checkPermission() =>
      Future.error(Exception('plug-in failed'));
}

class _SlowRecorder extends FakeAudioRecorder {
  int checks = 0;

  @override
  Future<MicPermission> checkPermission() async {
    checks++;
    await Future<void>.delayed(const Duration(seconds: 1));
    return super.checkPermission();
  }
}

class _SlowStore extends InMemoryCoachStore {
  @override
  Future<void> write(String key, Map<String, Object?> value) async {
    await Future<void>.delayed(const Duration(milliseconds: 100));
    await super.write(key, value);
  }
}

class _FullStore extends InMemoryCoachStore {
  @override
  Future<void> write(String key, Map<String, Object?> value) =>
      Future.error(Exception('disk full'));
}

class _BrokenModels extends FakeChatModelStore {
  _BrokenModels(Set<ChatModelKind> downloaded) : super(downloaded: downloaded);

  @override
  Future<void> download(ChatModelKind kind, {bool requireWifi = true}) =>
      Future.error(Exception('socket closed'));

  @override
  Future<void> delete(ChatModelKind kind) =>
      Future.error(Exception('file in use'));
}

/// The model finishes just after its state is first read.
class _ChangesOnRead extends FakeChatModelStore {
  bool _done = false;

  @override
  ChatModelStatus status(ChatModelKind kind) {
    final now = super.status(kind);
    if (!_done) {
      _done = true;
      emit(kind, ChatDownloadState.downloaded);
    }
    return now;
  }
}

class _Content implements ChatContentRepository {
  _Content(this.answer);

  Future<ChatContent> Function() answer;

  @override
  Future<ChatContent> load() => answer();
}

Finder get _start => find.widgetWithText(FilledButton, 'Start');

bool _startEnabled(WidgetTester tester) =>
    tester.widget<FilledButton>(_start).onPressed != null;

Finder _downloadButtons() =>
    find.widgetWithText(FilledButton, 'Download over Wi-Fi (160 MB)');

void main() {
  late List<ChatSessionArgs> started;

  setUp(() => started = []);

  Future<void> pump(WidgetTester tester, ChatFakes fakes) async {
    tallView(tester);
    await tester.pumpWidget(
      chatApp(overrides: fakes.overrides, started: started),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  testWidgets('loading, then an error with a retry', (tester) async {
    tallView(tester);
    final load = Completer<ChatContent>();
    final repository = _Content(() => load.future);
    final fakes = ChatFakes();
    await tester.pumpWidget(
      chatApp(
        overrides: [
          ...fakes.overrides.skip(1),
          chatContentRepositoryProvider.overrideWithValue(repository),
        ],
      ),
    );
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    load.completeError(StateError('unreadable'));
    await tester.pumpAndSettle();
    expect(find.text("The topics couldn't be opened"), findsOneWidget);

    repository.answer = () async => chatContent;
    await tap(tester, find.text('Try again'));
    expect(_start, findsOneWidget);
  });

  testWidgets('ready: both models, guided choices and an empty history', (
    tester,
  ) async {
    await pump(tester, ChatFakes());
    expect(find.text('Speech recognition model'), findsOneWidget);
    expect(find.text('On this phone (160 MB)'), findsOneWidget);
    expect(find.text('Conversation partner (optional)'), findsOneWidget);
    expect(find.text('Recommended for this phone.'), findsOneWidget);
    expect(find.text('Mode: conversation partner'), findsOneWidget);
    for (final label in [
      'Software engineering',
      'AI',
      'Engineering & STEM',
      'Surprise me',
      'My topic',
      'Board member',
      'Hiring manager',
      'Curious colleague',
    ]) {
      expect(find.widgetWithText(ChoiceChip, label), findsOneWidget);
    }
    expect(
      tester
          .widget<SegmentedButton<int>>(find.byType(SegmentedButton<int>))
          .selected,
      {5},
    );
    expect(find.text('Your conversations will appear here.'), findsOneWidget);
    expect(find.text('No British voice found'), findsNothing);
    expect(find.text('Delete'), findsNothing);
    expect(_startEnabled(tester), isTrue);
  });

  testWidgets('speech model: download, Wi-Fi wait, progress, cancel, done', (
    tester,
  ) async {
    final fakes = ChatFakes(downloaded: {ChatModelKind.llm});
    await pump(tester, fakes);
    expect(find.text('Not downloaded'), findsOneWidget);
    expect(find.text('Download the speech model to start.'), findsOneWidget);
    expect(_startEnabled(tester), isFalse);

    await tap(tester, _downloadButtons());
    expect(fakes.models.downloads, [(ChatModelKind.asr, true)]);
    expect(find.textContaining('Downloading: 0 MB of 160 MB'), findsOneWidget);

    fakes.models.emit(ChatModelKind.asr, ChatDownloadState.waitingForWifi);
    await tester.pumpAndSettle();
    expect(find.text('Waiting for Wi-Fi…'), findsOneWidget);
    expect(find.text('The speech model is waiting for Wi-Fi.'), findsOneWidget);
    expect(_startEnabled(tester), isFalse);

    fakes.models.emit(
      ChatModelKind.asr,
      ChatDownloadState.downloading,
      receivedBytes: 80 * 1024 * 1024,
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('80 MB of 160 MB'), findsOneWidget);
    expect(
      tester
          .widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator))
          .value,
      0.5,
    );

    await tap(tester, find.text('Cancel'));
    expect(find.text('Not downloaded'), findsOneWidget);

    fakes.speech.available = true;
    fakes.models.emit(ChatModelKind.asr, ChatDownloadState.downloaded);
    await tester.pumpAndSettle();
    expect(find.text('On this phone (160 MB)'), findsOneWidget);
    expect(_startEnabled(tester), isTrue);
  });

  testWidgets('speech model: an interrupted download says it is kept', (
    tester,
  ) async {
    final fakes = ChatFakes(downloaded: {ChatModelKind.llm});
    await pump(tester, fakes);
    fakes.models.emit(
      ChatModelKind.asr,
      ChatDownloadState.waitingForWifi,
      receivedBytes: 80 * 1024 * 1024,
    );
    await tester.pumpAndSettle();
    expect(find.text('Waiting for Wi-Fi…'), findsOneWidget);
    expect(
      find.textContaining('It carries on by itself when you connect to Wi-Fi'),
      findsOneWidget,
    );
    expect(
      find.textContaining('Nothing is downloaded over mobile data'),
      findsOneWidget,
    );
    expect(
      find.textContaining('80 MB of 160 MB is already on the phone'),
      findsOneWidget,
    );

    // Cancelled (or the app was closed): what was fetched stays, and says so.
    fakes.models.emit(
      ChatModelKind.asr,
      ChatDownloadState.notDownloaded,
      receivedBytes: 80 * 1024 * 1024,
    );
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Partly downloaded: 80 MB of 160 MB'),
      findsOneWidget,
    );
    await tap(tester, find.text('Resume download over Wi-Fi'));
    expect(fakes.models.downloads, [(ChatModelKind.asr, true)]);
  });

  testWidgets('speech model: a failed download offers a retry', (tester) async {
    final fakes = ChatFakes(downloaded: {ChatModelKind.llm});
    await pump(tester, fakes);
    fakes.models.emit(
      ChatModelKind.asr,
      ChatDownloadState.failed,
      error: 'no space',
    );
    await tester.pumpAndSettle();
    expect(find.text('The download failed: no space.'), findsOneWidget);
    await tap(tester, find.text('Try again'));
    expect(fakes.models.downloads, [(ChatModelKind.asr, true)]);
  });

  testWidgets('the shipped stand-ins never pretend to download', (
    tester,
  ) async {
    tallView(tester);
    final fakes = ChatFakes();
    await tester.pumpWidget(
      chatApp(
        overrides: [
          chatContentOverride(),
          chatRepositoryProvider.overrideWithValue(fakes.history),
          // What a real build binds in this phase.
          chatModelStoreProvider.overrideWithValue(
            const UnavailableChatModelStore(),
          ),
          speechTranscriberProvider.overrideWithValue(
            ChatFakes(downloaded: {}).speech,
          ),
          partnerSupportProvider.overrideWithValue(PartnerSupport.notAvailable),
        ],
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.text("Downloading isn't available in this version yet."),
      findsOneWidget,
    );
    final button = find.widgetWithText(FilledButton, 'Download over Wi-Fi');
    expect(tester.widget<FilledButton>(button).onPressed, isNull);
    expect(
      find.text('Not available. Conversations use prepared questions.'),
      findsOneWidget,
    );
    expect(find.textContaining('no speech model'), findsOneWidget);
    expect(find.text('Mode: guided questions'), findsOneWidget);
    expect(_startEnabled(tester), isFalse);
  });

  testWidgets('partner: may be slow, and optional to start', (tester) async {
    final fakes = ChatFakes(
      downloaded: {ChatModelKind.asr},
      support: PartnerSupport.maySlow,
    );
    await pump(tester, fakes);
    expect(find.text('May be slow on this phone.'), findsOneWidget);
    expect(
      find.widgetWithText(FilledButton, 'Download over Wi-Fi (1120 MB)'),
      findsOneWidget,
    );
    expect(find.text('Mode: guided questions'), findsOneWidget);
    expect(_startEnabled(tester), isTrue);
  });

  testWidgets('partner: not available on this phone', (tester) async {
    await pump(tester, ChatFakes(support: PartnerSupport.notAvailable));
    expect(
      find.text('Not available. Conversations use prepared questions.'),
      findsOneWidget,
    );
    expect(find.text('Mode: guided questions'), findsOneWidget);
    expect(_startEnabled(tester), isTrue);
  });

  testWidgets('the first build removes old clips, once', (tester) async {
    tallView(tester);
    final fakes = ChatFakes();
    await tester.pumpWidget(chatApp(overrides: fakes.overrides));
    await tester.pumpAndSettle();
    expect(fakes.clips.cleared, 1);
    expect(fakes.sideloadPrepared, 1);
  });

  testWidgets('microphone denied: ask again, then start', (tester) async {
    final fakes = ChatFakes();
    fakes.recorder
      ..permission = MicPermission.denied
      ..permissionAfterRequest = MicPermission.denied;
    await pump(tester, fakes);
    await tap(tester, _start);
    expect(find.textContaining('Chat needs the microphone'), findsOneWidget);
    expect(started, isEmpty);

    fakes.recorder.permissionAfterRequest = MicPermission.granted;
    await tap(tester, find.text('Allow microphone'));
    expect(started, hasLength(1));
    expect(find.text('session stub'), findsOneWidget);
    // The recorder was only asked about permission.
    expect(fakes.recorder.startCount, 0);
  });

  testWidgets('microphone permanently denied: open the settings', (
    tester,
  ) async {
    final fakes = ChatFakes();
    fakes.recorder.permission = MicPermission.permanentlyDenied;
    await pump(tester, fakes);
    await tap(tester, _start);
    expect(find.textContaining('turned off for this app'), findsOneWidget);
    await tap(tester, find.text('Open settings'));
    expect(fakes.recorder.settingsOpened, 1);
    expect(started, isEmpty);
  });

  testWidgets('no British voice shows a banner that can check again', (
    tester,
  ) async {
    final fakes = ChatFakes();
    fakes.voice.britishVoice = false;
    await pump(tester, fakes);
    expect(find.text('No British voice found'), findsOneWidget);
    fakes.voice.britishVoice = true;
    await tap(tester, find.byTooltip('Check again'));
    expect(find.text('No British voice found'), findsNothing);
  });

  testWidgets('a category topic starts with its details', (tester) async {
    await pump(tester, ChatFakes());
    await tap(tester, find.widgetWithText(ChoiceChip, 'AI'));
    final topics = chatContent.topicsIn('ai');
    expect(find.text(topics.first.brief), findsOneWidget);

    await tap(tester, find.byType(DropdownButton<String>));
    await tap(tester, find.text(topics[2].title).last);
    expect(find.text(topics[2].brief), findsOneWidget);

    // Another category and back keeps the pick.
    await tap(tester, find.widgetWithText(ChoiceChip, 'Software engineering'));
    expect(
      find.text(chatContent.topicsIn('software').first.brief),
      findsOneWidget,
    );
    await tap(tester, find.widgetWithText(ChoiceChip, 'AI'));
    expect(find.text(topics[2].brief), findsOneWidget);

    await tap(tester, _start);
    final args = started.single;
    expect(args.topicId, topics[2].id);
    expect(args.topicTitle, topics[2].title);
    expect(args.topicBrief, topics[2].brief);
    expect(args.persona, Persona.boardMember);
    expect(args.questions, 5);
    expect(args.mode, ChatMode.llm);
  });

  testWidgets('"Surprise me" picks a topic at Start', (tester) async {
    await pump(tester, ChatFakes());
    expect(find.text('A topic is picked when you start.'), findsOneWidget);
    await tap(tester, _start);
    final topic = chatContent.topic(started.single.topicId);
    expect(topic?.title, started.single.topicTitle);
  });

  testWidgets('"My topic" needs text and has no topic id', (tester) async {
    await pump(tester, ChatFakes());
    await tap(tester, find.widgetWithText(ChoiceChip, 'My topic'));
    expect(find.text('Type your topic to start.'), findsOneWidget);
    expect(_startEnabled(tester), isFalse);
    await tester.enterText(find.byType(TextField), '   ');
    await tester.pumpAndSettle();
    expect(_startEnabled(tester), isFalse);
    await tester.enterText(find.byType(TextField), '  Our build times  ');
    await tester.pumpAndSettle();
    await tap(tester, _start);
    expect(started.single.topicId, isNull);
    expect(started.single.topicBrief, isNull);
    expect(started.single.topicTitle, 'Our build times');
  });

  testWidgets('partner and length are saved and used', (tester) async {
    final fakes = ChatFakes();
    await pump(tester, fakes);
    await tap(tester, find.widgetWithText(ChoiceChip, 'Curious colleague'));
    await tap(tester, find.text('8'));
    final saved = await ChatSettingsRepository(fakes.store).load();
    expect(saved.persona, Persona.curiousColleague);
    expect(saved.questions, 8);
    await tap(tester, _start);
    expect(started.single.persona, Persona.curiousColleague);
    expect(started.single.questions, 8);
  });

  testWidgets('a second tap on Start before the rebuild does nothing', (
    tester,
  ) async {
    final recorder = _SlowRecorder();
    await pump(tester, ChatFakes()..recorder = recorder);
    await tester.tap(_start);
    await tester.tap(_start);
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(recorder.checks, 1);
    expect(started, hasLength(1));
  });

  testWidgets('two quick choices are both kept', (tester) async {
    final fakes = ChatFakes()..store = _SlowStore();
    await pump(tester, fakes);
    await tester.tap(find.widgetWithText(ChoiceChip, 'Curious colleague'));
    await tester.tap(find.text('8'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    final saved = await ChatSettingsRepository(fakes.store).load();
    expect(saved.persona, Persona.curiousColleague);
    expect(saved.questions, 8);
  });

  testWidgets('says when a choice cannot be saved', (tester) async {
    await pump(tester, ChatFakes()..store = _FullStore());
    await tap(tester, find.text('8'));
    expect(
      find.text("The setting couldn't be saved. Please try again."),
      findsOneWidget,
    );
  });

  testWidgets('the unlabelled controls are named for screen readers', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final fakes = ChatFakes();
    await pump(tester, fakes);
    expect(
      find.bySemanticsLabel(RegExp('Number of questions')),
      findsOneWidget,
    );
    await tap(tester, find.widgetWithText(ChoiceChip, 'AI'));
    expect(find.bySemanticsLabel(RegExp('Chosen topic')), findsOneWidget);

    fakes.models.emit(ChatModelKind.asr, ChatDownloadState.downloading);
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator))
          .semanticsLabel,
      'Speech recognition model download',
    );
    handle.dispose();
  });

  testWidgets('a download error with a full stop is not doubled', (
    tester,
  ) async {
    final fakes = ChatFakes(downloaded: {ChatModelKind.llm});
    await pump(tester, fakes);
    fakes.models.emit(
      ChatModelKind.asr,
      ChatDownloadState.failed,
      error: 'There is no space left.',
    );
    await tester.pumpAndSettle();
    expect(
      find.text('The download failed: There is no space left.'),
      findsOneWidget,
    );
  });

  for (final (name, downloaded, button, message) in [
    (
      'download',
      <ChatModelKind>{},
      'Download over Wi-Fi (160 MB)',
      "The download couldn't be started. Please try again.",
    ),
    (
      'delete',
      {ChatModelKind.asr},
      'Delete',
      "The model couldn't be deleted. Please try again.",
    ),
  ]) {
    testWidgets('any failure of a model $name shows a message', (tester) async {
      tallView(tester);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            chatModelStoreProvider.overrideWithValue(_BrokenModels(downloaded)),
            speechTranscriberProvider.overrideWithValue(
              ChatFakes(downloaded: downloaded).speech,
            ),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: ChatModelCard(kind: ChatModelKind.asr, allowDelete: true),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tap(tester, find.text(button));
      if (name == 'delete') await tap(tester, find.text('Delete').last);
      expect(find.text(message), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  test('a model change right after the first read is not lost', () async {
    final container = ProviderContainer(
      overrides: [chatModelStoreProvider.overrideWithValue(_ChangesOnRead())],
    );
    addTearDown(container.dispose);
    final states = <ChatDownloadState>[];
    final sub = container.listen(chatModelStatusProvider(ChatModelKind.asr), (
      _,
      next,
    ) {
      if (next.value case final status?) states.add(status.state);
    }, fireImmediately: true);
    addTearDown(sub.close);
    await pumpEventQueue();
    expect(states.last, ChatDownloadState.downloaded);
  });

  testWidgets('a failing permission check shows a message', (tester) async {
    tallView(tester);
    final fakes = ChatFakes()..recorder = _BrokenRecorder();
    await tester.pumpWidget(
      chatApp(overrides: fakes.overrides, started: started),
    );
    await tester.pumpAndSettle();
    await tap(tester, _start);
    expect(
      find.text('The conversation could not be started. Please try again.'),
      findsOneWidget,
    );
    expect(started, isEmpty);
    expect(_startEnabled(tester), isTrue);
  });

  testWidgets('history: loading, error with retry, then the list', (
    tester,
  ) async {
    tallView(tester);
    final fakes = ChatFakes();
    final load = Completer<List<ChatSessionRecord>>();
    var fail = true;
    await tester.pumpWidget(
      chatApp(
        overrides: [
          ...fakes.overrides,
          chatHistoryProvider.overrideWith((ref) {
            if (fail) return load.future;
            return Future.value([sampleSession().copyWith(id: 1)]);
          }),
        ],
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    load.completeError(StateError('db'));
    await tester.pumpAndSettle();
    expect(find.text("Past conversations couldn't be loaded."), findsOneWidget);
    fail = false;
    await tap(tester, find.text('Try again'));
    expect(find.text('Rewrite or refactor'), findsOneWidget);
  });

  testWidgets('history lists date, topic, pace and fillers', (tester) async {
    final fakes = ChatFakes();
    final metrics = analyseSession([
      turn(['um we should wait a while'], speech: [(0, 3000)]),
    ]).session;
    await fakes.history.saveSession(
      sampleSession(metricsJson: jsonEncode(metrics.toJson())),
      sampleTurns,
    );
    await pump(tester, fakes);
    expect(find.text('Rewrite or refactor'), findsOneWidget);
    expect(
      find.text('1 Dec 2026\n120 wpm · 16.7 fillers per 100 words'),
      findsOneWidget,
    );

    // A new conversation appears by itself.
    await fakes.history.saveSession(
      sampleSession(at: DateTime(2026, 12, 3), title: 'Build or buy'),
      const [],
    );
    await tester.pumpAndSettle();
    expect(find.text('Build or buy'), findsOneWidget);
    expect(
      find.text('3 Dec 2026\nNo figures for this conversation'),
      findsOneWidget,
    );
  });

  testWidgets('a past conversation opens its summary', (tester) async {
    final fakes = ChatFakes();
    final id = await fakes.history.saveSession(sampleSession(), sampleTurns);
    await pump(tester, fakes);
    await tap(tester, find.text('Rewrite or refactor'));
    expect(find.text('summary stub $id'), findsOneWidget);
  });

  test('figures for silent and untimed conversations', () {
    String figures(List<String> texts) => chatFigures(
      jsonEncode(analyseSession([turn(texts, speech: [])]).session.toJson()),
    );
    expect(figures(['']), 'No words recognised');
    expect(figures(['hello']), startsWith('Pace not measured'));
    expect(chatFigures('not json'), 'No figures for this conversation');
  });

  test('partner names', () {
    expect(Persona.values.map(personaLabel), [
      'Board member',
      'Hiring manager',
      'Curious colleague',
    ]);
  });
}
