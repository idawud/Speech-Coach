// The real recogniser and voice detector on a device, with the fixture clips (never
// the microphone, never the network).
//
// DO NOT RUN ON A PHONE WITH AN INSTALLED COPY YOU CARE ABOUT: Flutter reinstalls
// the app for an integration test and may uninstall it afterwards, which deletes its
// data. Use an emulator.
//
//   flutter test integration_test/chat --dart-define=CHAT_SIDELOAD=true
//
// Skips unless the speech model is on the device: put the files from
// `python -m tools.models.chat.fetch` into
// `<app external files>/chat-models-v1` (docs/chat-spike.md).
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:speech_coach/core/contracts/live_recognition.dart';
import 'package:speech_coach/engine/audio/coach_audio_recorder.dart';
import 'package:speech_coach/engine/audio/silero_vad.dart';
import 'package:speech_coach/engine/audio/wav.dart';
import 'package:speech_coach/engine/chat/asr/recognition_engine.dart';
import 'package:speech_coach/engine/chat/asr/sherpa_speech_transcriber.dart';
import 'package:speech_coach/engine/chat/models/chat_model_store.dart';
import 'package:speech_coach/engine/chat/models/file_chat_model_store.dart';
import 'package:speech_coach/engine/chat/models/sideload_transport.dart';

import '../e2e/fixture_clips.dart';

const _said = {
  'l1-003.wav': 'i think i left my keys in the kitchen',
  'l1-004.wav': "my dad has a bad back so he can't run",
  'l1-014.wav': 'did you remember to bring your lunch box from the van',
};

String _plain(String text) =>
    text.toLowerCase().replaceAll(RegExp("[^a-z' ]"), '').trim();

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('recognises the fixture clips on the device', (tester) async {
    await tester.runAsync(() async {
      final store = FileChatModelStore.platform();
      addTearDown(store.dispose);
      if (chatSideloadBuild) await store.download(ChatModelKind.asr);
      final dir = await store.modelDirectory(ChatModelKind.asr);
      if (dir == null) {
        markTestSkipped('the speech model is not on this device');
        return;
      }
      final asr = SherpaSpeechTranscriber(
        locate: () async => MoonshineFiles.inDirectory(dir.path),
      );
      addTearDown(asr.dispose);
      await asr.load();
      final vad = SileroVadBackend(
        (await rootBundle.load(sileroVadAsset)).buffer.asUint8List(),
      );
      for (final MapEntry(key: name, value: said) in _said.entries) {
        final audio = decodeWav(base64Decode(fixtureClipsBase64[name]!));
        final model = vad.open();
        final session = asr.startSession();
        final size = model.chunkSamples;
        for (var at = 0; at < audio.samples.length; at += size) {
          final end = min(at + size, audio.samples.length);
          final block = audio.samples.sublist(at, end);
          session.add(
            LiveAudioBlock(
              block,
              speechProbabilities: [
                if (block.length == size) model.process(block),
              ],
              speechChunkSamples: size,
            ),
          );
        }
        model.close();
        final watch = Stopwatch()..start();
        final transcript = await session.finish();
        // ignore: avoid_print
        print(
          '$name on ${Platform.operatingSystem}: "${transcript.text}", '
          '${watch.elapsedMilliseconds} ms to finish',
        );
        expect(_plain(transcript.text), said);
      }
    });
  });
}
