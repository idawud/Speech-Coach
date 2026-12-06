import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:speech_coach/core/models/phoneme_posteriors.dart';
import 'package:speech_coach/engine/chat/analysis/phoneme_events.dart';

const _vocab = ['<pad>', '<s>', 'b', 'ə', 'aɪ', 'ɜː', 'ts', '<unk>'];

/// One frame per symbol index; `-1` is a frame of blank.
PhonemePosteriors _frames(List<int> winners) => PhonemePosteriors(
  vocab: _vocab,
  frames: [
    for (final w in winners)
      Float32List.fromList([
        for (var i = 0; i < _vocab.length; i++) i == (w < 0 ? 0 : w) ? 0 : -9,
      ]),
  ],
);

void main() {
  test('greedy decode joins equal neighbours and gives frame spans', () {
    // blank b b blank blank ə ə ə aɪ
    final events = decodePhonemes(_frames([-1, 2, 2, -1, -1, 3, 3, 3, 4]));
    expect(events, [
      const PhonemeEvent('b', 20, 60),
      const PhonemeEvent('ə', 100, 160),
      const PhonemeEvent('aɪ', 160, 180),
    ]);
    expect(events.first.lengthMs, 40);
  });

  test('the same symbol either side of a blank is two events', () {
    final events = decodePhonemes(_frames([2, -1, 2, 2]));
    expect(events.map((e) => e.symbol), ['b', 'b']);
    expect(events.last, const PhonemeEvent('b', 40, 80));
  });

  test('blank and special symbols are dropped, and end a run', () {
    final events = decodePhonemes(_frames([1, 1, 2, 7, 2, 0]));
    expect(events.map((e) => e.symbol), ['b', 'b']);
  });

  test('a range decodes only its frames; nothing at all gives nothing', () {
    final p = _frames([2, 3, 4, 5]);
    expect(decodePhonemes(p, from: 1, to: 3).map((e) => e.symbol), ['ə', 'aɪ']);
    expect(decodePhonemes(p, from: 2).map((e) => e.symbol), ['aɪ', 'ɜː']);
    expect(decodePhonemes(_frames([])), isEmpty);
    expect(decodePhonemes(_frames([-1, -1])), isEmpty);
  });

  test('the yielding decode gives the same result across slices', () async {
    // 1,300 frames: three slices, with a sound spanning a slice boundary.
    final winners = [
      for (var i = 0; i < 1300; i++)
        if (i >= 490 && i < 510) 2 else if (i % 50 < 25) 3 else -1,
    ];
    final p = _frames(winners);
    final all = decodePhonemes(p);
    expect(await decodePhonemesYielding(p), all);
    expect(
      all.any((e) => e.startMs == 490 * 20 && e.endMs == 510 * 20),
      isTrue,
    );
    expect(await decodePhonemesYielding(_frames([])), isEmpty);
    expect(await decodePhonemesYielding(_frames([2, 3])), hasLength(2));
  });

  test('decoding 180 s of audio takes a few milliseconds of work', () {
    final p = _frames([for (var i = 0; i < 9000; i++) i % 7 < 3 ? 3 : -1]);
    final watch = Stopwatch()..start();
    decodePhonemes(p);
    // Loose: the figure matters (printed by the handoff), not the bound.
    expect(watch.elapsedMilliseconds, lessThan(500));
  });

  test('vowels, consonants and syllables', () {
    for (final v in ['ə', 'ɜː', 'aɪ', 'iː', 'ɑːɹ', 'əl', 'ɐ', 'ᵻ', 'æ', 'ʊ']) {
      expect(isVowelSymbol(v), isTrue, reason: v);
      expect(isConsonantSymbol(v), isFalse, reason: v);
    }
    for (final c in ['b', 'ts', 'ð', 'ŋ', 'j', 'w', 'tʃ', 'ʔ', 'h']) {
      expect(isConsonantSymbol(c), isTrue, reason: c);
      expect(isVowelSymbol(c), isFalse, reason: c);
    }
    expect(isVowelSymbol(''), isFalse);
    // Other languages' sounds, tones and modifiers are neither.
    for (final stray in [
      'ɯ',
      'ɵ',
      'ä',
      'ũ',
      'õ',
      'ã',
      'ẽ',
      'ĩ',
      'ja',
      'ju',
      '1',
      '??',
      'ʲ',
      'ç',
      'ʁ',
      '<s>',
    ]) {
      expect(isVowelSymbol(stray), isFalse, reason: stray);
      expect(isConsonantSymbol(stray), isFalse, reason: stray);
    }
    expect(isConsonantSymbol(''), isFalse);
    expect(isConsonantSymbol('<pad>'), isFalse);
    expect(
      countSyllables([
        const PhonemeEvent('b', 0, 20),
        const PhonemeEvent('aɪ', 20, 40),
        const PhonemeEvent('ə', 40, 60),
      ]),
      2,
    );
  });

  test('PhonemeEvent compares by value', () {
    expect(const PhonemeEvent('b', 1, 2), const PhonemeEvent('b', 1, 2));
    expect(const PhonemeEvent('b', 1, 2), isNot(const PhonemeEvent('b', 1, 3)));
    expect(
      const PhonemeEvent('b', 1, 2).hashCode,
      const PhonemeEvent('b', 1, 2).hashCode,
    );
    expect(const PhonemeEvent('b', 1, 2).toString(), 'b@1-2');
  });
}
