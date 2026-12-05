/// Words and phrase matching. Pure Dart.
library;

final RegExp _token = RegExp(r"[a-z0-9']+");

/// Apostrophes used as quotation marks, at either end of a run.
final RegExp _outerQuotes = RegExp(r"^'+|'+$");

/// [word] without them. Most words have none, so look before replacing.
String _unquoted(String word) => word.startsWith("'") || word.endsWith("'")
    ? word.replaceAll(_outerQuotes, '')
    : word;

/// The words of [text]: lower case, curly apostrophes straightened, then runs of
/// letters, digits and apostrophes, without apostrophes at either end.
List<String> tokenize(String text) => [
  for (final m in _token.allMatches(text.toLowerCase().replaceAll('’', "'")))
    if (_unquoted(m[0]!) case final word when word.isNotEmpty) word,
];

/// Tokens `[start, end)` of a turn.
class TokenSpan {
  /// Creates the span.
  const TokenSpan(this.start, this.end);

  /// First token.
  final int start;

  /// One past the last token.
  final int end;

  @override
  bool operator ==(Object other) =>
      other is TokenSpan && other.start == start && other.end == end;

  @override
  int get hashCode => Object.hash(start, end);

  @override
  String toString() => '[$start, $end)';
}

/// A list of phrases, split into words once, longest first.
class PhraseList {
  /// Creates the list from phrases of space-separated words.
  PhraseList(List<String> phrases)
    : _byLength = [for (final p in phrases) tokenize(p)]
        ..sort((a, b) => b.length.compareTo(a.length));

  final List<List<String>> _byLength;

  static bool _at(List<String> tokens, int i, List<String> phrase) {
    if (i + phrase.length > tokens.length) return false;
    for (var j = 0; j < phrase.length; j++) {
      if (tokens[i + j] != phrase[j]) return false;
    }
    return true;
  }

  /// Where the phrases occur in [tokens]: longer phrases are matched first and
  /// matches never overlap. In order of position.
  List<TokenSpan> find(List<String> tokens) {
    final taken = List<bool>.filled(tokens.length, false);
    final found = <TokenSpan>[];
    for (final phrase in _byLength) {
      for (var i = 0; i + phrase.length <= tokens.length; i++) {
        if (!_at(tokens, i, phrase)) continue;
        final end = i + phrase.length;
        var free = true;
        for (var j = i; j < end; j++) {
          if (taken[j]) free = false;
        }
        if (!free) continue;
        taken.fillRange(i, end, true);
        found.add(TokenSpan(i, end));
      }
    }
    return found..sort((a, b) => a.start.compareTo(b.start));
  }

  /// Whether any phrase lies wholly within the first [limit] of [tokens] (all of
  /// them when null).
  bool occursIn(List<String> tokens, {int? limit}) {
    final head = limit == null || limit >= tokens.length
        ? tokens
        : tokens.sublist(0, limit);
    for (final phrase in _byLength) {
      for (var i = 0; i + phrase.length <= head.length; i++) {
        if (_at(head, i, phrase)) return true;
      }
    }
    return false;
  }
}
