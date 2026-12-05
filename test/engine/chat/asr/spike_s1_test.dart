// Spike S1 (docs/chat-spike.md): the recogniser on the owner's own answers. Skipped
// unless CHAT_S1_DIR names a folder of recordings, each with a hand transcript of the
// same name ending in .txt (every "um" and "uh" written down).
//
//   CHAT_S1_DIR=C:/path/to/answers flutter test test/engine/chat/asr/spike_s1_test.dart
//
// Recordings may be in any format ffmpeg reads. The report is printed and written to
// report.txt in that folder, which stays outside git: it holds the words.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:speech_coach/engine/audio/wav.dart';
import 'package:speech_coach/engine/chat/asr/recognition_engine.dart';
import 'package:speech_coach/engine/chat/asr/sherpa_speech_transcriber.dart';

import 'host.dart';
import 'word_errors.dart';

const _audio = {
  'wav',
  'm4a',
  'mp3',
  'aac',
  'ogg',
  'opus',
  'flac',
  'mp4',
  '3gp',
};

/// [file] as 16 kHz mono samples, converted with ffmpeg into [work].
PcmAudio _load(File file, Directory work) {
  final out = '${work.path}/${file.uri.pathSegments.last}.16k.wav';
  final result = Process.runSync('ffmpeg', [
    '-y', '-loglevel', 'error', '-i', file.absolute.path, //
    '-ac', '1', '-ar', '16000', '-c:a', 'pcm_s16le', out,
  ]);
  if (result.exitCode != 0) {
    throw StateError('ffmpeg failed on ${file.path}: ${result.stderr}');
  }
  return decodeWav(File(out).readAsBytesSync());
}

String _percent(double v) => '${(v * 100).toStringAsFixed(1)}%';

void main() {
  final folder = Platform.environment['CHAT_S1_DIR'];
  final library = sherpaLibraryDirectory();
  final model = cachedAsrModelDirectory();
  final skip = folder == null
      ? 'set CHAT_S1_DIR to run'
      : library == null || model == null
      ? 'needs the cached chat model and a sherpa desktop library'
      : null;

  test(
    'S1: word errors, speed and fillers on recorded answers',
    () async {
      final recordings = [
        for (final f in Directory(folder!).listSync().whereType<File>())
          if (_audio.contains(f.path.split('.').last.toLowerCase())) f,
      ]..sort((a, b) => a.path.compareTo(b.path));
      expect(recordings, isNotEmpty, reason: 'no recordings in $folder');

      final asr = SherpaSpeechTranscriber(
        locate: () async => MoonshineFiles.inDirectory(model!),
        opener: hostOpener(library!),
      );
      addTearDown(asr.dispose);
      await asr.load();
      final vad = hostVad(library);
      final work = Directory.systemTemp.createTempSync('chat_s1_');
      addTearDown(() => work.deleteSync(recursive: true));

      final report = StringBuffer();
      var all = WordErrors.none;
      var plain = WordErrors.none;
      var audioMs = 0, workMs = 0;
      for (final file in recordings) {
        final name = file.uri.pathSegments.last;
        final hand = File(
          '${file.path.substring(0, file.path.lastIndexOf('.'))}.txt',
        );
        expect(hand.existsSync(), isTrue, reason: 'missing ${hand.path}');
        final said = hand.readAsStringSync();
        final audio = _load(file, work);
        final watch = Stopwatch()..start();
        final heard = (await recogniseLive(asr, vad, audio.samples)).text;
        final ms = watch.elapsedMilliseconds;
        final errors = wordErrors(said, heard);
        final without = wordErrors(said, heard, ignoreFillers: true);
        all += errors;
        plain += without;
        audioMs += audio.duration.inMilliseconds;
        workMs += ms;
        report
          ..writeln(
            '$name: ${(audio.duration.inMilliseconds / 1000).toStringAsFixed(1)} s, '
            'WER ${_percent(errors.rate)} (${_percent(without.rate)} without '
            'um/uh), RTF ${(ms / audio.duration.inMilliseconds).toStringAsFixed(3)}, '
            'um/uh ${errors.foundFillers} of ${errors.referenceFillers} found, '
            '${errors.recognisedFillers} in the output',
          )
          ..writeln('  heard: $heard');
      }
      report
        ..writeln()
        ..writeln('${recordings.length} recordings, ${audioMs / 1000} s')
        ..writeln(
          'WER ${_percent(all.rate)} (S1 asks for 15% or less); '
          '${_percent(plain.rate)} without um/uh',
        )
        ..writeln(
          'um/uh: ${all.foundFillers} of ${all.referenceFillers} found, '
          '${all.recognisedFillers} in the output',
        )
        ..writeln(
          'RTF on this computer ${(workMs / audioMs).toStringAsFixed(3)}. '
          'S1 asks for 0.25 or less ON THE PHONE: this does not show that.',
        );
      File('$folder/report.txt').writeAsStringSync(report.toString());
      // ignore: avoid_print
      print(report);
    },
    skip: skip,
    timeout: const Timeout(Duration(minutes: 20)),
  );
}
