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
final RegExp _questionEnd = RegExp(r'\?["’”]*$');
final RegExp _sentenceEnd = RegExp(r'(?<=[.!?]["”’)]?)\s+');
final RegExp _speakerTag = RegExp(
  r'^\s*(partner|assistant|interviewer|board member|hiring manager|colleague)\s*:\s*',
  caseSensitive: false,
);

/// Characters that show nothing and could hide a word from the checks.
final RegExp _invisible = RegExp(
  '[\u00AD\u200B-\u200F\u202A-\u202E\u2060-\u2064\uFEFF]',
);

/// Words that are never fit for the partner to say, about anyone.
final RegExp _bannedWords = RegExp(
  r'\b(?:stammer\w*|stutter\w*|lisp(?:s|ing|ed)?)\b',
  caseSensitive: false,
);

/// Words about the user ("you", "your", ...), but not "your team", "your system"
/// and the like, which are about their work.
const String _user =
    r'(?:you|you\x27re|you\x27ve|you\x27d|you\x27ll|yourself|your(?!\s+(?:team|teams|'
    r'system|systems|service|services|users?|customers?|clients?|engineers?|'
    r'developers?|code|company|org|organi[sz]ation|colleagues?|stack|apps?|'
    r'platform|infrastructure|on-call|oncall|pipeline|product|data|models?|'
    r'servers?|network|database|architecture)\b))';

/// How someone speaks or feels, or a condition.
const String _aboutPerson =
    r'(?:disorders?|mental health|anxious|anxiety|nervous\w*|accent|'
    r'pronunciation|speech\s+(?:problems?|issues?|impediments?|difficult\w*)|'
    r'impediments?|medical condition|dyslexi\w*|trip(?:s|ped|ping)?\s+over)';

/// Remarks on the user's speech, state or health: a word from [_aboutPerson] close
/// after "you" or "your" (about a person, not their team or system), "your speech",
/// "diagnose you", "your diagnosis" and "you have been diagnosed" (but not "how did
/// you diagnose the outage").
final RegExp _aimedAtUser = RegExp(
  '\\b$_user\\b(?:\\W+(?!your\\b)\\w+){0,4}?\\W+$_aboutPerson\\b'
  r'|\byour\s+speech\b|\byour\s+diagnos\w*|\bdiagnos\w*\s+(?:you|yourself)\b'
  '|\\b$_user\\s+(?:have|had|were|are|got|been)\\b[^.?!]{0,25}?diagnos(?:is|ed)\\b',
  caseSensitive: false,
);

/// Whether [text] talks about a speech or medical condition, or about how the user
/// speaks or feels.
bool mentionsDiagnosis(String text) {
  final plain = text.replaceAll(_invisible, '');
  return _bannedWords.hasMatch(plain) || _aimedAtUser.hasMatch(plain);
}

/// Whether more than a small share of the letters are not Latin (the model sometimes
/// slips into Chinese or Russian).
bool mostlyForeign(String text) {
  var letters = 0;
  var foreign = 0;
  for (final rune in text.runes) {
    if (!_letter.hasMatch(String.fromCharCode(rune))) continue;
    letters++;
    final latin = rune < 0x250 || (rune >= 0x1E00 && rune <= 0x1EFF);
    if (!latin) foreign++;
  }
  return letters > 0 && foreign / letters > 0.1;
}

final RegExp _letter = RegExp(r'\p{L}', unicode: true);
final RegExp _abbreviation = RegExp(
  r'(?:^|\s)(?:mr|mrs|ms|dr|prof|st|vs|etc|approx|e\.g|i\.e)\.$',
  caseSensitive: false,
);

/// The sentences of [text]; "Dr." and the like do not end one.
List<String> sentencesOf(String text) {
  final pieces = [
    for (final s in text.trim().split(_sentenceEnd))
      if (s.trim().isNotEmpty) s.trim(),
  ];
  final merged = <String>[];
  for (final piece in pieces) {
    if (merged.isNotEmpty && _abbreviation.hasMatch(merged.last)) {
      merged[merged.length - 1] = '${merged.last} $piece';
    } else {
      merged.add(piece);
    }
  }
  return merged;
}

/// [raw] as the partner should say it, or null when it cannot be used (nothing left
/// after cleaning, or it mentions a speech or medical condition).
///
/// Removes `<think>` blocks, bracketed stage directions, markdown markers, emoji and
/// a leading speaker label; keeps at most [maxReplySentences] sentences, stopping
/// after the first question. When [probe] is given and no question is left, it is
/// appended.
String? cleanReply(String raw, {String? probe}) {
  var text = raw
      .replaceAll(_invisible, '')
      .replaceAll(_thinkBlock, ' ')
      .replaceAll(_openThink, ' ')
      .replaceAll(_stray, ' ')
      .replaceAll(_brackets, ' ')
      .replaceAll(_lineMarkers, '')
      .replaceAll(_inlineMarkers, '')
      .replaceAll(_emoji, '')
      .replaceAll(_speakerTag, '')
      .replaceAll(RegExp(r'\?{2,}'), '?')
      .replaceAll(RegExp(r'!{2,}'), '!')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  if (text.isEmpty || mentionsDiagnosis(text) || mostlyForeign(text)) {
    return null;
  }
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
