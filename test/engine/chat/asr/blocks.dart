// Live audio blocks with chosen voice-detector probabilities.
import 'dart:typed_data';

import 'package:speech_coach/core/contracts/live_recognition.dart';

/// One chunk of the voice detector: 32 ms.
const int chunk = 512;

/// A block of [chunks] chunks, all with probability [p] and sample value [value].
LiveAudioBlock block(int chunks, double p, {double value = 0}) =>
    LiveAudioBlock(
      Float32List(chunks * chunk)..fillRange(0, chunks * chunk, value),
      speechProbabilities: List.filled(chunks, p),
    );

/// Chunks covering [ms] milliseconds, rounded up.
int chunksFor(int ms) => (ms / 32).ceil();

/// Speech for [ms] milliseconds.
LiveAudioBlock speech(int ms, {double value = 0.5}) =>
    block(chunksFor(ms), 0.9, value: value);

/// Silence for [ms] milliseconds.
LiveAudioBlock silence(int ms) => block(chunksFor(ms), 0.1);

/// The time [chunks] chunks take.
Duration chunkTime(int chunks) => Duration(milliseconds: chunks * 32);
