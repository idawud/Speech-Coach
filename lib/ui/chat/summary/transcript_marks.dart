/// Which characters of an answer are fillers, hedges or repetitions, found with the
/// same word rules the figures are counted with.
library;

import '../../../engine/chat/analysis/lexicons.dart';
import '../../../engine/chat/analysis/tokens.dart';

/// What is underlined.
enum TranscriptMark {
  /// "um", "basically" and the like.
  filler,

  /// A word or phrase said twice in a row.
  repetition,

  /// A softening word or phrase.
  hedge,
}

/// A piece of the text, marked or not.
typedef MarkedText = ({String text, TranscriptMark? mark});

final RegExp _word = RegExp("[A-Za-z0-9'’]+");

/// [body] cut into marked and unmarked pieces, in order. A word that is more than
/// one thing takes the first of filler, repetition, hedge.
List<MarkedText> markTranscript(String body) {
  // Where each token of the analysis sits in [body].
  final spans = [
    for (final m in _word.allMatches(body))
      if (tokenize(m[0]!).isNotEmpty) (m.start, m.end),
  ];
  final tokens = tokenize(body);
  if (spans.length != tokens.length) return [(text: body, mark: null)];

  final marks = List<TranscriptMark?>.filled(tokens.length, null);
  void put(Iterable<TokenSpan> found, TranscriptMark mark) {
    for (final span in found) {
      for (var i = span.start; i < span.end; i++) {
        marks[i] ??= mark;
      }
    }
  }

  put([
    for (final (i, t) in tokens.indexed)
      if (vocalFillers.contains(t)) TokenSpan(i, i + 1),
    ...lexicalFillers.find(tokens),
  ], TranscriptMark.filler);
  put(findRepetitions(tokens), TranscriptMark.repetition);
  put(hedges.find(tokens), TranscriptMark.hedge);

  final out = <MarkedText>[];
  var at = 0;
  var i = 0;
  while (i < tokens.length) {
    final mark = marks[i];
    if (mark == null) {
      i++;
      continue;
    }
    var j = i;
    while (j + 1 < tokens.length && marks[j + 1] == mark) {
      j++;
    }
    final start = spans[i].$1, end = spans[j].$2;
    if (start > at) out.add((text: body.substring(at, start), mark: null));
    out.add((text: body.substring(start, end), mark: mark));
    at = end;
    i = j + 1;
  }
  if (at < body.length) out.add((text: body.substring(at), mark: null));
  return out;
}
