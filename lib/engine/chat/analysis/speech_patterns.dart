/// Repeated sounds and filler sounds found in the phoneme events of an answer, and
/// the rule for showing the summary card. Pure Dart.
///
/// Not detectable here, and so never claimed: blocks, prolongations, tension,
/// avoidance, voice disorders, dysarthria, cluttering, and sound substitutions
/// (which are mixed up with accent).
library;

import 'dart:convert';

import '../../../core/models/segment.dart';
import '../asr/speech_transcriber.dart';
import 'lexicons.dart';
import 'metrics.dart';
import 'pattern_validation.dart';
import 'phoneme_events.dart';
import 'tokens.dart';

/// A sound said again and again in a short time.
class SoundRepetition {
  /// Creates a finding: [unit] heard [count] times from [startMs] to [endMs].
  const SoundRepetition({
    required this.unit,
    required this.count,
    required this.startMs,
    required this.endMs,
  });

  /// The consonant, or consonant and vowel, that was repeated.
  final String unit;

  /// How many times, at least [minSoundRepeats].
  final int count;

  /// Start of the first repeat.
  final int startMs;

  /// End of the last repeat.
  final int endMs;
}

/// Same consonant (or consonant and vowel) at least [minSoundRepeats] times within
/// [soundRepeatWindowMs], each at most [soundRepeatMaxMs] long, with nothing but
/// blanks or a schwa between. A run counts once.
List<SoundRepetition> findSoundRepetitions(List<PhonemeEvent> events) {
  final found = <SoundRepetition>[];
  var i = 0;
  while (i < events.length) {
    final run = _runAt(events, i);
    if (run == null) {
      i++;
    } else {
      found.add(run.repetition);
      i = run.next;
    }
  }
  return found;
}

({SoundRepetition repetition, int next})? _runAt(
  List<PhonemeEvent> events,
  int start,
) {
  final first = events[start];
  if (!isConsonantSymbol(first.symbol)) return null;
  final vowel = start + 1 < events.length ? events[start + 1] : null;
  final withVowel =
      vowel != null &&
      isVowelSymbol(vowel.symbol) &&
      !schwaPhonemes.contains(vowel.symbol);
  if (withVowel) {
    final run = _repeats(events, start, vowel.symbol);
    if (run != null) return run;
  }
  return _repeats(events, start, null);
}

/// The repeats of the unit that begins at [start]: its consonant, then [vowel].
({SoundRepetition repetition, int next})? _repeats(
  List<PhonemeEvent> events,
  int start,
  String? vowel,
) {
  final consonant = events[start].symbol;
  final size = vowel == null ? 1 : 2;
  final windowStart = events[start].startMs;
  var count = 0;
  var at = start;
  var end = start;
  while (at + size <= events.length) {
    final unitEnd = events[at + size - 1].endMs;
    if (events[at].symbol != consonant ||
        (vowel != null && events[at + 1].symbol != vowel) ||
        unitEnd - events[at].startMs > soundRepeatMaxMs ||
        unitEnd - windowStart > soundRepeatWindowMs) {
      break;
    }
    count++;
    end = at + size;
    at = end;
    while (at < events.length && schwaPhonemes.contains(events[at].symbol)) {
      at++;
    }
  }
  if (count < minSoundRepeats) return null;
  return (
    repetition: SoundRepetition(
      unit: vowel == null ? consonant : '$consonant$vowel',
      count: count,
      startMs: windowStart,
      endMs: events[end - 1].endMs,
    ),
    next: end,
  );
}

/// Acoustic fillers of one answer.
class AcousticFillers {
  /// Creates the count.
  const AcousticFillers({this.confirmed = 0, this.missed = 0});

  /// Filler sounds the recogniser also wrote down as "um", "uh" and so on (already
  /// in the filler count).
  final int confirmed;

  /// Filler sounds the recogniser wrote nothing for: extra fillers.
  final int missed;
}

/// A speech region that is an acoustic filler.
class FillerRegion {
  /// Creates the finding. [missed] is true when the recogniser wrote nothing for it.
  const FillerRegion({required this.region, required this.missed});

  /// Where it is in the recording.
  final Segment region;

  /// True when the recognised text was empty, false when it was a vocal filler.
  final bool missed;
}

/// The speech regions of [fillerMinMs] to [fillerMaxMs] whose recognised text is
/// empty or only vocal fillers and in which only [fillerPhonemes] were heard.
///
/// [speech] are the voice detector's regions without padding.
List<FillerRegion> findFillerRegions({
  required List<PhonemeEvent> events,
  required List<Segment> speech,
  required Transcript transcript,
}) {
  final found = <FillerRegion>[];
  for (final region in speech) {
    final from = region.start.inMilliseconds, to = region.end.inMilliseconds;
    if (to - from < fillerMinMs || to - from > fillerMaxMs) continue;
    final inside = [
      for (final e in events)
        if ((e.startMs + e.endMs) / 2 >= from && (e.startMs + e.endMs) / 2 < to)
          e,
    ];
    if (inside.isEmpty ||
        !inside.every((e) => fillerPhonemes.contains(e.symbol))) {
      continue;
    }
    final words = tokenize(
      [
        for (final t in transcript.regions)
          if (t.region.start < region.end && t.region.end > region.start)
            t.text,
      ].join(' '),
    );
    if (words.isEmpty) {
      found.add(FillerRegion(region: region, missed: true));
    } else if (words.every(vocalFillers.contains)) {
      found.add(FillerRegion(region: region, missed: false));
    }
  }
  return found;
}

/// [findFillerRegions], counted.
AcousticFillers findAcousticFillers({
  required List<PhonemeEvent> events,
  required List<Segment> speech,
  required Transcript transcript,
}) {
  final regions = findFillerRegions(
    events: events,
    speech: speech,
    transcript: transcript,
  );
  return AcousticFillers(
    confirmed: regions.where((r) => !r.missed).length,
    missed: regions.where((r) => r.missed).length,
  );
}

/// What was found in one answer.
class TurnPatterns {
  /// Creates the findings.
  const TurnPatterns({
    required this.syllables,
    required this.soundRepetitions,
    required this.fillers,
  });

  /// Vowel sounds heard.
  final int syllables;

  /// Runs of repeated sounds.
  final int soundRepetitions;

  /// Filler sounds.
  final AcousticFillers fillers;
}

/// Finds the patterns in one answer.
TurnPatterns analyseTurnPatterns({
  required List<PhonemeEvent> events,
  required List<Segment> speech,
  required Transcript transcript,
}) => TurnPatterns(
  syllables: countSyllables(events),
  soundRepetitions: findSoundRepetitions(events).length,
  fillers: findAcousticFillers(
    events: events,
    speech: speech,
    transcript: transcript,
  ),
);

/// The findings of a whole conversation, without the card decision ([FluencyFlags.shown]
/// is false: that needs the earlier conversations, see [showPatternCard]).
FluencyFlags sessionFlags(List<TurnPatterns> turns) {
  final syllables = turns.fold(0, (sum, t) => sum + t.syllables);
  final repetitions = turns.fold(0, (sum, t) => sum + t.soundRepetitions);
  return FluencyFlags(
    syllables: syllables,
    soundRepetitionsPer100Syll: syllables == 0
        ? null
        : repetitions * 100 / syllables,
    acousticFillers: turns.fold<int>(0, (sum, t) => sum + t.fillers.missed),
    shown: false,
  );
}

/// Whether [flags] come from a conversation long enough to judge.
bool qualifiesForPatterns(FluencyFlags flags) =>
    flags.syllables >= minPatternSyllables;

/// Whether a qualifying conversation reached [soundRepetitionThreshold].
bool reachesPatternThreshold(FluencyFlags flags) =>
    qualifiesForPatterns(flags) &&
    (flags.soundRepetitionsPer100Syll ?? 0) >= soundRepetitionThreshold;

/// Whether the card is shown for [current]: it qualifies and reaches the
/// threshold, and at least [patternSessionsNeeded] of the latest
/// [patternSessionWindow] qualifying conversations (this one and [earlier], newest
/// first) did.
bool showPatternCard(FluencyFlags current, List<FluencyFlags> earlier) {
  if (!reachesPatternThreshold(current)) return false;
  final recent = [
    current,
    ...earlier.where(qualifiesForPatterns),
  ].take(patternSessionWindow);
  return recent.where(reachesPatternThreshold).length >= patternSessionsNeeded;
}

/// [flags] as saved.
String encodeFlags(FluencyFlags flags) => jsonEncode(flags.toJson());

/// Saved flags, or null when there are none or they cannot be read.
FluencyFlags? decodeFlags(String? json) {
  if (json == null) return null;
  try {
    return FluencyFlags.fromJson(jsonDecode(json) as Map<String, dynamic>);
  } on Object {
    return null;
  }
}
