// Recognition engines for tests, usable from the worker isolate: they say how long
// the audio was and how loud.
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
