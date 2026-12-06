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

/// Cyrillic and Greek letters that look like Latin ones, and what they look like.
const Map<String, String> _lookalikes = {
  'а': 'a',
  'е': 'e',
  'о': 'o',
  'р': 'p',
  'с': 'c',
  'х': 'x',
  'у': 'y',
  'і': 'i',
  'ј': 'j',
  'ѕ': 's',
  'к': 'k',
  'м': 'm',
  'н': 'h',
  'т': 't',
  'в': 'b',
  'ԁ': 'd',
  'ԛ': 'q',
  'ɡ': 'g',
  'А': 'A',
  'В': 'B',
  'Е': 'E',
  'К': 'K',
  'М': 'M',
  'Н': 'H',
  'О': 'O',
  'Р': 'P',
  'С': 'C',
  'Т': 'T',
  'Х': 'X',
  'І': 'I',
  'Ј': 'J',
  'Ѕ': 'S',
  'α': 'a',
  'ε': 'e',
  'ι': 'i',
  'κ': 'k',
  'ο': 'o',
  'ρ': 'p',
  'υ': 'u',
  'ν': 'v',
  'τ': 't',
  'χ': 'x',
  'γ': 'y',
  'Α': 'A',
  'Β': 'B',
  'Ε': 'E',
  'Ζ': 'Z',
  'Η': 'H',
  'Ι': 'I',
  'Κ': 'K',
  'Μ': 'M',
  'Ν': 'N',
  'Ο': 'O',
  'Ρ': 'P',
  'Τ': 'T',
  'Υ': 'Y',
  'Χ': 'X',
};

/// [text] with Cyrillic and Greek look-alike letters written as Latin ones, so that
/// "аccent" (Cyrillic а) is still found by the word checks.
String foldLookalikes(String text) {
  final out = StringBuffer();
  for (final c in text.split('')) {
    out.write(_lookalikes[c] ?? c);
  }
  return out.toString();
}

/// Whether [text] talks about a speech or medical condition, or about how the user
/// speaks or feels.
bool mentionsDiagnosis(String text) {
  final plain = foldLookalikes(text.replaceAll(_invisible, ''));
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

/// The cleaned text of [raw]: no `<think>` blocks, stage directions, markdown, emoji
/// or leading speaker label. With [partial] a bracket that is still open at the end is
/// cut off too (the reply is still being written).
String _clean(String raw, {bool partial = false}) {
  var text = raw
      .replaceAll(_invisible, '')
      .replaceAll(_thinkBlock, ' ')
      .replaceAll(_openThink, ' ')
      .replaceAll(_stray, ' ')
      .replaceAll(_brackets, ' ');
  if (partial) text = text.replaceAll(_openBracket, ' ');
  return text
      .replaceAll(_lineMarkers, '')
      .replaceAll(_inlineMarkers, '')
      .replaceAll(_emoji, '')
      .replaceAll(_speakerTag, '')
      .replaceAll(RegExp(r'\?{2,}'), '?')
      .replaceAll(RegExp(r'!{2,}'), '!')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}

final RegExp _openBracket = RegExp(r'\[[^\]]*$|\([^)]*$|<[a-z/]*$');

/// Whether [sentence] ends with a question mark.
bool endsWithQuestion(String sentence) =>
    _questionEnd.hasMatch(sentence.trim());

/// Whether [text] ends a sentence for certain: not after an abbreviation ("Dr.") or
/// a number ("3."), which may be followed by more of the same sentence.
bool endsSentenceForSure(String text) =>
    endsSentence(text) &&
    !_abbreviation.hasMatch(text.trim()) &&
    !_numberEnd.hasMatch(text.trim());

final RegExp _numberEnd = RegExp(r'\d\.$');

/// Whether [text] ends with the end of a sentence (. ! or ?).
bool endsSentence(String text) => _terminalEnd.hasMatch(text.trim());

/// [raw] as the partner should say it, or null when it cannot be used (nothing left
/// after cleaning, or it mentions a speech or medical condition).
///
/// Removes `<think>` blocks, bracketed stage directions, markdown markers, emoji and
/// a leading speaker label; keeps at most [maxReplySentences] sentences, stopping
/// after the first question. When [probe] is given and no question is left, it is
/// appended.
String? cleanReply(String raw, {String? probe}) {
  var text = _clean(raw);
  if (text.isEmpty || mentionsDiagnosis(text) || mostlyForeign(text)) {
    return null;
  }
  final kept = _keep(text);
  text = kept.join(' ');
  if (!text.contains('?') && probe != null && probe.trim().isNotEmpty) {
    text = '$text ${probe.trim()}';
  }
  return text;
}

/// The sentences of cleaned [text] that are kept: at most [maxReplySentences],
/// stopping after the first question, without an unfinished last sentence.
List<String> _keep(String text) {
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
  return kept;
}

/// Words and letters that must follow a sentence before it is let out: the checks
/// look at a few words around a mention ("you ... accent"), and a sentence that has
/// been spoken cannot be taken back.
const int _lookaheadWords = 6;
const int _lookaheadChars = 30;

/// Lets a reply out one sentence at a time while it is still being written.
///
/// A sentence is released only when it is complete, and only after the text up to
/// it and a few words beyond it have passed the same checks as [cleanReply] (no
/// remark on the speaker's speech, accent, health or feelings; mostly Latin
/// letters). It stops at the first question and at [maxReplySentences]. If a check
/// fails later, nothing more is released; [finish] then supplies the prepared
/// question, so the reply still ends with a question. Pure Dart.
class ReplyStreamer {
  final StringBuffer _raw = StringBuffer();
  final List<String> _released = [];
  bool _closed = false;
  bool _failedCheck = false;

  /// The sentences let out so far, in order.
  List<String> get released => List.unmodifiable(_released);

  /// Whether nothing more will be released (a question or the limit was reached, or a
  /// check failed).
  bool get isClosed => _closed;

  /// Whether the text so far failed a check.
  bool get failedCheck => _failedCheck;

  /// Whether the text so far, as written, ends with a question.
  bool get rawEndsWithQuestion => _rawQuestion.hasMatch(_raw.toString());

  static final RegExp _rawQuestion = RegExp(r'\?["’”]*\s*$');

  /// Takes the next piece of the reply; returns the sentences that may now be
  /// spoken.
  static final RegExp _unfinishedWord = RegExp(
    r"[\p{L}\p{N}']+$",
    unicode: true,
  );

  List<String> add(String delta) {
    if (_closed) return const [];
    _raw.write(delta);
    final text = _clean(_raw.toString(), partial: true);
    if (text.isEmpty) return const [];
    // The word still being written is not checked: "accent" may become
    // "accentuate". It is checked once it is complete.
    final checked = _unfinishedWord.hasMatch(text)
        ? text.replaceFirst(_unfinishedWord, '')
        : text;
    if (mentionsDiagnosis(checked) ||
        mostlyForeign(checked) ||
        sentencesOf(checked).any(mostlyForeign)) {
      _failedCheck = true;
      _closed = true;
      return const [];
    }
    final sentences = sentencesOf(text);
    final out = <String>[];
    while (!_closed && _released.length < sentences.length) {
      if (_released.length == maxReplySentences) {
        _closed = true;
        break;
      }
      final i = _released.length;
      final sentence = sentences[i];
      final question = _questionEnd.hasMatch(sentence);
      final last = i == sentences.length - 1;
      if (!question) {
        // Not known to be complete until something follows it.
        if (last) break;
        final rest = sentences.sublist(i + 1);
        final known = rest.any(_questionEnd.hasMatch);
        if (!known && !_enough(rest.join(' '))) break;
      }
      _released.add(sentence);
      out.add(sentence);
      if (question || _released.length == maxReplySentences) _closed = true;
    }
    return out;
  }

  static bool _enough(String rest) =>
      rest.length >= _lookaheadChars &&
      rest.split(' ').length >= _lookaheadWords;

  /// Called when the reply has ended (or failed, with [failed]); returns the rest of
  /// the sentences to speak, which end with a question: [probe] is added when the
  /// model's own did not survive.
  ///
  /// [usable] is whether the model's reply was fit as it was (nothing failed, it
  /// had text and, with [probe] added, a question).
  ({List<String> sentences, bool usable}) finish({
    String? probe,
    bool failed = false,
  }) {
    final out = <String>[];
    var modelText = _released.isNotEmpty;
    if (!_failedCheck && !failed) {
      final text = _clean(_raw.toString());
      if (text.isNotEmpty &&
          !mentionsDiagnosis(text) &&
          !mostlyForeign(text) &&
          !sentencesOf(text).any(mostlyForeign)) {
        final kept = _keep(text);
        modelText = true;
        if (kept.length >= _released.length &&
            [for (var i = 0; i < _released.length; i++) kept[i]].join(' ') ==
                _released.join(' ')) {
          out.addAll(kept.skip(_released.length));
        }
      }
    }
    final all = [..._released, ...out];
    final asks = all.any(_questionEnd.hasMatch);
    var usable = !failed && !_failedCheck && modelText && asks;
    if (!asks && probe != null && probe.trim().isNotEmpty) {
      final extra = sentencesOf(probe);
      out.addAll(extra);
      usable =
          !failed &&
          !_failedCheck &&
          modelText &&
          extra.any(_questionEnd.hasMatch);
    }
    _released.addAll(out);
    _closed = true;
    return (sentences: out, usable: usable);
  }
}

/// [raw] for a comment on the answers: no `<think>` blocks, markdown markers, emoji
/// or invisible characters; line breaks and the numbering of the points stay.
String cleanForComment(String raw) => raw
    .replaceAll(_invisible, '')
    .replaceAll(_thinkBlock, ' ')
    .replaceAll(_openThink, ' ')
    .replaceAll(_stray, ' ')
    .replaceAll(_inlineMarkers, '')
    .replaceAll(_emoji, '')
    .replaceAll(RegExp(r'[ \t]+'), ' ')
    .replaceAll(RegExp(r'\n\s*\n+'), '\n')
    .trim();
