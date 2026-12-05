// Which words are underlined.
import 'package:flutter_test/flutter_test.dart';
import 'package:speech_coach/ui/chat/summary/transcript_marks.dart';

List<(String, TranscriptMark?)> _marks(String body) => [
  for (final piece in markTranscript(body)) (piece.text, piece.mark),
];

void main() {
  test('fillers, repetitions and hedges, keeping every character', () {
    const body = 'Um, I think we we should, you know, wait.';
    expect(_marks(body), [
      ('Um', TranscriptMark.filler),
      (', ', null),
      ('I think', TranscriptMark.hedge),
      (' ', null),
      ('we', TranscriptMark.repetition),
      (' we should, ', null),
      ('you know', TranscriptMark.filler),
      (', wait.', null),
    ]);
    expect(markTranscript(body).map((p) => p.text).join(), body);
  });

  test('nothing to mark', () {
    expect(_marks('We should wait.'), [('We should wait.', null)]);
    expect(_marks(''), isEmpty);
  });

  test('curly apostrophes and quotes keep their places', () {
    const body = "I’m not sure 'maybe' ''";
    expect(markTranscript(body).map((p) => p.text).join(), body);
    // Neighbouring phrases of one kind are underlined together.
    expect(_marks(body).first, ("I’m not sure 'maybe'", TranscriptMark.hedge));
  });
}
