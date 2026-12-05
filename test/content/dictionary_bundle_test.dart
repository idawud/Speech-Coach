// The committed dictionary asset (tools/content/dictionary/build.py).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:speech_coach/data/dictionary/dictionary.dart';

void main() {
  final file = File('assets/content/dictionary.v2.txt');
  final dictionary = Dictionary.parse(file.readAsBytesSync());
  final britfone = {
    for (final line in File('assets/content/britfone.v1.tsv').readAsLinesSync())
      if (!line.startsWith('#')) line.split('\t').first,
  };

  test('every entry has senses and the file is under 10 MB', () {
    expect(dictionary.length, greaterThan(70000));
    expect(file.lengthSync(), lessThan(10 * 1024 * 1024));
    for (final word in dictionary.words) {
      final entry = dictionary.lookup(word)!;
      expect(entry.word, word);
      expect(entry.senses.length, inInclusiveRange(1, 4), reason: word);
      if (entry.hasPronunciation) {
        expect(britfone, contains(word.toLowerCase()));
      }
      for (final s in entry.senses) {
        expect(s.definition.trim(), isNotEmpty, reason: word);
        expect(s.definition.length, lessThanOrEqualTo(200), reason: word);
        expect(const ['n', 'v', 'a', 'r'], contains(s.partOfSpeech));
      }
    }
  });

  test('every example belongs to its own WordNet sense', () {
    for (final word in dictionary.words) {
      for (final sense in dictionary.lookup(word)!.senses) {
        expect(sense.examplesFromPassages, isFalse, reason: word);
      }
    }
    final may = dictionary.lookup('may')!.senses.expand((s) => s.examples);
    expect(may.join(), isNot(contains('Some schools')));
  });

  List<String> all(String input) => [
    for (final e in dictionary.lookupAll(input)) e.word,
  ];

  test('inflected forms reach the right headword', () {
    const expected = {
      'does': ['do', 'doe'],
      'died': ['die'],
      'dies': ['die'],
      'hoped': ['hope'],
      'cared': ['care'],
      'stared': ['stare'],
      'rated': ['rate'],
      'lived': ['live'],
      'phoned': ['phone'],
      'noting': ['note'],
      'coded': ['code'],
      'passes': ['pass'],
      'lenses': ['lens'],
      'installed': ['install'],
      'cookies': ['cookie'],
      'axes': ['axe', 'axis'],
      "it's": <String>[],
      'are': ['are', 'be'],
      'saw': ['saw', 'see'],
      'felt': ['felt', 'feel'],
      'found': ['found', 'find'],
      'left': ['left', 'leave'],
    };
    expect({for (final w in expected.keys) w: all(w)}, expected);
  });

  test('forms of Britfone verbs ending in e never give another word', () {
    const keepE = {'singe', 'tinge', 'swinge', 'twinge', 'binge', 'whinge'};
    final wrong = <String>[];
    var verbs = 0;
    for (final v in britfone) {
      if (!v.endsWith('e') || v.length < 3) continue;
      final entry = dictionary.lookupAll(v).where((e) => e.word == v);
      if (!entry.any((e) => e.senses.any((s) => s.partOfSpeech == 'v'))) {
        continue;
      }
      verbs++;
      final ing = v.endsWith('ie')
          ? '${v.substring(0, v.length - 2)}ying'
          : (v.endsWith('ee') ||
                    v.endsWith('oe') ||
                    v.endsWith('ye') ||
                    keepE.contains(v)
                ? '${v}ing'
                : '${v.substring(0, v.length - 1)}ing');
      for (final form in ['${v}d', ing, '${v}s']) {
        final found = all(form);
        // Right: the verb is among them, or the form is a headword of its own.
        if (!found.contains(v) && found.firstOrNull?.toLowerCase() != form) {
          wrong.add('$form ($v): $found');
        }
      }
    }
    expect(verbs, greaterThan(1000));
    expect(wrong, isEmpty);
  });

  test('has less common and capitalised words', () {
    for (final word in ['resilient', 'serendipity', 'ephemeral']) {
      expect(dictionary.lookup(word)?.word, word);
    }
    for (final word in ['Thursday', 'April', 'Asia', 'Europe', 'Christmas']) {
      expect(dictionary.lookup(word.toLowerCase())?.word, word);
    }
  });

  test('every candidate is unique, has IPA and an example', () {
    final candidates = dictionary.wordOfDayCandidates;
    // More than a year at the default of one word a day.
    expect(candidates.length, greaterThan(365));
    expect(candidates.toSet(), hasLength(candidates.length));
    for (final word in candidates) {
      final entry = dictionary.lookup(word)!;
      expect(entry.word, word);
      expect(entry.hasPronunciation, isTrue, reason: word);
      expect(entry.hasExample, isTrue, reason: word);
    }
  });

  test('candidates are worthwhile words in British spelling', () {
    final candidates = dictionary.wordOfDayCandidates.toSet();
    for (final word in ['tough', 'group', 'award']) {
      expect(candidates, isNot(contains(word)));
    }
    final american = RegExp(
      r'(?<!se)(?<!pri)(?<!si)ize[ds]?$|ization$|yze[ds]?$|^(rumor|color|honor|humor|'
      r'labor|ardor|candor|clamor|fervor|rancor|rigor|vigor|valor|savor|odor|'
      r'splendor|demeanor|endeavor|harbor|neighbor|favor|flavor|behavior|center|'
      r'theater|meter|fiber|somber|luster|meager|specter|saber|defense|offense|'
      r'catalog|dialog|aluminum|gray|mold|plow|sulfur|maneuver|skeptic)'
      r'(s|ed|ing|ful|less|able)?$',
    );
    expect(candidates.where(american.hasMatch), isEmpty);
  });

  test('no candidate is an everyday word', () {
    Iterable<String> wordsOf(String path) => [
      for (final line in File(path).readAsLinesSync())
        ...line.split('#').first.split(' ').where((w) => w.isNotEmpty),
    ];
    final common = wordsOf('tools/content/dictionary/common_words.txt').toSet();
    expect(common, containsAll(['have', 'code', 'run', 'make', 'get']));
    final candidates = dictionary.wordOfDayCandidates.toSet();
    expect(candidates.intersection(common), isEmpty);
    final passageWord = RegExp('[a-z]+');
    for (final level in [1, 2]) {
      final text = File('tools/content/passages/level$level.txt')
          .readAsLinesSync()
          .where((l) => !RegExp('^(#|===|focus:|source:)').hasMatch(l))
          .join(' ')
          .toLowerCase();
      final used = {for (final m in passageWord.allMatches(text)) m[0]!};
      expect(candidates.intersection(used), isEmpty, reason: 'level $level');
    }
    for (final word in [
      'have',
      'has',
      'had',
      'having',
      'code',
      'codes',
      'coded',
      'coding',
      'default',
      'extent',
      'exotic',
      'expedition',
    ]) {
      expect(candidates, isNot(contains(word)), reason: word);
    }
  });

  test('daily words show the meaning a learner expects', () {
    String first(String word) =>
        dictionary.lookup(word)!.senses.first.definition;
    expect(first('adamant'), startsWith('impervious to pleas'));
    expect(dictionary.lookup('adamant')!.senses.first.partOfSpeech, 'a');
    expect(first('gall'), 'bold and shameless rudeness; cheek');
    expect(
      first('alchemy'),
      'a medieval forerunner of chemistry that tried to turn ordinary metals '
      'into gold',
    );
    final candidates = dictionary.wordOfDayCandidates.toSet();
    expect(candidates, containsAll(['adamant', 'gall', 'alchemy']));
    for (final word in ['decree', 'perish', 'wield']) {
      expect(candidates, isNot(contains(word)), reason: word);
    }
  });

  test('the licence text travels with the data', () {
    final text = File('assets/content/DICTIONARY_LICENSE.txt')
        .readAsStringSync();
    expect(text, contains('Princeton'));
    expect(text, contains('CC BY 4.0'));
    expect(text, contains('Modified by Speech Coach'));
  });
}
