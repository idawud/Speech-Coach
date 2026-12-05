// Word error rate between a hand transcript and a recognised one.
import 'dart:math';

import 'package:speech_coach/engine/chat/analysis/lexicons.dart';
import 'package:speech_coach/engine/chat/analysis/tokens.dart';

/// Counts from the cheapest alignment of two token lists.
class WordErrors {
  const WordErrors({
    required this.referenceWords,
    required this.substitutions,
    required this.deletions,
    required this.insertions,
    required this.referenceFillers,
    required this.foundFillers,
    required this.recognisedFillers,
  });

  final int referenceWords, substitutions, deletions, insertions;

  /// "um", "uh" and the like: in the hand transcript, those of them recognised as a
  /// filler in the same place, and all fillers in the recognised text.
  final int referenceFillers, foundFillers, recognisedFillers;

  int get errors => substitutions + deletions + insertions;

  /// Errors per reference word.
  double get rate => referenceWords == 0 ? 0 : errors / referenceWords;

  WordErrors operator +(WordErrors o) => WordErrors(
    referenceWords: referenceWords + o.referenceWords,
    substitutions: substitutions + o.substitutions,
    deletions: deletions + o.deletions,
    insertions: insertions + o.insertions,
    referenceFillers: referenceFillers + o.referenceFillers,
    foundFillers: foundFillers + o.foundFillers,
    recognisedFillers: recognisedFillers + o.recognisedFillers,
  );

  static const none = WordErrors(
    referenceWords: 0,
    substitutions: 0,
    deletions: 0,
    insertions: 0,
    referenceFillers: 0,
    foundFillers: 0,
    recognisedFillers: 0,
  );
}

/// Compares [recognised] with [reference], tokenised as the app's analysis does.
/// Spellings of a vocal filler ("um", "erm", "uh") count as the same word. With
/// [ignoreFillers], they are removed from both sides first.
WordErrors wordErrors(
  String reference,
  String recognised, {
  bool ignoreFillers = false,
}) {
  List<String> words(String text) => [
    for (final t in tokenize(text))
      if (!vocalFillers.contains(t)) t else if (!ignoreFillers) 'um',
  ];
  final r = words(reference);
  final h = words(recognised);
  final cost = [
    for (var i = 0; i <= r.length; i++)
      List<int>.generate(
        h.length + 1,
        (j) => i == 0
            ? j
            : j == 0
            ? i
            : 0,
      ),
  ];
  for (var i = 1; i <= r.length; i++) {
    for (var j = 1; j <= h.length; j++) {
      cost[i][j] = min(
        cost[i - 1][j - 1] + (r[i - 1] == h[j - 1] ? 0 : 1),
        min(cost[i - 1][j], cost[i][j - 1]) + 1,
      );
    }
  }
  var s = 0, d = 0, n = 0, found = 0;
  var i = r.length, j = h.length;
  while (i > 0 || j > 0) {
    if (i > 0 &&
        j > 0 &&
        cost[i][j] == cost[i - 1][j - 1] + (r[i - 1] == h[j - 1] ? 0 : 1)) {
      if (r[i - 1] != h[j - 1]) {
        s++;
      } else if (r[i - 1] == 'um') {
        found++;
      }
      i--;
      j--;
    } else if (i > 0 && cost[i][j] == cost[i - 1][j] + 1) {
      d++;
      i--;
    } else {
      n++;
      j--;
    }
  }
  return WordErrors(
    referenceWords: r.length,
    substitutions: s,
    deletions: d,
    insertions: n,
    referenceFillers: r.where((w) => w == 'um').length,
    foundFillers: found,
    recognisedFillers: h.where((w) => w == 'um').length,
  );
}
