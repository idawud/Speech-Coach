// Spike S4 (docs/chat-plan.md): the filler and repeated-sound rules against the
// owner's own recordings with hand labels. Skipped unless CHAT_S4_DIR names a
// folder of recordings. Each has a label file of the same name ending .labels.json:
//
//   {"fillers": [{"startMs": 1200, "endMs": 1550}],
//    "repetitions": [{"startMs": 5300, "endMs": 6100}]}
//
// `fillers` are every "um", "uh", "er" and "mm" said (without a word attached);
// `repetitions` are every place the same sound was said at least three times in a
// row (read them out loud on purpose: ba-ba-ba, or "s-s-s-so" if you can do it
// naturally). Times are from the start of the recording.
//
//   CHAT_S4_DIR=C:/path/to/clips \
//   CHAT_S4_MODEL=C:/path/to/full-model.onnx CHAT_S4_VOCAB=C:/path/to/full-vocab.json \
//   flutter test test/engine/chat/patterns/spike_s4_test.dart
//
// Run it on Linux or WSL (on Windows, A2's loader hands ONNX Runtime a UTF-8 path that
// the Windows library misreads, so the phoneme model cannot load). Needs ffmpeg, the cached Chat speech model (tools/models/chat/fetch.py) and a
// phoneme model (the light one is `.model-cache/<sha>` after tools/ci/fetch_models.py;
// see docs/handoff/chat-phase5.md). The report is printed and written to
// report.txt in that folder, which stays outside git.
import 'dart:convert';
import 'dart:ffi' as ffi;
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:speech_coach/core/models/enums.dart';
import 'package:speech_coach/core/models/audio_clip.dart';
import 'package:speech_coach/engine/audio/vad.dart';
import 'package:speech_coach/engine/audio/wav.dart';
import 'package:speech_coach/engine/chat/analysis/lexicons.dart';
import 'package:speech_coach/engine/chat/analysis/phoneme_events.dart';
import 'package:speech_coach/engine/chat/analysis/tokens.dart';
import 'package:speech_coach/engine/chat/analysis/speech_patterns.dart';
import 'package:speech_coach/engine/chat/asr/recognition_engine.dart';
import 'package:speech_coach/engine/chat/asr/sherpa_speech_transcriber.dart';
import 'package:speech_coach/engine/chat/patterns/turn_pattern_source.dart';
import 'package:speech_coach/engine/runtime/ctc_session.dart';
import 'package:speech_coach/engine/runtime/model_files.dart';
import 'package:speech_coach/engine/runtime/model_manifest.dart';
import 'package:speech_coach/engine/runtime/onnx_phoneme_recognizer.dart';

import '../../runtime/helpers/fakes.dart';
import '../asr/host.dart';
import 's4_measure.dart';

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

String _ort(String libraryDirectory) =>
    '$libraryDirectory/${Platform.isWindows ? 'onnxruntime.dll' : 'libonnxruntime.so'}';

/// An opener for the phoneme model's isolate that uses sherpa's ONNX Runtime, as
/// the app does on Android.
CtcSessionOpener _opener(String libraryDirectory) => (modelPath) {
  if (Platform.isWindows) ffi.DynamicLibrary.open(_ort(libraryDirectory));
  return OrtCtcModelSession.open(
    modelPath,
    libraryPath: _ort(libraryDirectory),
    threads: 4,
  );
};

List<Span> _labels(Map<String, dynamic> json, String key) => [
  for (final l in (json[key] as List<dynamic>? ?? const []))
    Span((l as Map<String, dynamic>)['startMs'] as int, l['endMs'] as int),
];

String _pct(double v) => '${(v * 100).toStringAsFixed(1)}%';

void main() {
  final folder = Platform.environment['CHAT_S4_DIR'];
  final model = Platform.environment['CHAT_S4_MODEL'];
  final vocab = Platform.environment['CHAT_S4_VOCAB'];
  final library = sherpaLibraryDirectory();
  final asrModel = cachedAsrModelDirectory();
  final skip = folder == null
      ? 'set CHAT_S4_DIR to run'
      : Platform.isWindows
      ? 'run on Linux or WSL: the model loader passes its path to ONNX '
            'Runtime as UTF-8, which the Windows build misreads'
      : model == null || vocab == null
      ? 'set CHAT_S4_MODEL and CHAT_S4_VOCAB'
      : library == null || asrModel == null
      ? 'needs the cached chat model and a sherpa desktop library'
      : null;

  test(
    'S4: fillers and repeated sounds against hand labels',
    () async {
      final recordings = [
        for (final f in Directory(folder!).listSync().whereType<File>())
          if (_audio.contains(f.path.split('.').last.toLowerCase())) f,
      ]..sort((a, b) => a.path.compareTo(b.path));
      expect(recordings, isNotEmpty, reason: 'no recordings in $folder');

      final work = Directory.systemTemp.createTempSync('chat_s4_');
      addTearDown(() => work.deleteSync(recursive: true));
      final asr = SherpaSpeechTranscriber(
        locate: () async => MoonshineFiles.inDirectory(asrModel!),
        opener: hostOpener(library!),
      );
      addTearDown(asr.dispose);
      await asr.load();
      final vad = hostVad(library);
      final recognizer = OnnxPhonemeRecognizer(
        root: Directory('${work.path}/models'),
        manifest: ModelManifest.empty,
        light: DirectoryLightModel(ModelFiles(model!, vocab!)),
        transport: InMemoryTransport(),
        network: FakeNetwork(),
        deviceInfo: FakeDeviceInfo(),
        opener: _opener(library),
      );
      addTearDown(recognizer.dispose);
      await recognizer.load(ModelTier.light);

      final report = StringBuffer();
      final fillers = <Agreement>[], repeats = <Agreement>[];
      var syllables = 0;
      for (final file in recordings) {
        final name = file.uri.pathSegments.last;
        final stem = file.path.substring(0, file.path.lastIndexOf('.'));
        final labelFile = File('$stem.labels.json');
        expect(
          labelFile.existsSync(),
          isTrue,
          reason: 'missing ${labelFile.path}',
        );
        final labels =
            jsonDecode(labelFile.readAsStringSync()) as Map<String, dynamic>;

        final wav = '${work.path}/$name.16k.wav';
        final converted = Process.runSync('ffmpeg', [
          '-y', '-loglevel', 'error', '-i', file.absolute.path, //
          '-ac', '1', '-ar', '16000', '-c:a', 'pcm_s16le', wav,
        ]);
        expect(converted.exitCode, 0, reason: '${converted.stderr}');
        final audio = decodeWav(File(wav).readAsBytesSync());

        final transcript = await recogniseLive(asr, vad, audio.samples);
        final probabilities = await vad.analyse(audio.samples);
        final speech = speechSegmentsFromProbabilities(
          probabilities,
          clipDuration: audio.duration,
          settings: const VadSettings(pad: Duration.zero),
        );
        // The same code as the app, so long clips are run in pieces here too.
        final events = await PhonemeEventSource(recognizer)
            .eventsFor(AudioClip(path: wav, duration: audio.duration));
        expect(events, isNotNull, reason: 'the phoneme model failed on $name');

        // As the app counts them: only the regions the recogniser wrote nothing
        // for are extra fillers, so those are the predictions, and a hand label
        // that the recogniser already wrote down as "um" is not asked of the rule.
        final foundFillers = [
          for (final r in findFillerRegions(
            events: events!,
            speech: speech,
            transcript: transcript,
          ))
            if (r.missed) r,
        ];
        final written = spansOf([
          for (final t in transcript.regions)
            if (tokenize(t.text).any(vocalFillers.contains)) t.region,
        ]);
        final foundRepeats = findSoundRepetitions(events);
        final f = agree(spansOf([for (final r in foundFillers) r.region]), [
          for (final l in _labels(labels, 'fillers'))
            if (!written.any(l.overlaps)) l,
        ]);
        final r = agree([
          for (final s in foundRepeats) Span(s.startMs, s.endMs),
        ], _labels(labels, 'repetitions'));
        fillers.add(f);
        repeats.add(r);
        syllables += countSyllables(events);
        report.writeln(
          '$name: fillers ${f.correct}/${f.predicted} right, '
          '${f.found}/${f.labelled} found; repeats ${r.correct}/${r.predicted} '
          'right, ${r.found}/${r.labelled} found',
        );
      }
      final f = Agreement.sum(fillers), r = Agreement.sum(repeats);
      final verdict = s4Verdict(
        fillers: f,
        repetitions: r,
        syllables: syllables,
      );
      report
        ..writeln()
        ..writeln(
          'Scored as the app counts: only fillers the recogniser wrote nothing '
          'for, against the hand labels it did not already write down.',
        )
        ..writeln(
          'Fillers: ${f.labelled} labels, precision ${_pct(f.precision)} (asks '
          '80%), recall ${_pct(f.recall)} (asks 60%): '
          '${verdict.fillers ? 'PASS' : 'FAIL'}',
        )
        ..writeln(
          'Repeated sounds: ${r.labelled} labels, '
          '${syllables == 0 ? 'n/a' : (r.falseAlarms * 100 / syllables).toStringAsFixed(2)} '
          'false alarms per 100 syllables (asks 0.5 or less), '
          '${_pct(r.recall)} caught (asks 50%): '
          '${verdict.repetitions ? 'PASS' : 'FAIL'}',
        )
        ..writeln('$syllables syllables in ${recordings.length} recordings.');
      if (!verdict.enough) {
        report.writeln(
          'FAIL: at least $minS4Labels labels of each kind are needed (this run '
          'has ${f.labelled} fillers and ${r.labelled} repeated sounds).',
        );
      }
      report.writeln(
        verdict.fillers && verdict.repetitions
            ? 'Both pass: kSpeechPatternDetectionValidated may be set to true.'
            : 'Not both passing: leave kSpeechPatternDetectionValidated false.',
      );
      File('$folder/report.txt').writeAsStringSync(report.toString());
      // ignore: avoid_print
      print(report);
    },
    skip: skip,
    timeout: const Timeout(Duration(minutes: 30)),
  );
}
