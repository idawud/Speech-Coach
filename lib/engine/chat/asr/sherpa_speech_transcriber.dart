/// [SpeechTranscriber] with a Moonshine model on sherpa-onnx, in a worker isolate.
library;

import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../../../core/contracts/live_recognition.dart';
import '../../../core/models/audio_clip.dart';
import '../../../core/models/segment.dart';
import '../../audio/wav.dart';
import '../chat_errors.dart';
import 'recognition_engine.dart';
import 'recognition_worker.dart';
import 'region_segmenter.dart';
import 'sherpa_engine.dart';
import 'speech_transcriber.dart';

/// Id of the speech model, saved with each conversation (the `asr` model of
/// `assets/models/chat_manifest.json`).
const String asrModelId = 'moonshine-base-en-int8';

/// The samples of [region] in [samples] (a copy), clamped to the recording.
Float32List _slice(Float32List samples, int length, Segment region) {
  int at(Duration d) => min(
    length,
    max(0, d.inMicroseconds * chatSampleRate ~/ Duration.microsecondsPerSecond),
  );
  return samples.sublist(at(region.start), at(region.end));
}

/// Speech to text on the phone. Only durations are logged, never words.
class SherpaSpeechTranscriber implements SpeechTranscriber {
  /// Creates the transcriber. [locate] returns the model's files, or null when it is
  /// not on the phone.
  SherpaSpeechTranscriber({
    required this._locate,
    this._opener = SherpaRecognitionEngine.opener,
    this._timeout = recognitionTimeout,
  });

  final Future<MoonshineFiles?> Function() _locate;
  final RecognitionEngineOpener _opener;
  final Duration _timeout;
  Future<RecognitionWorker>? _worker;
  RecognitionWorker? _ready;
  bool _disposed = false;

  @override
  Future<bool> isAvailable() async => await _locate() != null;

  @override
  Future<void> load() async {
    if (_disposed) {
      throw const ChatModelException('Speech recognition was closed.');
    }
    // A worker that died or got stuck is replaced.
    if (_ready case final ready? when !ready.isAlive) {
      _ready = null;
      _worker = null;
    }
    final worker = _worker ??= _start();
    try {
      final loaded = await worker;
      // Unloaded while it was loading: that worker is on its way out.
      if (!identical(_worker, worker)) return await load();
      _ready = loaded;
    } on Object {
      if (identical(_worker, worker)) _worker = null;
      rethrow;
    }
  }

  Future<RecognitionWorker> _start() async {
    final files = await _locate();
    if (files == null) {
      throw const ChatModelException('The speech model is not on this phone.');
    }
    final watch = Stopwatch()..start();
    final worker = await RecognitionWorker.spawn(_opener, timeout: _timeout);
    try {
      await worker.load(files);
    } on Object {
      await worker.close();
      rethrow;
    }
    debugPrint('Chat ASR: model loaded in ${watch.elapsedMilliseconds} ms.');
    return worker;
  }

  RecognitionWorker get _loaded =>
      _ready ??
      (throw const ChatModelException('Speech recognition is not loaded.'));

  /// Recognises one piece of a recording.
  Future<String> _decode(RecognitionWorker worker, Float32List samples) async {
    if (samples.isEmpty) return '';
    final seconds = samples.length / chatSampleRate;
    final watch = Stopwatch()..start();
    final text = await worker.decode(samples);
    debugPrint(
      'Chat ASR: ${seconds.toStringAsFixed(1)} s recognised in '
      '${watch.elapsedMilliseconds} ms.',
    );
    return text;
  }

  @override
  TranscriptionSession startSession() {
    final worker = _loaded;
    return _SherpaSession((samples) => _decode(worker, samples));
  }

  @override
  Future<Transcript> transcribeClip(
    AudioClip clip,
    List<Segment> regions,
  ) async {
    final worker = _loaded;
    final Float32List samples;
    try {
      final audio = decodeWav(await File(clip.path).readAsBytes());
      if (audio.sampleRate != chatSampleRate) {
        throw FormatException('Expected 16 kHz, got ${audio.sampleRate} Hz');
      }
      samples = audio.samples;
    } on Exception catch (e) {
      throw ChatModelException('The recording could not be read: $e');
    }
    final out = <TranscribedRegion>[];
    for (final region in regions.expand(limitRegion)) {
      out.add(
        TranscribedRegion(
          region: region,
          text: await _decode(worker, _slice(samples, samples.length, region)),
        ),
      );
    }
    return Transcript(out);
  }

  @override
  Future<void> unload() async {
    final worker = _worker;
    _worker = null;
    _ready = null;
    if (worker == null) return;
    try {
      await (await worker).close();
    } on ChatModelException catch (e) {
      debugPrint('Chat ASR: unload ($e).');
    }
  }

  @override
  Future<void> dispose() async {
    _disposed = true;
    await unload();
  }
}

class _SherpaSession implements TranscriptionSession {
  _SherpaSession(this._decode);

  final Future<String> Function(Float32List samples) _decode;
  final _segmenter = RegionSegmenter();
  final _partial = StreamController<String>.broadcast();
  final _regions = <TranscribedRegion>[];

  /// The recording so far, growing; dropped when the session ends.
  Float32List _audio = Float32List(chatSampleRate * 10);
  int _length = 0;
  bool _scored = false;
  bool _ended = false;
  bool _cancelled = false;

  /// Recognition of earlier regions; each waits for the one before.
  Future<void> _queue = Future<void>.value();
  Object? _failure;

  @override
  void add(LiveAudioBlock block) {
    if (_ended) return;
    final needed = _length + block.samples.length;
    if (needed > _audio.length) {
      _audio = Float32List(max(needed, _audio.length * 2))
        ..setRange(0, _length, _audio);
    }
    _audio.setRange(_length, needed, block.samples);
    _length = needed;
    _scored |= block.speechProbabilities.isNotEmpty;
    _segmenter.feed(block).forEach(_recognise);
  }

  void _recognise(Segment region) {
    final samples = _slice(_audio, _length, region);
    _queue = _queue.then((_) async {
      if (_cancelled || _failure != null) return;
      try {
        final text = await _decode(samples);
        if (_cancelled) return;
        _regions.add(TranscribedRegion(region: region, text: text));
        if (text.isNotEmpty) _partial.add(Transcript(_regions).text);
      } on Object catch (e) {
        _failure = e;
      }
    });
  }

  @override
  Stream<String> get partialText => _partial.stream;

  @override
  Future<Transcript> finish() async {
    if (_cancelled) return const Transcript([]);
    final watch = Stopwatch()..start();
    if (!_ended) {
      _ended = true;
      if (_scored) {
        _segmenter.flush().forEach(_recognise);
      } else if (_length > 0) {
        // No voice detector: recognise the whole recording.
        limitRegion(
          Segment(
            start: Duration.zero,
            end: Duration(
              microseconds:
                  _length * Duration.microsecondsPerSecond ~/ chatSampleRate,
            ),
          ),
        ).forEach(_recognise);
      }
    }
    await _queue;
    _drop();
    debugPrint('Chat ASR: turn finished in ${watch.elapsedMilliseconds} ms.');
    if (_failure case final failure?) {
      throw failure is ChatModelException
          ? failure
          : ChatModelException('Speech recognition failed: $failure');
    }
    return Transcript(List.unmodifiable(_regions));
  }

  void _drop() {
    _audio = Float32List(0);
    _length = 0;
    if (!_partial.isClosed) _partial.close().ignore();
  }

  @override
  void cancel() {
    _cancelled = true;
    _ended = true;
    _drop();
  }
}
