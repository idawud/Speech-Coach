// Builds analysis inputs for tests.
import 'package:speech_coach/core/models/segment.dart';
import 'package:speech_coach/engine/chat/analysis/metrics_calculator.dart';
import 'package:speech_coach/engine/chat/asr/speech_transcriber.dart';

/// An answer whose recognition regions hold [texts] and whose speech is at [speech]
/// (start and end in milliseconds).
TurnInput turn(
  List<String> texts, {
  required List<(int, int)> speech,
  int latencyMs = 0,
}) => TurnInput(
  transcript: Transcript([
    for (final text in texts)
      TranscribedRegion(
        region: const Segment(start: Duration.zero, end: Duration(seconds: 1)),
        text: text,
      ),
  ]),
  speech: [
    for (final (start, end) in speech)
      Segment(
        start: Duration(milliseconds: start),
        end: Duration(milliseconds: end),
      ),
  ],
  openingLatency: Duration(milliseconds: latencyMs),
);
