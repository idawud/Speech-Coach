/// The one switch for speech-pattern detection, and the exact numbers it uses.
/// Pure Dart.
library;

/// Whether speech-pattern detection (repeated sounds, acoustic fillers and the
/// summary card) is switched on for everyone.
///
/// It stays `false` until the owner has measured spike S4 on recordings with
/// hand-labelled fillers and repeated sounds (steps in
/// `docs/handoff/chat-phase5.md`) and the results meet the plan: filler precision at
/// least 0.8 and recall at least 0.6, and at most 0.5 false alarms per 100 syllables
/// for repeated sounds with at least half of the real ones caught. Only then change
/// it to `true`, in this one place.
///
/// While it is `false`: no clip is analysed (so each clip is deleted as early as
/// before), nothing is saved, no card is shown, and Settings has no switch for it.
const bool kSpeechPatternDetectionValidated = false;

/// Fewest syllables (vowel sounds) a session needs before its rate counts.
const int minPatternSyllables = 300;

/// Repeated sounds per 100 syllables from which a session "reaches" the threshold.
/// An unverified screening reference, never presented as diagnostic.
const double soundRepetitionThreshold = 3;

/// How many of the latest qualifying sessions are looked at.
const int patternSessionWindow = 3;

/// How many of those must have reached the threshold.
const int patternSessionsNeeded = 2;

/// A repeated sound is at least this many times in a row.
const int minSoundRepeats = 3;

/// All repeats of a sound lie within this long.
const int soundRepeatWindowMs = 1500;

/// Each repeat is at most this long.
const int soundRepeatMaxMs = 300;

/// Shortest speech region that can be an acoustic filler.
const int fillerMinMs = 150;

/// Longest speech region that can be an acoustic filler.
const int fillerMaxMs = 900;

/// The only sounds a region may hold to be an acoustic filler (all are in the
/// 392-token vocabulary of both phoneme models).
const Set<String> fillerPhonemes = {'ə', 'ɜː', 'ʌ', 'ɐ', 'æ', 'ɛ', 'm', 'h'};

/// Sounds that may sit between repeats of a sound.
const Set<String> schwaPhonemes = {'ə', 'ɐ'};
