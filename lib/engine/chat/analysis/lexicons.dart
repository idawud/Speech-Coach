/// The word lists and word rules of docs/chat-plan.md. Pure Dart.
library;

import 'tokens.dart';

/// Hesitation sounds.
const Set<String> vocalFillers = {
  'um', 'umm', 'uh', 'uhh', 'er', 'erm', 'ah', 'hmm', 'mm', //
};

/// Filler words and phrases. "like" is deliberately not counted.
final PhraseList lexicalFillers = PhraseList(const [
  'basically', 'literally', 'actually', 'you know', 'i mean', //
]);

/// Softening words and phrases.
final PhraseList hedges = PhraseList(const [
  'i think',
  'i guess',
  'i suppose',
  'i feel like',
  'maybe',
  'perhaps',
  'probably',
  'possibly',
  'sort of',
  'kind of',
  'a bit',
  'a little bit',
  'just',
  'hopefully',
  "i'm not sure",
  "i don't know",
  'might',
  'could be',
  'somewhat',
  'fairly',
  'i would say',
]);

/// Words that add force without information.
const Set<String> intensifiers = {'very', 'really', 'quite', 'pretty'};

/// Phrases showing that a concrete example was given.
final PhraseList exampleMarkers = PhraseList(const [
  'for example',
  'for instance',
  'when i',
  'last year',
  'at my',
  'in my last', //
]);

/// Phrases that state a position.
final PhraseList pointMarkers = PhraseList(const [
  'i recommend',
  'my recommendation',
  "i'd recommend",
  'we should',
  'you should',
  'the answer is',
  'in short',
  'the short answer',
  'bottom line',
  'my view is',
  'the key',
  'the main',
  'the most important',
  'i believe',
  'my take',
]);

/// Openings that put something else before the point.
final PhraseList pointBlockers = PhraseList(const [
  "that's a good question",
  "that's a great question",
  'good question',
  'it depends',
  'so basically',
  'to be honest',
  'let me think',
]);

/// How many tokens a point marker may take to appear.
const int pointWindow = 30;

/// How many tokens are checked for a blocking opening.
const int blockerWindow = 8;

/// Words that may be said twice in a row without it being a repetition.
const Set<String> _naturalDoubles = {'had', 'that'};

/// Repeated words and phrases of one to three words: the span of the first copy of
/// each.
List<TokenSpan> findRepetitions(List<String> tokens) {
  final found = <TokenSpan>[];
  var i = 0;
  while (i < tokens.length) {
    var length = 0;
    for (var k = 1; k <= 3 && i + 2 * k <= tokens.length; k++) {
      if (k == 1 && _naturalDoubles.contains(tokens[i])) continue;
      var same = true;
      for (var j = 0; j < k; j++) {
        if (tokens[i + j] != tokens[i + k + j]) same = false;
      }
      if (same) {
        length = k;
        break;
      }
    }
    if (length == 0) {
      i++;
    } else {
      found.add(TokenSpan(i, i + length));
      i += length;
    }
  }
  return found;
}

/// Whether an answer leads with its point; null for an empty answer.
bool? leadsWithPoint(List<String> tokens) {
  if (tokens.isEmpty) return null;
  final first = tokens.first;
  // "well" only blocks as the very first word ("it works well" is fine).
  if (first == 'well') return false;
  if (pointBlockers.occursIn(tokens, limit: blockerWindow)) return false;
  return first == 'yes' ||
      first == 'no' ||
      pointMarkers.occursIn(tokens, limit: pointWindow);
}
