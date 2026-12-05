// Recognition engines for tests, usable from the worker isolate: they say how long
// the audio was and how loud.
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:speech_coach/engine/chat/asr/recognition_engine.dart';

/// `milliseconds@loudest sample x 100`.
class FakeEngine implements RecognitionEngine {
  FakeEngine(this.files);

  final MoonshineFiles files;

  @override
  String decode(Float32List samples) {
    // A very loud sample stands for audio the model cannot take.
    if (samples.any((s) => s > 0.95)) throw StateError('too loud');
    // Pure silence is heard as nothing.
    if (samples.every((s) => s == 0)) return '';
    final level = (samples.reduce((a, b) => a > b ? a : b) * 100).round();
    return '${samples.length ~/ 16}@$level';
  }

  @override
  void free() {}
}

RecognitionEngine openFakeEngine(MoonshineFiles files) => FakeEngine(files);

RecognitionEngine openBrokenEngine(MoonshineFiles files) =>
    throw const FormatException('damaged model');

/// Takes the isolate down on very loud audio, as a crash would.
class _ExitingEngine extends FakeEngine {
  _ExitingEngine(super.files);

  @override
  String decode(Float32List samples) {
    if (samples.any((s) => s > 0.95)) Isolate.exit();
    return super.decode(samples);
  }
}

RecognitionEngine openExitingEngine(MoonshineFiles files) =>
    _ExitingEngine(files);

/// Hangs on very loud audio, and when freed.
class _StuckEngine extends FakeEngine {
  _StuckEngine(super.files);

  static const _hang = Duration(seconds: 3);

  @override
  String decode(Float32List samples) {
    if (samples.any((s) => s > 0.95)) sleep(_hang);
    return super.decode(samples);
  }

  @override
  void free() => sleep(_hang);
}

RecognitionEngine openStuckEngine(MoonshineFiles files) => _StuckEngine(files);

/// Takes a while over each piece of audio.
class _SlowEngine extends FakeEngine {
  _SlowEngine(super.files);

  @override
  String decode(Float32List samples) {
    sleep(const Duration(milliseconds: 250));
    return super.decode(samples);
  }
}

RecognitionEngine openSlowEngine(MoonshineFiles files) => _SlowEngine(files);
