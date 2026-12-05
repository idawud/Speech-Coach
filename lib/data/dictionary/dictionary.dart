/// The offline dictionary: assets/content/dictionary.v2.txt, built from Open English
/// WordNet by tools/content/dictionary/build.py (which documents the format).
library;

import 'dart:convert';
import 'dart:typed_data';

/// One meaning of a word.
class DictionarySense {
  /// Creates a sense.
  const DictionarySense({
    required this.partOfSpeech,
    required this.definition,
    this.examples = const [],
    this.examplesFromPassages = false,
  });

  /// `n`, `v`, `a` (adjective) or `r` (adverb).
  final String partOfSpeech;

  /// What the word means in this sense.
  final String definition;

  /// Sentences using the word.
  final List<String> examples;

  /// Whether [examples] come from the app's own reading passages.
  final bool examplesFromPassages;
}

/// A word and its senses.
class DictionaryEntry {
  /// Creates an entry.
  const DictionaryEntry({
    required this.word,
    required this.senses,
    this.hasPronunciation = false,
  });

  /// The headword with its proper casing ("April").
  final String word;

  /// Senses, grouped by part of speech.
  final List<DictionarySense> senses;

  /// Whether the app's pronunciation dictionary has IPA for this word.
  final bool hasPronunciation;

  /// Whether any sense has an example sentence.
  bool get hasExample => senses.any((s) => s.examples.isNotEmpty);
}

/// The whole dictionary. The file is kept as bytes with an index of its headwords;
/// an entry is decoded only when it is asked for.
class Dictionary {
  Dictionary._(
    this.source,
    this.wordOfDayCandidates,
    this._forms,
    this._bytes,
    this._words,
    this._keys,
    this._starts,
    this._ends,
  );

  /// Indexes the asset. Throws [FormatException] on a bad shape.
  factory Dictionary.parse(Uint8List bytes) {
    var next = 0;
    // The next line as (start, end), without its line ending. A Windows checkout
    // (git autocrlf) turns the line endings into CR LF.
    (int, int) line() {
      final start = next;
      var end = bytes.indexOf(_newline, start);
      if (end < 0) end = bytes.length;
      next = end + 1;
      if (end > start && bytes[end - 1] == _return) end--;
      return (start, end);
    }

    String text(int start, int end) =>
        utf8.decode(Uint8List.sublistView(bytes, start, end));

    String header(String name) {
      if (next < bytes.length) {
        final (start, end) = line();
        final value = text(start, end);
        if (value.startsWith('$name\t')) {
          return value.substring(name.length + 1);
        }
      }
      throw FormatException('Dictionary file without $name');
    }

    if (bytes.isEmpty) throw const FormatException('Empty dictionary file');
    final (start, end) = line();
    final magic = text(start, end);
    if (magic != '#dictionary $version') {
      throw FormatException('Not a version $version dictionary: $magic');
    }
    final source = header('#source');
    List<String> list(String name) => [
      for (final item in header(name).split(' '))
        if (item.isNotEmpty) item,
    ];
    final candidates = list('#wotd');
    final forms = <String, List<String>>{};
    for (final pair in list('#forms')) {
      final at = pair.indexOf('=');
      if (at < 1) throw FormatException('Bad form: $pair');
      forms[pair.substring(0, at)] = pair.substring(at + 1).split(',');
    }

    final words = <String>[], keys = <String>[];
    final starts = <int>[], ends = <int>[];
    while (next < bytes.length) {
      final (start, end) = line();
      final tab = bytes.indexOf(_tab, start);
      if (tab <= start || tab >= end) {
        throw FormatException('Bad dictionary line at byte $start');
      }
      final word = text(start, tab);
      final lower = word.toLowerCase();
      final key = lower == word ? word : lower;
      if (keys.isNotEmpty && key.compareTo(keys.last) < 0) {
        throw FormatException('Dictionary not sorted at $word');
      }
      words.add(word);
      keys.add(key);
      starts.add(tab + 1);
      ends.add(end);
    }
    return Dictionary._(
      source,
      List.unmodifiable(candidates),
      forms,
      bytes,
      words,
      keys,
      Int32List.fromList(starts),
      Int32List.fromList(ends),
    );
  }

  /// Asset format this class reads.
  static const int version = 2;

  static const _newline = 0x0A, _return = 0x0D, _tab = 0x09;
  static final _exampleMark = RegExp('[\x1E\x1F]');

  /// Attribution line from the asset.
  final String source;

  /// Words that may be a word of the day, in the build's fixed order.
  final List<String> wordOfDayCandidates;

  final Map<String, List<String>> _forms;
  final Uint8List _bytes;
  final List<String> _words;
  final List<String> _keys; // lower case, sorted
  final Int32List _starts;
  final Int32List _ends;

  /// Number of headwords.
  int get length => _words.length;

  /// Every headword, in the order of its lower-case form.
  Iterable<String> get words => _words;

  /// Lookup key: trimmed, lower case, curly apostrophes straightened.
  static String key(String input) => _clean(input).toLowerCase();

  static String _clean(String input) => input.trim().replaceAll('’', "'");

  /// The best entry for [input], or null when unknown. See [lookupAll].
  DictionaryEntry? lookup(String input) => lookupAll(input).firstOrNull;

  /// The entries for [input], ignoring case, best first. These are the words spelt
  /// like it ("march", "March": the one written like [input] first, then the
  /// lower-case one) and the words it is an inflected form of ("stopped" gives
  /// "stop"; "saw" gives "saw" and "see"). The build lists the forms; the only rule
  /// here is that a final "s" may be dropped from a noun or verb.
  List<DictionaryEntry> lookupAll(String input) {
    final typed = _clean(input);
    final k = typed.toLowerCase();
    final spelt = _entries(k, typed);
    final plain = spelt.any((e) => e.word == typed || e.word == k);
    final listed = _forms[k];
    final bases = [
      if (listed != null)
        for (final lemma in listed) ..._exactly(lemma)
      else if (!plain)
        ?_singular(k),
    ];
    final found = plain ? [...spelt, ...bases] : [...bases, ...spelt];
    return found.isNotEmpty ? found : _possessive(k);
  }

  /// The entry written exactly [word].
  Iterable<DictionaryEntry> _exactly(String word) =>
      _entries(word.toLowerCase(), word).where((e) => e.word == word);

  DictionaryEntry? _singular(String k) {
    if (k.length < 3 || !k.endsWith('s')) return null;
    final entry = _exactly(k.substring(0, k.length - 1)).firstOrNull;
    final countable = entry?.senses.any(
      (s) => s.partOfSpeech == 'n' || s.partOfSpeech == 'v',
    );
    return countable ?? false ? entry : null;
  }

  // "it's" is "it is", not the possessive of a word spelt "it" ("IT").
  static const _contractions = {
    'he', 'here', 'how', 'it', 'let', 'she', 'that', 'there', 'what', //
    'when', 'where', 'who', 'why',
  };

  List<DictionaryEntry> _possessive(String k) {
    if (!k.endsWith("'s") && !k.endsWith("s'")) return const [];
    final owner = k.substring(0, k.length - (k.endsWith("'s") ? 2 : 1));
    if (owner.isEmpty || _contractions.contains(owner)) return const [];
    return lookupAll(owner);
  }

  /// Index of the first key not before [k].
  int _lowerBound(String k) {
    var low = 0, high = _keys.length;
    while (low < high) {
      final mid = (low + high) >> 1;
      if (_keys[mid].compareTo(k) < 0) {
        low = mid + 1;
      } else {
        high = mid;
      }
    }
    return low;
  }

  List<DictionaryEntry> _entries(String k, String preferred) {
    final at = [
      for (var i = _lowerBound(k); i < _keys.length && _keys[i] == k; i++) i,
    ];
    int rank(int i) => _words[i] == preferred ? 0 : (_words[i] == k ? 1 : 2);
    at.sort((a, b) => rank(a) != rank(b) ? rank(a) - rank(b) : a - b);
    return [for (final i in at) _entry(i)];
  }

  DictionaryEntry _entry(int index) {
    final word = _words[index];
    final fields = utf8
        .decode(Uint8List.sublistView(_bytes, _starts[index], _ends[index]))
        .split('\t');
    if (fields.length < 2 || fields.skip(1).any((f) => f.length < 2)) {
      throw FormatException('No senses for $word');
    }
    return DictionaryEntry(
      word: word,
      hasPronunciation: fields.first.contains('b'),
      senses: List.unmodifiable([for (final f in fields.skip(1)) _sense(f)]),
    );
  }

  static DictionarySense _sense(String field) {
    final parts = field.substring(1).split(_exampleMark);
    return DictionarySense(
      partOfSpeech: field[0],
      definition: parts.first,
      examples: List.unmodifiable(parts.skip(1)),
      examplesFromPassages: field.contains('\x1E'),
    );
  }

  /// Up to [limit] headwords starting with [prefix], ignoring case, in
  /// alphabetical order and with their proper casing.
  List<String> suggestions(String prefix, {int limit = 8}) {
    final k = key(prefix);
    if (k.isEmpty) return const [];
    final low = _lowerBound(k);
    return [
      for (
        var i = low;
        i < _keys.length && i < low + limit && _keys[i].startsWith(k);
        i++
      )
        _words[i],
    ];
  }

  /// Up to [limit] headwords one edit away from [word] that share its first letter,
  /// for the "not found" screen. Words the app can pronounce (the commoner ones)
  /// come first.
  List<String> nearMatches(String word, {int limit = 5}) {
    final k = key(word);
    if (k.isEmpty || limit <= 0) return const [];
    final common = <String>[], other = <String>[];
    for (
      var i = _lowerBound(k[0]);
      i < _keys.length && _keys[i].startsWith(k[0]) && common.length < limit;
      i++
    ) {
      final candidate = _keys[i];
      // Cheap rejection first: this runs over thousands of keys.
      if ((candidate.length - k.length).abs() > 1) continue;
      // "March" and "march" are one suggestion; the lower-case one sorts last.
      if (i + 1 < _keys.length && _keys[i + 1] == candidate) continue;
      if (!_oneEditApart(k, candidate)) continue;
      // The flag field is "b" or empty, so it is the first byte after the word.
      (_bytes[_starts[i]] == _b ? common : other).add(_words[i]);
    }
    return [...common, ...other].take(limit).toList();
  }

  static const _b = 0x62;

  /// Exactly one insertion, deletion or substitution.
  static bool _oneEditApart(String a, String b) {
    if (a == b || (a.length - b.length).abs() > 1) return false;
    var i = 0;
    while (i < a.length && i < b.length && a[i] == b[i]) {
      i++;
    }
    final skipA = a.length >= b.length ? 1 : 0;
    final skipB = b.length >= a.length ? 1 : 0;
    final restA = i + skipA > a.length ? '' : a.substring(i + skipA);
    final restB = i + skipB > b.length ? '' : b.substring(i + skipB);
    return restA == restB;
  }
}
