import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:speech_coach/data/dictionary/dictionary.dart';

import 'sample_dictionary.dart';

void main() {
  final d = sampleDictionary();

  test('reads entries, senses and candidates', () {
    expect(d.length, 8);
    expect(d.source, 'Test dictionary');
    expect(d.wordOfDayCandidates, ['castle', 'bath', 'zephyr', 'run']);
    final castle = d.lookup('castle')!;
    expect(castle.hasExample, isTrue);
    expect(castle.senses.first.partOfSpeech, 'n');
    expect(castle.senses.first.examplesFromPassages, isTrue);
    expect(castle.senses.last.examples, isEmpty);
    expect(d.lookup('bath')!.senses.single.examplesFromPassages, isFalse);
    expect(d.lookup('child')!.hasExample, isFalse);
  });

  test('looks up listed forms, plurals and possessives', () {
    for (final (input, word) in [
      (' Bath ', 'bath'),
      ('ran', 'run'),
      ('children', 'child'),
      ('baths', 'bath'),
      ('bath’s', 'bath'),
      ('tries', 'try'),
      ('tried', 'try'),
      ('makes', 'make'),
      ('making', 'make'),
      ('stopped', 'stop'),
      ('stopping', 'stop'),
      ('castled', 'castle'),
      ('bath’s', 'bath'),
    ]) {
      expect(d.lookup(input)?.word, word, reason: input);
    }
    // Nothing is guessed from an ending: "bathed" is not in the table.
    for (final input in ['', 'blorft', 'ing', 'ss', 'red', 'as', 'bathed']) {
      expect(d.lookup(input), isNull, reason: input);
    }
  });

  test('suggests headwords by prefix', () {
    expect(d.suggestions('c'), ['castle', 'child']);
    expect(d.suggestions('C', limit: 1), ['castle']);
    expect(d.suggestions('zephyr'), ['zephyr']);
    expect(d.suggestions('zz'), isEmpty);
    expect(d.suggestions('  '), isEmpty);
  });

  test('finds words one edit away', () {
    expect(d.nearMatches('castel'), isEmpty); // two edits
    expect(d.nearMatches('castl'), ['castle']);
    expect(d.nearMatches('bathe'), ['bath']);
    expect(d.nearMatches('bat'), ['bath']);
    expect(d.nearMatches('bith'), ['bath']);
    expect(d.nearMatches('bath'), isEmpty);
    expect(d.nearMatches('chld', limit: 0), isEmpty);
    expect(d.nearMatches(''), isEmpty);
  });

  test('ignores case and keeps the proper casing', () {
    final d = dictionaryFrom({
      ...sampleDictionaryJson(),
      'entries': {
        'April': [
          {'p': 'n', 'd': 'the fourth month'},
        ],
        'March': [
          {'p': 'n', 'd': 'the third month'},
        ],
        'march': [
          {'p': 'v', 'd': 'walk in step'},
        ],
        'well-being': [
          {'p': 'n', 'd': 'a contented state'},
        ],
      },
      'forms': {'aprils': 'April', 'aprilses': 'April', 'marched': 'march'},
      'noIpa': ['well-being'],
    });
    List<String> all(String input) => [
      for (final e in d.lookupAll(input)) e.word,
    ];
    expect(d.length, 4);
    expect(d.words, ['April', 'March', 'march', 'well-being']);
    for (final input in ['april', 'APRIL', 'April', 'aprils', 'aprilses']) {
      expect(all(input), ['April'], reason: input);
    }
    expect(all('march'), ['march', 'March']);
    expect(all('March'), ['March', 'march']);
    expect(all('MARCH'), ['march', 'March']);
    expect(d.lookup('marched')!.word, 'march');
    expect(d.lookup('April')!.hasPronunciation, isTrue);
    expect(d.lookup('Well-Being')!.hasPronunciation, isFalse);
    expect(d.suggestions('APR'), ['April']);
    expect(d.suggestions('mar'), ['March', 'march']);
    expect(d.nearMatches('marsh'), ['march']);
    expect(d.nearMatches('Aprol'), ['April']);
  });

  test('shows the base of a form beside the word spelt like it', () {
    Map<String, Object?> sense(String d, [String p = 'n']) => {'p': p, 'd': d};
    final d = dictionaryFrom({
      ...sampleDictionaryJson(),
      'entries': {
        'AIDS': [sense('a disease')],
        'IT': [sense('computing')],
        'aid': [sense('help')],
        'be': [sense('exist', 'v')],
        'see': [sense('perceive', 'v')],
        'saw': [sense('a cutting tool')],
        'life': [sense('living')],
        'live': [sense('be alive', 'v')],
        'quick': [sense('fast', 'a')],
        'it': [sense('the thing')],
      }..remove('it'),
      'forms': {'saw': 'see', 'is': 'be', 'lives': 'live,life'},
    });
    List<String> all(String input) => [
      for (final e in d.lookupAll(input)) e.word,
    ];
    expect(all('saw'), ['saw', 'see']);
    expect(all('is'), ['be']);
    expect(all('lives'), ['live', 'life']);
    // Only capitals are spelt like this, so the plural comes first.
    expect(all('aids'), ['aid', 'AIDS']);
    expect(all('AIDS'), ['AIDS']);
    expect(all("aid's"), ['aid']);
    expect(all("aids'"), ['aid', 'AIDS']);
    // "it is", not the possessive of "IT"; no plural of an adjective.
    expect(all("it's"), isEmpty);
    expect(all('quicks'), isEmpty);
  });

  test('puts near matches the app can pronounce first', () {
    final d = dictionaryFrom({
      ...sampleDictionaryJson(),
      'entries': {
        for (final w in ['bab', 'bad', 'bag', 'bam'])
          w: [
            {'p': 'n', 'd': w},
          ],
      },
      'noIpa': ['bab', 'bad'],
    });
    expect(d.nearMatches('baq'), ['bag', 'bam', 'bab', 'bad']);
    expect(d.nearMatches('baq', limit: 3), ['bag', 'bam', 'bab']);
  });

  test('reads a file with Windows line endings', () {
    final crlf = utf8
        .decode(dictionaryBytes(sampleDictionaryJson()))
        .replaceAll('\n', '\r\n');
    final d = Dictionary.parse(utf8.encode(crlf));
    expect(d.length, 8);
    expect(d.wordOfDayCandidates, ['castle', 'bath', 'zephyr', 'run']);
    expect(d.lookup('children')!.word, 'child');
    expect(d.lookup('zephyr')!.senses.single.examples, [
      'a zephyr cooled the room',
    ]);
  });

  test('rejects a bad shape', () {
    Dictionary parse(String text) => Dictionary.parse(utf8.encode(text));
    const head = '#dictionary 2\n#source\ts\n#wotd\t\n#forms\t\n';
    expect(parse(head).length, 0);
    expect(parse('${head}a\tb\tnx').lookup('a')!.senses.single.definition, 'x');
    for (final text in [
      '',
      '#dictionary 1\n',
      '#dictionary 2\n',
      '#dictionary 2\n#source\ts\n#forms\t\n',
      '#dictionary 2\n#source\ts\n#wotd\t\n#forms\tx\n',
      '${head}word without fields\n',
      '${head}b\tb\tnx\na\tb\tnx\n',
    ]) {
      expect(() => parse(text), throwsFormatException, reason: text);
    }
    // Entries are decoded on demand, so a bad one fails when it is asked for.
    for (final line in ['a\tb', 'a\tb\tn']) {
      final d = parse('$head$line\n');
      expect(() => d.lookup('a'), throwsFormatException, reason: line);
    }
  });
}
