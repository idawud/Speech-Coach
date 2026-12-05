// The real recogniser on this computer: the repository's WAV fixtures through the
// voice detector, the live session and the worker isolate. Skipped unless the model
// was fetched (`python -m tools.models.chat.fetch`) and sherpa has a library here.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:speech_coach/core/models/audio_clip.dart';
import 'package:speech_coach/core/models/segment.dart';
import 'package:speech_coach/engine/audio/wav.dart';
import 'package:speech_coach/engine/chat/asr/recognition_engine.dart';
import 'package:speech_coach/engine/chat/asr/sherpa_speech_transcriber.dart';

import 'host.dart';
import 'word_errors.dart';

/// Each clip's words and the most word errors accepted from the live path. The last
/// is a robotic eSpeak voice: with the region starting 138 ms in, the model hears
/// "walked Tyler River" (docs/chat-spike.md).
const _fixtures = {
  'test/e2e/fixtures/l1-003.wav': ('I think I left my keys in the kitchen.', 0),
  'test/e2e/fixtures/l1-004.wav': (
    "My dad has a bad back, so he can't run.",
    0,
  ),
  'test/e2e/fixtures/l1-014.wav': (
    'Did you remember to bring your lunch box from the van?',
    0,
  ),
  'test/fixtures/audio/clean_read.wav': (
    'On Thursday we walked by the river.',
    2,
  ),
};

void main() {
  final library = sherpaLibraryDirectory();
  final model = cachedAsrModelDirectory();
  final skip = library == null || model == null
      ? 'needs the cached chat model and a sherpa desktop library'
      : null;

  SherpaSpeechTranscriber transcriber() {
    final t = SherpaSpeechTranscriber(
      locate: () async => MoonshineFiles.inDirectory(model!),
      opener: hostOpener(library!),
    );
    addTearDown(t.dispose);
    return t;
  }

  test('recognises the fixture recordings', () async {
    final asr = transcriber();
    await asr.load();
    final vad = hostVad(library!);
    var total = WordErrors.none;
    for (final MapEntry(key: path, value: (text, most)) in _fixtures.entries) {
      final audio = decodeWav(File(path).readAsBytesSync());
      final live = await recogniseLive(asr, vad, audio.samples);
      final clip = await asr.transcribeClip(
        AudioClip(path: path, duration: audio.duration),
        [Segment(start: Duration.zero, end: audio.duration)],
      );
      final errors = wordErrors(text, live.text);
      total += errors;
      // ignore: avoid_print
      print(
        '$path\n  said:  $text\n  live:  ${live.text}\n  clip:  ${clip.text}\n'
        '  word errors: ${errors.errors} of ${errors.referenceWords}',
      );
      expect(errors.errors, lessThanOrEqualTo(most), reason: path);
      expect(wordErrors(text, clip.text).errors, 0, reason: path);
    }
    // ignore: avoid_print
    print('All: ${total.errors} errors in ${total.referenceWords} words.');
  }, skip: skip);

  test('copes with silence and a very short recording', () async {
    final asr = transcriber();
    await asr.load();
    final vad = hostVad(library!);
    expect((await recogniseLive(asr, vad, Float32List(16000))).text, isEmpty);
    expect((await recogniseLive(asr, vad, Float32List(100))).text, isEmpty);
    final session = asr.startSession()..cancel();
    expect((await session.finish()).text, isEmpty);
  }, skip: skip);
}
