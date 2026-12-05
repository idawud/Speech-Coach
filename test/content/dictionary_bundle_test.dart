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

  test('the licence text travels with the data', () {
    final text = File('assets/content/DICTIONARY_LICENSE.txt')
        .readAsStringSync();
    expect(text, contains('Princeton'));
    expect(text, contains('CC BY 4.0'));
    expect(text, contains('Modified by Speech Coach'));
  });
}
