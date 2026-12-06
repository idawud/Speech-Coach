// The Phase 1 fakes and the stand-ins a real build binds.
import 'dart:typed_data';

import 'package:flutter/foundation.dart'
    show TargetPlatform, debugDefaultTargetPlatformOverride;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:speech_coach/core/contracts/live_recognition.dart';
import 'package:speech_coach/core/models/audio_clip.dart';
import 'package:speech_coach/core/models/segment.dart';
import 'package:speech_coach/core/providers.dart';
import 'package:speech_coach/engine/chat/asr/sherpa_speech_transcriber.dart';
import 'package:speech_coach/engine/chat/chat_errors.dart';
import 'package:speech_coach/engine/chat/fakes/fake_chat_model_store.dart';
import 'package:speech_coach/engine/chat/fakes/fake_conversation_model.dart';
import 'package:speech_coach/engine/chat/fakes/fake_speech_transcriber.dart';
import 'package:speech_coach/engine/chat/llm/conversation_model.dart';
import 'package:speech_coach/engine/chat/llm/llama_conversation_model.dart';
import 'package:speech_coach/engine/chat/models/chat_model_store.dart';
import 'package:speech_coach/engine/chat/models/file_chat_model_store.dart';
import 'package:speech_coach/engine/chat/unavailable.dart';
import 'package:speech_coach/ui/chat/chat_ui_providers.dart';

const _clip = AudioClip(path: '/x.wav', duration: Duration(seconds: 2));
const _region = Segment(start: Duration.zero, end: Duration(seconds: 1));
const _context = ConversationContext(
  topicTitle: 'Build or buy',
  persona: Persona.boardMember,
  history: [ChatTurn(role: ChatRole.user, text: 'Buy.')],
);

void main() {
  group('FakeSpeechTranscriber', () {
    test('hears its text in a live session', () async {
      final transcriber = FakeSpeechTranscriber(text: 'hello there');
      await transcriber.load();
      expect(transcriber.loaded, isTrue);
      final session = transcriber.startSession();
      final partial = session.partialText.first;
      session
        ..add(LiveAudioBlock(Float32List(8000)))
        ..add(LiveAudioBlock(Float32List(8000)));
      expect(await partial, 'hello there');
      final transcript = await session.finish();
      expect(transcript.text, 'hello there');
      expect(transcript.regions.single.region.duration.inMilliseconds, 1000);
      await transcriber.unload();
      expect(transcriber.loaded, isFalse);
      await transcriber.dispose();
      expect(transcriber.disposed, isTrue);
    });

    test('hears nothing without audio, and can be cancelled', () async {
      final transcriber = FakeSpeechTranscriber();
      expect((await transcriber.startSession().finish()).regions, isEmpty);
      final session = transcriber.startSession() as FakeTranscriptionSession
        ..cancel()
        ..add(LiveAudioBlock(Float32List(10)));
      expect(session.cancelled, isTrue);
    });

    test('puts its text in the first region of a clip', () async {
      final transcript = await FakeSpeechTranscriber(text: 'one')
          .transcribeClip(_clip, [_region, _region]);
      expect(transcript.regions.map((r) => r.text), ['one', '']);
    });

    test('cannot load when unavailable', () async {
      final transcriber = FakeSpeechTranscriber(available: false);
      expect(await transcriber.isAvailable(), isFalse);
      await expectLater(transcriber.load(), throwsA(isA<ChatModelException>()));
    });
  });

  group('FakeConversationModel', () {
    test('says its replies in turn as deltas', () async {
      final model = FakeConversationModel(replies: ['Why is that?', 'And?']);
      await model.load();
      expect(model.id, 'fake-llm');
      expect(await model.reply(_context).join(), 'Why is that?');
      expect(await model.reply(_context).join(), 'And?');
      expect(await model.reply(_context).join(), 'Why is that?');
      expect(model.asked, hasLength(3));
      await model.unload();
      expect(model.loaded, isFalse);
      await model.dispose();
    });

    test('cannot load when unavailable', () async {
      final model = FakeConversationModel(available: false);
      expect(await model.isAvailable(), isFalse);
      await expectLater(model.load(), throwsA(isA<ChatModelException>()));
    });
  });

  test('FakeChatModelStore reports every change', () async {
    final store = FakeChatModelStore(canDownload: true, sizes: const {});
    addTearDown(store.dispose);
    final states = <ChatDownloadState>[];
    store.changes.listen((s) => states.add(s.state));
    expect(store.status(ChatModelKind.asr).totalBytes, isNull);
    await store.download(ChatModelKind.asr, requireWifi: false);
    expect(store.status(ChatModelKind.asr).isActive, isTrue);
    await store.cancel(ChatModelKind.asr);
    store.emit(ChatModelKind.asr, ChatDownloadState.downloaded);
    await store.delete(ChatModelKind.asr);
    await pumpEventQueue();
    expect(states, [
      ChatDownloadState.downloading,
      ChatDownloadState.notDownloaded,
      ChatDownloadState.downloaded,
      ChatDownloadState.notDownloaded,
    ]);
    expect(store.downloads, [(ChatModelKind.asr, false)]);
  });

  group('stand-ins', () {
    test('speech recognition refuses everything', () async {
      const transcriber = UnavailableSpeechTranscriber();
      expect(await transcriber.isAvailable(), isFalse);
      await expectLater(transcriber.load(), throwsA(isA<ChatModelException>()));
      expect(transcriber.startSession, throwsA(isA<ChatModelException>()));
      await expectLater(
        transcriber.transcribeClip(_clip, const [_region]),
        throwsA(isA<ChatModelException>()),
      );
      await transcriber.unload();
      await transcriber.dispose();
    });

    test('the partner refuses everything', () async {
      const model = UnavailableConversationModel();
      expect(model.id, 'none');
      expect(await model.isAvailable(), isFalse);
      await expectLater(model.load(), throwsA(isA<ChatModelException>()));
      await expectLater(
        model.reply(_context),
        emitsError(isA<ChatModelException>()),
      );
      await model.unload();
      await model.dispose();
    });

    test('the store never downloads', () async {
      const store = UnavailableChatModelStore();
      expect(store.canDownload, isFalse);
      for (final kind in ChatModelKind.values) {
        await expectLater(
          store.download(kind),
          throwsA(isA<ChatModelException>()),
        );
        expect(store.status(kind).state, ChatDownloadState.notDownloaded);
        await store.cancel(kind);
        await store.delete(kind);
      }
      expect(await store.changes.isEmpty, isTrue);
    });
  });

  group('providers', () {
    test('bind the real recognition and the llama partner without fakes', () {
      debugUseFakesOverride = false;
      addTearDown(() => debugUseFakesOverride = true);
      final container = ProviderContainer();
      addTearDown(container.dispose);
      expect(
        container.read(speechTranscriberProvider),
        isA<SherpaSpeechTranscriber>(),
      );
      expect(
        container.read(conversationModelProvider),
        isA<LlamaConversationModel>(),
      );
      expect(container.read(chatModelStoreProvider), isA<FileChatModelStore>());
      expect(
        container.read(partnerSupportProvider),
        PartnerSupport.notAvailable,
      );
    });

    test('partner support follows the memory of the phone', () async {
      debugUseFakesOverride = false;
      addTearDown(() => debugUseFakesOverride = true);
      for (final (mb, support) in [
        (2000, PartnerSupport.notAvailable),
        (4000, PartnerSupport.maySlow),
        (11000, PartnerSupport.recommended),
        (null, PartnerSupport.maySlow),
      ]) {
        final container = ProviderContainer(
          overrides: [deviceRamMbProvider.overrideWith((ref) => mb)],
        );
        addTearDown(container.dispose);
        await container.read(deviceRamMbProvider.future);
        expect(container.read(partnerSupportProvider), support, reason: '$mb');
      }
    });

    test(
      'a phone that is not arm64-v8a, or not Android, has no model',
      () async {
        debugUseFakesOverride = false;
        addTearDown(() {
          debugUseFakesOverride = true;
          debugDefaultTargetPlatformOverride = null;
        });
        Future<PartnerSupport> supportOn(String? abi) async {
          final container = ProviderContainer(
            overrides: [
              deviceRamMbProvider.overrideWith((ref) => 12000),
              deviceAbiProvider.overrideWith((ref) => abi),
            ],
          );
          addTearDown(container.dispose);
          await container.read(deviceRamMbProvider.future);
          await container.read(deviceAbiProvider.future);
          return container.read(partnerSupportProvider);
        }

        debugDefaultTargetPlatformOverride = TargetPlatform.android;
        expect(await supportOn('arm64-v8a'), PartnerSupport.recommended);
        expect(await supportOn('armeabi-v7a'), PartnerSupport.notAvailable);
        expect(await supportOn('x86_64'), PartnerSupport.notAvailable);
        debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
        expect(await supportOn('arm64-v8a'), PartnerSupport.notAvailable);
      },
    );

    test(
      'partner support waits for the memory, and survives its failure',
      () async {
        debugUseFakesOverride = false;
        addTearDown(() => debugUseFakesOverride = true);
        final failing = ProviderContainer(
          overrides: [
            deviceRamMbProvider.overrideWith((ref) => throw StateError('x')),
          ],
        );
        addTearDown(failing.dispose);
        await failing
            .read(deviceRamMbProvider.future)
            .then((_) {}, onError: (_) {});
        expect(failing.read(partnerSupportProvider), PartnerSupport.maySlow);
      },
    );

    test('bind working fakes with fakes', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      expect(await container.read(speechAvailableProvider.future), isTrue);
      expect(await container.read(partnerAvailableProvider.future), isTrue);
      expect(
        container.read(partnerSupportProvider),
        PartnerSupport.recommended,
      );
    });
  });
}
