// A small dictionary shared by the data and UI tests.
import 'dart:convert';
import 'dart:typed_data';

import 'package:speech_coach/data/dictionary/dictionary.dart';

Map<String, Object?> sampleDictionaryJson() => {
  'version': 2,
  'source': 'Test dictionary',
  'entries': {
    'bath': [
      {
        'p': 'n',
        'd': 'a soaking and washing in a tub',
        'x': ['He has a good bath every morning'],
        's': 'w',
      },
    ],
    'castle': [
      {
        'p': 'n',
        'd': 'a large and stately mansion',
        'x': ['The castle stood by the river.'],
        's': 'p',
      },
      {'p': 'v', 'd': 'move the king in chess'},
    ],
    'child': [
      {'p': 'n', 'd': 'a young person'},
    ],
    'make': [
      {'p': 'v', 'd': 'create'},
    ],
    'run': [
      {
        'p': 'v',
        'd': 'move fast on foot',
        'x': ['Run for the bus', 'They run every day'],
        's': 'w',
      },
    ],
    'stop': [
      {'p': 'v', 'd': 'come to a halt'},
    ],
    'try': [
      {'p': 'v', 'd': 'make an attempt'},
    ],
    'zephyr': [
      {
        'p': 'n',
        'd': 'a slight wind',
        'x': ['a zephyr cooled the room'],
        's': 'w',
      },
    ],
  },
  'forms': {
    'ran': 'run',
    'children': 'child',
    'tries': 'try',
    'tried': 'try',
    'making': 'make',
    'stopped': 'stop',
    'stopping': 'stop',
    'castled': 'castle',
  },
  'wordOfDay': ['castle', 'bath', 'zephyr', 'run'],
};

/// The asset text for [json] (the format of tools/content/dictionary/build.py).
/// Every word has a pronunciation unless listed under `noIpa`.
Uint8List dictionaryBytes(Map<String, Object?> json) {
  final entries = json['entries']! as Map<String, Object?>;
  final noIpa = (json['noIpa'] as List<String>?) ?? const [];
  final forms = json['forms']! as Map<String, Object?>;
  int byKey(String a, String b) {
    final c = a.toLowerCase().compareTo(b.toLowerCase());
    return c != 0 ? c : a.compareTo(b);
  }

  String sense(Map<String, Object?> s) {
    final mark = s['s'] == 'p' ? '\x1E' : '\x1F';
    final examples = (s['x'] as List<Object?>?) ?? const [];
    return '${s['p']}${s['d']}${examples.map((x) => '$mark$x').join()}';
  }

  final lines = [
    '#dictionary ${json['version']}',
    '#source\t${json['source']}',
    '#wotd\t${(json['wordOfDay']! as List<Object?>).join(' ')}',
    '#forms\t${forms.entries.map((e) => '${e.key}=${e.value}').join(' ')}',
    for (final word in entries.keys.toList()..sort(byKey))
      [
        word,
        noIpa.contains(word) ? '' : 'b',
        for (final s in entries[word]! as List<Object?>)
          sense(s! as Map<String, Object?>),
      ].join('\t'),
  ];
  return utf8.encode('${lines.join('\n')}\n');
}

Dictionary dictionaryFrom(Map<String, Object?> json) =>
    Dictionary.parse(dictionaryBytes(json));

Dictionary sampleDictionary() => dictionaryFrom(sampleDictionaryJson());
