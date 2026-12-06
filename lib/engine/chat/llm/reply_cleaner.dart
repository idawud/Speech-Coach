/// Makes a model's reply fit to be spoken, or says that it cannot be. Pure Dart.
library;

/// Most sentences of a reply.
const int maxReplySentences = 3;

final RegExp _thinkBlock = RegExp(r'<think>.*?</think>', dotAll: true);
final RegExp _openThink = RegExp(r'<think>.*', dotAll: true);
final RegExp _stray = RegExp(r'</?think>');
final RegExp _brackets = RegExp(r'\[[^\]]*\]|\([^)]*\)');
final RegExp _lineMarkers = RegExp(
  r'^\s*(#{1,6}\s+|[-*•>]\s+|\d+[.)]\s+)',
  multiLine: true,
);
final RegExp _inlineMarkers = RegExp(r'[*_`~#|]+');
final RegExp _emoji = RegExp(
  '[\u{1F000}-\u{1FAFF}\u{2190}-\u{21FF}\u{2300}-\u{23FF}\u{2460}-\u{27BF}'
  '\u{2900}-\u{297F}\u{2B00}-\u{2BFF}\u{FE00}-\u{FE0F}\u{200D}\u{20E3}]',
  unicode: true,
);
final RegExp _terminalEnd = RegExp(r'[.!?]["’”)]*$');
final RegExp _questionEnd = RegExp(r'\?["’”)]*$');
final RegExp _sentenceEnd = RegExp(r'(?<=[.!?]["”’)]?)\s+');
final RegExp _speakerTag = RegExp(
  r'^\s*(partner|assistant|interviewer|board member|hiring manager|colleague)\s*:\s*',
  caseSensitive: false,
);

/// Words that would make the partner diagnose or label the speaker's speech or
/// health. A reply with one is thrown away.
final RegExp _diagnosis = RegExp(
  r'\b(stammer\w*|stutter\w*|disorders?|diagnos\w*|dyslexi\w*|lisping|'
  r'speech impediment|impediment|medical condition|mental health|anxiety disorder|'
  r'you (?:seem|appear|sound) (?:to )?(?:have|suffer)|you suffer)\b',
  caseSensitive: false,
);

/// Whether [text] talks about a speech or medical condition.
bool mentionsDiagnosis(String text) => _diagnosis.hasMatch(text);

/// The sentences of [text].
List<String> sentencesOf(String text) => [
  for (final s in text.trim().split(_sentenceEnd))
    if (s.trim().isNotEmpty) s.trim(),
];

/// [raw] as the partner should say it, or null when it cannot be used (nothing left
/// after cleaning, or it mentions a speech or medical condition).
///
/// Removes `<think>` blocks, bracketed stage directions, markdown markers, emoji and
/// a leading speaker label; keeps at most [maxReplySentences] sentences, stopping
/// after the first question. When [probe] is given and no question is left, it is
/// appended.
String? cleanReply(String raw, {String? probe}) {
  var text = raw
      .replaceAll(_thinkBlock, ' ')
      .replaceAll(_openThink, ' ')
      .replaceAll(_stray, ' ')
      .replaceAll(_brackets, ' ')
      .replaceAll(_lineMarkers, '')
      .replaceAll(_inlineMarkers, '')
      .replaceAll(_emoji, '')
      .replaceAll(_speakerTag, '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  if (text.isEmpty || mentionsDiagnosis(text)) return null;
  final kept = <String>[];
  for (final sentence in sentencesOf(text)) {
    if (kept.length == maxReplySentences) break;
    kept.add(sentence);
    if (_questionEnd.hasMatch(sentence)) break;
  }
  // A reply cut off by the token limit loses its unfinished last sentence.
  if (!_terminalEnd.hasMatch(kept.last)) {
    if (kept.length > 1) {
      kept.removeLast();
    } else {
      kept[0] = '${kept.first}.';
    }
  }
  text = kept.join(' ');
  if (!text.contains('?') && probe != null && probe.trim().isNotEmpty) {
    text = '$text ${probe.trim()}';
  }
  return text;
}
