import 'package:flutter_test/flutter_test.dart';
import 'package:speech_coach/core/models/segment.dart';
import 'package:speech_coach/engine/chat/analysis/metrics.dart';
import 'package:speech_coach/engine/chat/analysis/pattern_validation.dart';
import 'package:speech_coach/engine/chat/analysis/phoneme_events.dart';
import 'package:speech_coach/engine/chat/analysis/speech_patterns.dart';
import 'package:speech_coach/engine/chat/asr/speech_transcriber.dart';

/// Events from [symbols], each [length] ms long with [gap] ms of blank after it,
/// the first starting at [from].
List<PhonemeEvent> _seq(
  List<String> symbols, {
  int length = 60,
  int gap = 40,
  int from = 0,
}) => [
  for (var i = 0; i < symbols.length; i++)
    PhonemeEvent(
      symbols[i],
      from + i * (length + gap),
      from + i * (length + gap) + length,
    ),
];

Segment _ms(int a, int b) => Segment(
  start: Duration(milliseconds: a),
  end: Duration(milliseconds: b),
);

Transcript _said(Map<(int, int), String> regions) => Transcript([
  for (final e in regions.entries)
    TranscribedRegion(region: _ms(e.key.$1, e.key.$2), text: e.value),
]);

void main() {
  group('sound repetitions', () {
    test('a consonant three times, with schwas or blanks between', () {
      final found = findSoundRepetitions(
        _seq(['b', 'ə', 'b', 'b', 'ɐ', 'ə', 'b']),
      );
      expect(found, hasLength(1));
      expect(found.single.unit, 'b');
      expect(found.single.count, 4);
      expect(found.single.startMs, 0);
      expect(found.single.endMs, 6 * 100 + 60);
    });

    test('a consonant and vowel three times', () {
      final found = findSoundRepetitions(
        _seq(['b', 'aɪ', 'b', 'aɪ', 'b', 'aɪ']),
      );
      expect(found.single.unit, 'baɪ');
      expect(found.single.count, 3);
    });

    test('a consonant and vowel with a schwa between the repeats', () {
      final found = findSoundRepetitions(
        _seq(['t', 'iː', 'ə', 't', 'iː', 't', 'iː']),
      );
      expect(found.single.unit, 'tiː');
    });

    test('twice is not enough', () {
      expect(findSoundRepetitions(_seq(['b', 'ə', 'b', 'ə', 'd'])), isEmpty);
      expect(findSoundRepetitions(_seq(['b', 'aɪ', 'b', 'aɪ'])), isEmpty);
      expect(findSoundRepetitions(const []), isEmpty);
    });

    test('another sound between the repeats breaks the run', () {
      expect(findSoundRepetitions(_seq(['b', 'd', 'b', 'd', 'b'])), isEmpty);
      // A vowel other than a schwa breaks a consonant-only run.
      expect(findSoundRepetitions(_seq(['b', 'ɜː', 'b', 'aɪ', 'b'])), isEmpty);
    });

    test('a repeat longer than 300 ms does not count', () {
      expect(findSoundRepetitions(_seq(['b', 'b', 'b'], length: 301)), isEmpty);
      expect(
        findSoundRepetitions(_seq(['b', 'b', 'b'], length: 300)),
        hasLength(1),
      );
      // The consonant and vowel together must fit.
      expect(
        findSoundRepetitions(
          _seq(['b', 'aɪ', 'b', 'aɪ', 'b', 'aɪ'], length: 160),
        ),
        isEmpty,
      );
    });

    test('all repeats must fall within 1.5 s', () {
      // 3 repeats 700 ms apart span 1,460 ms; 800 ms apart do not.
      expect(
        findSoundRepetitions(_seq(['b', 'b', 'b'], length: 60, gap: 640)),
        hasLength(1),
      );
      expect(
        findSoundRepetitions(_seq(['b', 'b', 'b'], length: 60, gap: 740)),
        isEmpty,
      );
      // The run stops at the window; the repeats inside it still count.
      final found = findSoundRepetitions(
        _seq(['b', 'b', 'b', 'b', 'b'], length: 60, gap: 440),
      );
      expect(found.single.count, 3);
    });

    test('two separate runs are two findings; a vowel start is no run', () {
      final events = [
        ..._seq(['b', 'b', 'b']),
        ..._seq(['ɜː', 'ɜː', 'ɜː'], from: 2000),
        ..._seq(['d', 'ə', 'd', 'ə', 'd'], from: 4000),
      ];
      final found = findSoundRepetitions(events);
      expect(found.map((r) => r.unit), ['b', 'd']);
    });

    test('other languages sounds and stray tokens are no repeated sound', () {
      for (final stray in [
        'ɯ',
        'ɵ',
        'ä',
        'ũ',
        'õ',
        'ja',
        'ju',
        '1',
        '??',
        'ʲ',
      ]) {
        expect(
          findSoundRepetitions(_seq([stray, stray, stray, stray])),
          isEmpty,
          reason: stray,
        );
      }
      // Nor do they count as syllables.
      expect(countSyllables(_seq(['ɯ', 'ä', 'ũ', 'ə'])), 1);
    });

    test('the model\'s special symbols never start a run', () {
      expect(findSoundRepetitions(_seq(['<unk>', '<unk>', '<unk>'])), isEmpty);
    });
  });

  group('acoustic fillers', () {
    // A region 200 ms long holding a schwa and an "m".
    final um = _seq(['ə', 'm'], from: 1000);

    test('empty text is a missed filler, a filler word a confirmed one', () {
      final speech = [_ms(1000, 1200)];
      final missed = findAcousticFillers(
        events: um,
        speech: speech,
        transcript: _said({(900, 1300): ''}),
      );
      expect((missed.missed, missed.confirmed), (1, 0));
      final confirmed = findAcousticFillers(
        events: um,
        speech: speech,
        transcript: _said({(900, 1300): 'Um, uh'}),
      );
      expect((confirmed.missed, confirmed.confirmed), (0, 1));
    });

    test('no overlapping recognised region counts as empty text', () {
      final found = findAcousticFillers(
        events: um,
        speech: [_ms(1000, 1200)],
        transcript: _said({(0, 900): 'hello there'}),
      );
      expect(found.missed, 1);
    });

    test('real words in the region are not a filler', () {
      final found = findAcousticFillers(
        events: um,
        speech: [_ms(1000, 1200)],
        transcript: _said({(900, 1300): 'um right'}),
      );
      expect((found.missed, found.confirmed), (0, 0));
    });

    test('only the filler sounds may be heard', () {
      final found = findAcousticFillers(
        events: _seq(['ə', 'b'], from: 1000),
        speech: [_ms(1000, 1200)],
        transcript: _said({}),
      );
      expect(found.missed, 0);
    });

    test('every filler sound is allowed', () {
      for (final sound in fillerPhonemes) {
        final found = findAcousticFillers(
          events: _seq([sound], from: 1000),
          speech: [_ms(1000, 1200)],
          transcript: _said({}),
        );
        expect(found.missed, 1, reason: sound);
      }
    });

    test('the region must last 150 to 900 ms and hold a sound', () {
      int missed(Segment region, List<PhonemeEvent> events) =>
          findAcousticFillers(
            events: events,
            speech: [region],
            transcript: _said({}),
          ).missed;
      final inside = _seq(['ə'], from: 1000);
      expect(missed(_ms(1000, 1149), inside), 0);
      expect(missed(_ms(1000, 1150), inside), 1);
      expect(missed(_ms(1000, 1900), inside), 1);
      expect(missed(_ms(1000, 1901), inside), 0);
      expect(missed(_ms(3000, 3200), inside), 0);
      expect(missed(_ms(1000, 1200), const []), 0);
    });

    test('several regions are counted one by one', () {
      final events = [
        ..._seq(['ə'], from: 1000),
        ..._seq(['m'], from: 3000),
      ];
      final found = findAcousticFillers(
        events: events,
        speech: [_ms(1000, 1200), _ms(3000, 3200)],
        transcript: _said({(2900, 3300): 'er'}),
      );
      expect((found.missed, found.confirmed), (1, 1));
    });
  });

  group('session flags and the card rule', () {
    TurnPatterns turn(int syllables, int repeats, {int missed = 0}) =>
        TurnPatterns(
          syllables: syllables,
          soundRepetitions: repeats,
          fillers: AcousticFillers(missed: missed, confirmed: 5),
        );

    FluencyFlags flags(int syllables, double? rate) => FluencyFlags(
      syllables: syllables,
      soundRepetitionsPer100Syll: rate,
      shown: false,
    );

    test('a turn is analysed from its sounds, regions and text', () {
      final patterns = analyseTurnPatterns(
        events: [
          ..._seq(['b', 'b', 'b']),
          ..._seq(['ə'], from: 1000),
        ],
        speech: [_ms(1000, 1200)],
        transcript: _said({}),
      );
      expect(patterns.syllables, 1);
      expect(patterns.soundRepetitions, 1);
      expect(patterns.fillers.missed, 1);
    });

    test('totals over the turns', () {
      final f = sessionFlags([
        turn(200, 3, missed: 1),
        turn(100, 6, missed: 2),
      ]);
      expect(f.syllables, 300);
      expect(f.soundRepetitionsPer100Syll, 3);
      expect(f.acousticFillers, 3);
      expect(f.shown, isFalse);
    });

    test('no syllables gives no rate', () {
      final f = sessionFlags([turn(0, 0)]);
      expect(f.soundRepetitionsPer100Syll, isNull);
      expect(sessionFlags(const []).syllables, 0);
    });

    test('qualifying and reaching the threshold', () {
      expect(qualifiesForPatterns(flags(299, 9)), isFalse);
      expect(qualifiesForPatterns(flags(300, 0)), isTrue);
      expect(reachesPatternThreshold(flags(300, 2.99)), isFalse);
      expect(reachesPatternThreshold(flags(300, 3)), isTrue);
      expect(reachesPatternThreshold(flags(300, null)), isFalse);
      expect(reachesPatternThreshold(flags(299, 9)), isFalse);
    });

    test('shown only when 2 of the last 3 qualifying sessions reached it', () {
      final hit = flags(400, 4), miss = flags(400, 1), short = flags(100, 9);
      // Only this session: 1 of 1.
      expect(showPatternCard(hit, const []), isFalse);
      // This and the one before.
      expect(showPatternCard(hit, [hit]), isTrue);
      expect(showPatternCard(hit, [miss, hit]), isTrue);
      expect(showPatternCard(hit, [miss, miss, hit]), isFalse);
      // Short sessions do not count, either way.
      expect(showPatternCard(hit, [short, short, hit]), isTrue);
      expect(showPatternCard(hit, [short, miss, miss, hit]), isFalse);
      // This one must itself reach it.
      expect(showPatternCard(miss, [hit, hit]), isFalse);
      expect(showPatternCard(short, [hit, hit]), isFalse);
    });

    test('flags survive saving; unreadable ones are none', () {
      final f = flags(412, 3.4).copyWith(acousticFillers: 2, shown: true);
      expect(decodeFlags(encodeFlags(f)), f);
      expect(decodeFlags(null), isNull);
      expect(decodeFlags('nonsense'), isNull);
      expect(decodeFlags('{"syllables":"x"}'), isNull);
    });

    test('the constants are the plan\'s', () {
      expect(minPatternSyllables, 300);
      expect(soundRepetitionThreshold, 3);
      expect(patternSessionWindow, 3);
      expect(patternSessionsNeeded, 2);
      expect(
        (minSoundRepeats, soundRepeatWindowMs, soundRepeatMaxMs),
        (3, 1500, 300),
      );
      expect((fillerMinMs, fillerMaxMs), (150, 900));
      expect(fillerPhonemes, {'ə', 'ɜː', 'ʌ', 'ɐ', 'æ', 'ɛ', 'm', 'h'});
      expect(schwaPhonemes, {'ə', 'ɐ'});
      // Shipped off until the owner has measured spike S4.
      expect(kSpeechPatternDetectionValidated, isFalse);
    });
  });
}
