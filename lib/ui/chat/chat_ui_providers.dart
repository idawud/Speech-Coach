import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/contracts/audio_recorder.dart';
import '../../core/providers.dart';
import '../../engine/chat/asr/recognition_engine.dart';
import '../../engine/chat/asr/sherpa_speech_transcriber.dart';
import '../../engine/chat/asr/speech_transcriber.dart';
import '../../engine/chat/chat_clips.dart';
import '../../engine/chat/chat_recorder.dart';
import '../../engine/chat/fakes/fake_chat_model_store.dart';
import '../../engine/chat/fakes/fake_conversation_model.dart';
import '../../engine/chat/fakes/fake_speech_transcriber.dart';
import '../../engine/chat/llm/conversation_model.dart';
import '../../engine/chat/llm/device_gate.dart';
import '../../engine/chat/llm/llama_conversation_model.dart';
import '../../engine/chat/llm/llamadart_llm_engine.dart';
import '../../engine/chat/llm/llm_model_files.dart';
import '../../engine/chat/models/device_memory.dart';
import '../../engine/chat/models/chat_model_store.dart';
import '../../engine/chat/models/file_chat_model_store.dart';
import '../../engine/chat/models/sideload_transport.dart';
import '../../engine/chat/unavailable.dart';
import 'session/device_providers.dart';

export '../../engine/chat/llm/device_gate.dart' show PartnerSupport;

/// Where Chat's clips live while an answer is being recognised.
final chatClipsProvider = Provider<ChatClips>(
  (ref) => useFakes ? const ChatClips.none() : ChatClips.platform(),
);

/// Chat's own recorder, so that its clips never mix with the Read recordings. With
/// fakes it is the app's fake recorder.
final chatAudioRecorderProvider = Provider<AudioRecorder>((ref) {
  if (useFakes) return ref.watch(audioRecorderProvider);
  final recorder = createChatRecorder(
    ref.watch(chatClipsProvider),
    handlesFocus: ref.watch(chatAudioSessionProvider).handlesFocus,
  );
  ref.onDispose(() => recorder.dispose().ignore());
  return recorder;
});

/// Spike builds only: makes the folder the model files are pushed into. Made by the
/// app, so that the app can read what is put there.
final chatSideloadPrepareProvider = Provider<Future<void> Function()>(
  (ref) => () async {
    if (!chatSideloadBuild) return;
    try {
      await sideloadFolder();
    } on Exception catch (e) {
      debugPrint('Chat: no sideload folder ($e).');
    }
  },
);

/// Done once per launch, before anything can record: removes the clips a crash or a
/// killed app left in Chat's own folder. Fire and forget (the app does not wait for
/// it); it never throws and never touches the Read recordings.
final chatClipsStartupProvider = FutureProvider<void>((ref) async {
  await ref.watch(chatClipsProvider).tryClear();
}, retry: (_, _) => null);

/// Done once, when the Chat tab first builds: removes clips a crash or a killed app
/// left behind.
final chatStartupProvider = FutureProvider<void>((ref) async {
  await ref.watch(chatClipsProvider).tryClear();
  await ref.watch(chatSideloadPrepareProvider)();
}, retry: (_, _) => null);

/// Speech recognition, usable once its model is downloaded.
final speechTranscriberProvider = Provider<SpeechTranscriber>((ref) {
  if (useFakes) return FakeSpeechTranscriber();
  final store = ref.watch(chatModelStoreProvider);
  final transcriber = SherpaSpeechTranscriber(
    locate: () async {
      if (store is! FileChatModelStore) return null;
      final folder = await store.modelDirectory(ChatModelKind.asr);
      return folder == null ? null : MoonshineFiles.inDirectory(folder.path);
    },
  );
  ref.onDispose(() => transcriber.dispose().ignore());
  return transcriber;
});

/// The conversation model: Qwen2.5 on the CPU once it is downloaded. With fakes, a
/// fake. A build without the model downloads reports it as not available.
final conversationModelProvider = Provider<ConversationModel>((ref) {
  if (useFakes) return FakeConversationModel();
  final store = ref.watch(chatModelStoreProvider);
  if (store is! FileChatModelStore) return const UnavailableConversationModel();
  final model = LlamaConversationModel(
    modelId: llmModelId,
    locate: () => locateLlmModel(store),
    createEngine: LlamadartLlmEngine.new,
  );
  ref.onDispose(() => model.dispose().ignore());
  return model;
});

/// The model downloads. Only asking for one uses the network.
final chatModelStoreProvider = Provider<ChatModelStore>((ref) {
  if (useFakes) {
    return FakeChatModelStore(downloaded: ChatModelKind.values.toSet());
  }
  final store = FileChatModelStore.platform();
  ref.onDispose(() => store.dispose().ignore());
  return store;
});

/// The phone's memory in MiB, or null when the platform cannot say.
final deviceRamMbProvider = FutureProvider<int?>(
  (ref) => useFakes ? Future.value(8000) : platformTotalRamMb(),
  retry: (_, _) => null,
);

/// The phone's preferred instruction set, or null when the platform cannot say.
final deviceAbiProvider = FutureProvider<String?>(
  (ref) => useFakes ? Future.value(supportedAbi) : platformPrimaryAbi(),
  retry: (_, _) => null,
);

/// What this phone supports: by memory and instruction set, and only on Android, see
/// [partnerSupportFor]. Until the memory is known the model is not offered.
final partnerSupportProvider = Provider<PartnerSupport>((ref) {
  if (useFakes) return PartnerSupport.recommended;
  final abi = ref.watch(deviceAbiProvider).asData?.value;
  final android = defaultTargetPlatform == TargetPlatform.android;
  return ref
      .watch(deviceRamMbProvider)
      .when(
        data: (mb) => partnerSupportFor(mb, abi: abi, androidPhone: android),
        loading: () => PartnerSupport.notAvailable,
        error: (_, _) => PartnerSupport.maySlow,
      );
});

/// A model's state now, then every change.
final chatModelStatusProvider =
    StreamProvider.family<ChatModelStatus, ChatModelKind>((ref, kind) {
      final store = ref.watch(chatModelStoreProvider);
      final out = StreamController<ChatModelStatus>();
      // Listen before reading the current state, so no change falls between.
      final changes = store.changes
          .where((s) => s.kind == kind)
          .listen(out.add, onError: out.addError, onDone: out.close);
      out.add(store.status(kind));
      ref.onDispose(() {
        changes.cancel().ignore();
        out.close().ignore();
      });
      return out.stream;
    });

/// Whether speech recognition can be used; rechecked when its download changes.
final speechAvailableProvider = FutureProvider<bool>((ref) {
  ref.watch(
    chatModelStatusProvider(ChatModelKind.asr).select((s) => s.value?.state),
  );
  return ref.watch(speechTranscriberProvider).isAvailable();
}, retry: (_, _) => null);

/// Whether the conversation model can be used.
final partnerAvailableProvider = FutureProvider<bool>((ref) {
  ref.watch(
    chatModelStatusProvider(ChatModelKind.llm).select((s) => s.value?.state),
  );
  return ref.watch(conversationModelProvider).isAvailable();
}, retry: (_, _) => null);

/// Picks the "Surprise me" topic. Tests override it with a seeded one.
final chatRandomProvider = Provider<Random>((ref) => Random());
