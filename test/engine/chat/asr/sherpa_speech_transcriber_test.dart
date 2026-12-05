// The transcriber with the real worker isolate and a fake engine.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:speech_coach/core/contracts/live_recognition.dart';
import 'package:speech_coach/core/models/audio_clip.dart';
import 'package:speech_coach/core/models/segment.dart';
import 'package:speech_coach/engine/audio/wav.dart';
import 'package:speech_coach/engine/chat/asr/recognition_engine.dart';
import 'package:speech_coach/engine/chat/asr/recognition_worker.dart';
import 'package:speech_coach/engine/chat/asr/sherpa_engine.dart';
import 'package:speech_coach/engine/chat/asr/sherpa_speech_transcriber.dart';
import 'package:speech_coach/engine/chat/chat_errors.dart';

import 'blocks.dart';
import 'fake_engine.dart';

final _files = MoonshineFiles.inDirectory('/models');
final _modelError = throwsA(isA<ChatModelException>());

SherpaSpeechTranscriber _transcriber({
  MoonshineFiles? files,
  RecognitionEngineOpener opener = openFakeEngine,
  bool onPhone = true,
}) {
  final t = SherpaSpeechTranscriber(
    locate: () async => onPhone ? files ?? _files : null,
    opener: opener,
  );
  addTearDown(t.dispose);
  return t;
}

void main() {
  test('names the model files', () {
    expect(_files.preprocessor, '/models/preprocess.onnx');
    expect(_files.encoder, '/models/encode.int8.onnx');
    expect(_files.uncachedDecoder, '/models/uncached_decode.int8.onnx');
    expect(_files.cachedDecoder, '/models/cached_decode.int8.onnx');
    expect(_files.tokens, '/models/tokens.txt');
  });

  test('recognises region by region while recording', () async {
    final transcriber = _transcriber();
    expect(await transcriber.isAvailable(), isTrue);
    await Future.wait([transcriber.load(), transcriber.load()]);
    final session = transcriber.startSession();
    final partial = <String>[];
    session.partialText.listen(partial.add);
    session
      ..add(speech(640, value: 0.5))
      ..add(silence(640))
      ..add(speech(320, value: 0.25))
      ..add(silence(100));
    final transcript = await session.finish();
    expect(transcript.regions, hasLength(2));
    // 640 ms of speech and the padding after it; then 320 ms with the padding before
    // it and the 128 ms of silence there were after it.
    expect(transcript.regions.map((r) => r.text), ['790@50', '598@25']);
    expect(transcript.text, '790@50 598@25');
    await pumpEventQueue();
    expect(partial, ['790@50', '790@50 598@25']);
    // Nothing more is taken once finished.
    session.add(speech(640));
    expect((await session.finish()).regions, hasLength(2));
  });

  test('hears nothing in silence', () async {
    final transcriber = _transcriber();
    await transcriber.load();
    final session = transcriber.startSession()..add(silence(2000));
    expect((await session.finish()).regions, isEmpty);
    expect((await transcriber.startSession().finish()).regions, isEmpty);
  });

  test('without a voice detector recognises the whole recording', () async {
    final transcriber = _transcriber();
    await transcriber.load();
    final session = transcriber.startSession()
      ..add(LiveAudioBlock(Float32List(16000 * 15)..fillRange(0, 100, 0.5)))
      ..add(LiveAudioBlock(Float32List(16000 * 10)..fillRange(0, 100, 0.25)));
    final transcript = await session.finish();
    expect(transcript.regions.map((r) => r.region.duration.inSeconds), [20, 5]);
  });

  test('drops a cancelled recording', () async {
    final transcriber = _transcriber();
    await transcriber.load();
    final session = transcriber.startSession();
    final partial = <String>[];
    session.partialText.listen(partial.add);
    session
      ..add(speech(640))
      ..add(silence(640))
      ..cancel()
      ..add(speech(640));
    expect((await session.finish()).regions, isEmpty);
    await pumpEventQueue();
    expect(partial, isEmpty);
  });

  test('reports a recognition failure on finish', () async {
    final transcriber = _transcriber();
    await transcriber.load();
    final session = transcriber.startSession()
      ..add(speech(640, value: 1))
      ..add(silence(640))
      ..add(speech(640))
      ..add(silence(640));
    await expectLater(session.finish(), _modelError);
  });

  test('recognises a finished clip, cutting long regions', () async {
    final dir = Directory.systemTemp.createTempSync('chat_asr');
    addTearDown(() => dir.deleteSync(recursive: true));
    final samples = Float32List(16000 * 30)..fillRange(0, 16000 * 30, 0.5);
    final file = File('${dir.path}/a.wav')
      ..writeAsBytesSync(encodeWav(samples));
    final clip = AudioClip(
      path: file.path,
      duration: const Duration(seconds: 30),
    );
    final transcriber = _transcriber();
    await transcriber.load();
    final transcript = await transcriber.transcribeClip(clip, const [
      Segment(start: Duration.zero, end: Duration(seconds: 25)),
      Segment(start: Duration(seconds: 29), end: Duration(seconds: 40)),
      Segment(start: Duration(seconds: 31), end: Duration(seconds: 32)),
    ]);
    // The last region lies outside the clip; very short audio would be padded.
    expect(transcript.regions.map((r) => r.text), [
      '20000@50',
      '5000@50',
      '1000@50',
      '',
    ]);

    await expectLater(
      transcriber.transcribeClip(
        clip.copyWith(path: '${dir.path}/gone.wav'),
        const [],
      ),
      _modelError,
    );
    File('${dir.path}/b.wav')
        .writeAsBytesSync(encodeWav(Float32List(8000), sampleRate: 8000));
    await expectLater(
      transcriber.transcribeClip(
        clip.copyWith(path: '${dir.path}/b.wav'),
        const [],
      ),
      _modelError,
    );
  });

  test('pads very short audio', () async {
    final worker = await RecognitionWorker.spawn(openFakeEngine);
    await worker.load(_files);
    expect(
      await worker.decode(Float32List(10)..fillRange(0, 10, 0.5)),
      '500@50',
    );
    await worker.close();
    await worker.close();
    await expectLater(worker.decode(Float32List(1)), _modelError);
  });

  test('cannot start without a model', () async {
    final missing = _transcriber(onPhone: false);
    expect(await missing.isAvailable(), isFalse);
    await expectLater(missing.load(), _modelError);
    expect(missing.startSession, _modelError);
    await expectLater(
      missing.transcribeClip(
        const AudioClip(path: 'x', duration: Duration.zero),
        const [],
      ),
      _modelError,
    );
  });

  test('a damaged model fails to load and can be tried again', () async {
    final broken = _transcriber(opener: openBrokenEngine);
    await expectLater(broken.load(), _modelError);
    await expectLater(broken.load(), _modelError);
    await broken.unload();
  });

  test('can be unloaded and loaded again, but not after dispose', () async {
    final transcriber = _transcriber();
    await transcriber.load();
    await transcriber.unload();
    expect(transcriber.startSession, _modelError);
    await transcriber.load();
    transcriber.startSession().cancel();
    await transcriber.dispose();
    await expectLater(transcriber.load(), _modelError);
  });

  group('a worker that stops answering', () {
    final loud = Float32List(8000)..fillRange(0, 8000, 1);
    final quiet = Float32List(8000)..fillRange(0, 8000, 0.5);

    test('dying fails every waiting call and later ones', () async {
      final worker = await RecognitionWorker.spawn(openExitingEngine);
      await worker.load(_files);
      final first = worker.decode(loud);
      final second = worker.decode(quiet);
      await Future.wait([
        expectLater(first, _modelError),
        expectLater(second, _modelError),
      ]);
      expect(worker.isAlive, isFalse);
      await expectLater(worker.decode(quiet), _modelError);
      await worker.close();
    });

    test('hanging on audio times out', () async {
      final worker = await RecognitionWorker.spawn(
        openStuckEngine,
        timeout: const Duration(milliseconds: 300),
      );
      await worker.load(_files);
      await expectLater(worker.decode(loud), _modelError);
      expect(worker.isAlive, isFalse);
    });

    test('hanging on close does not hang the caller', () async {
      final worker = await RecognitionWorker.spawn(
        openStuckEngine,
        timeout: const Duration(milliseconds: 300),
      );
      await worker.load(_files);
      final watch = Stopwatch()..start();
      await worker.close();
      expect(watch.elapsed, lessThan(const Duration(seconds: 2)));
      expect(worker.isAlive, isFalse);
    });

    test('each queued call gets its own time', () async {
      final worker = await RecognitionWorker.spawn(
        openSlowEngine,
        timeout: const Duration(milliseconds: 900),
      );
      await worker.load(_files);
      // Six of 250 ms: more than the timeout altogether, less each.
      final all = [for (var i = 0; i < 6; i++) worker.decode(quiet)];
      expect(await Future.wait(all), hasLength(6));
      await worker.close();
    });

    test('is replaced by the next load', () async {
      final transcriber = _transcriber(opener: openExitingEngine);
      await transcriber.load();
      final dying = transcriber.startSession()
        ..add(speech(640, value: 1))
        ..add(silence(640));
      await expectLater(dying.finish(), _modelError);
      await transcriber.load();
      final session = transcriber.startSession()
        ..add(speech(640, value: 0.5))
        ..add(silence(640));
      expect((await session.finish()).regions, hasLength(1));
    });
  });

  test('a load overtaken by an unload still ends up loaded', () async {
    final transcriber = _transcriber();
    final loading = transcriber.load();
    final unloading = transcriber.unload();
    await Future.wait([loading, unloading]);
    final session = transcriber.startSession()
      ..add(speech(640, value: 0.5))
      ..add(silence(640));
    expect((await session.finish()).regions, hasLength(1));
  });

  test('sherpa is not started when a model file is missing', () {
    expect(
      () => SherpaRecognitionEngine.opener(_files),
      throwsA(isA<FileSystemException>()),
    );
  });
}
