# Handoff: Chat phase 5 (speech patterns)

Plan: `docs/chat-plan.md` ("Speech patterns (phase 5)", T14, T15). Branch
`feat/chat-phase5-patterns`, two commits (T14, T15). Nothing here has run on a phone.

## Read this first

- **Everything is switched off.** `kSpeechPatternDetectionValidated = false` in
  `lib/engine/chat/analysis/pattern_validation.dart` is the only switch. While it is
  `false`: no clip is analysed (so clips are deleted exactly as in Phase 2), nothing is
  saved in `flagsJson`, the card cannot appear, no acoustic fillers are counted, and
  Settings shows neither the "Speech-pattern notes" switch nor its help row. Flip it
  to `true` only after spike S4 (below). Tests cover both values
  (`speechPatternDetectionProvider` is the test seam).
- **Not run on a device**: the phoneme model beside the speech model, memory, speed,
  and the whole flow. Only fakes and the host were used.

## What was built

### T14: events, fillers, patterns

- `lib/engine/chat/analysis/` (pure Dart):
  - `pattern_validation.dart`: the switch and every number of the rule.
  - `phoneme_events.dart`: greedy decode of `PhonemePosteriors` into `PhonemeEvent`
    (symbol, start ms, end ms from the frame spans), blank and `<...>` symbols
    dropped, same symbol either side of a blank is two events; `decodePhonemesYielding`
    hands control back every 500 frames (10 s); vowel test (syllable = vowel event).
  - `speech_patterns.dart`: `findSoundRepetitions` (same consonant, or consonant +
    non-schwa vowel, at least 3 times within 1.5 s, each at most 300 ms, only blanks or
    ə/ɐ between; a run counts once), `findFillerRegions` / `findAcousticFillers` (speech
    region 150-900 ms, recognised text empty or only vocal fillers, phonemes all in
    {ə, ɜː, ʌ, ɐ, æ, ɛ, m, h}; all eight are in the 392-token vocab, checked against
    `full-vocab.json`, which `light-vocab.json` equals), `sessionFlags`, and
    `showPatternCard` (the 2-of-the-last-3-qualifying-sessions rule). `encodeFlags` /
    `decodeFlags` for storage.
  - `TurnInput.extraFillers` (metrics calculator): fillers the recogniser wrote nothing
    for are added to the vocal-filler count.
- `lib/engine/chat/patterns/turn_pattern_source.dart`: `TurnPatternSource` and
  `PhonemeEventSource`, which runs the app's `PhonemeRecognizer` (the A2 loader, not
  edited) on the clip and decodes it. Answers over 18 s are run in pieces of 15 s with
  1 s of context each side (wav2vec2 attention is quadratic in length: one pass over
  180 s would need gigabytes); each piece is written beside the clip, deleted straight
  after the model has run on it (also on error and cancel), and the frames are joined
  before decoding, so a repeated sound across a cut is still seen. The tier is the one
  already loaded, else light; `recommendedTier()` is never called (it can run a
  benchmark).
- Vowels and consonants are explicit English symbol sets from the vocabulary
  (`vowelSymbols`, `consonantSymbols`); anything else (other languages' sounds, tone
  digits, `??`, modifiers) is ignored. The same vowel either side of a blank counts as
  two syllables (a long "uh" can read as two); that lowers the per-100 rate, so it errs
  on the safe side.
- Session controller (small edits): optional `patterns` source. The analysis starts
  when recording stops and runs beside recognition. **The next question does not wait
  for it.**
- Saving (`session_record.dart`, `chat_session_screen.dart`): flags go into the
  session's `flagsJson` (`FluencyFlags`: `syllables`, `soundRepetitionsPer100Syll`,
  `acousticFillers`, `shown`). No audio, no events, no per-turn data is saved.
  `analysisVersion` is now **2** (flags are written; acoustic fillers can be in the
  filler count). Older sessions have no flags and show no card.

Choices where the plan is silent:

- At most one analysis runs at a time: if the last answer's is still running (even
  after its 30 s cap, which does not stop the model), the next answer is not analysed
  (`phonemes` null) and its clip goes at once.
- `acousticFillers` in the flags is the **missed** ones (empty recognised text); ones
  the recogniser also wrote down as "um" are already counted and are not added twice.
  Only the missed ones are added to the filler count.
- A run of repeated sounds counts once, however long.
- "At least 2 of the last 3 qualifying sessions" includes the session just finished as
  one of the three; the first long session therefore never shows the card.
- The phoneme tier is the one already loaded (so Read's model is never replaced), else
  light (never the advised tier: asking can run a benchmark mid-conversation).
- The summary decides `shown` when saved, from the earlier sessions' saved flags.
  The card also needs the switch on at the time of viewing.
- When the switch is off, the sounds are not analysed at all.

### Privacy: how long a clip lives

Phase 2 discarded the clip as soon as it was transcribed. With detection on, the clip
now lives until recognition **and** its sound analysis have both finished. The analysis
starts the moment recording stops and the next question does not wait for it, so the
clip can outlive the next question by a few seconds. Concretely (`_listen`,
`_startAnalysis`, `_track`, `_settle` in `chat_session_controller.dart`):

- success: the clip is deleted when the analysis ends, normally a few seconds. If it
  has not ended after `patternAnalysisLimit` (30 s from the end of recording) it is
  given up (the source is told to stop between pieces), the clip is deleted and the
  answer keeps `phonemes: null`;
- pause, end, abandon, dispose, a recognition or recording error, an empty
  recognition: every analysis is cancelled and the clip deleted at once, in `finally`
  or in `_cancelAnalyses`, without waiting; **the finished answers are kept** (without
  sounds). Pieces of a long clip are deleted by the source after each model run;
- nothing is written anywhere else: the posteriors and events stay in memory and only
  the numbers above are saved;
- before saving, the screen awaits `analysesDone` (each analysis is capped at 30 s, so
  at most that long);
- the existing clearing paths are unchanged (Chat tab build, session start, Delete all
  data) and still the safety net after a crash. A crash mid-analysis can leave the clip
  and a piece in `chat_clips`, removed by those paths;
- Tests: `test/ui/chat/session/chat_session_patterns_test.dart` uses a recorder whose
  recordings are real files written when recording starts, and asserts the folder is
  empty after success, slow analysis (the conversation carries on), limit, failed,
  throwing source, pause, end, recognition error, empty recognition, dispose while
  analysing and dispose while recording. `turn_pattern_source_test.dart` asserts no piece
  survives success, failure or cancel.

### T15: card, help, switch

- `lib/ui/chat/patterns/speech_pattern_card.dart`: `SpeechPatternCard` (the plan's
  sentence, four links NHS / STAMMA / ASLTIP / RCSLT, "About these notes", "Turn these
  notes off"), `SpeechHelpScreen` (what it is, what it cannot do, when a note is shown,
  filler sounds, turning it off, the same four links, "If your speech changes
  suddenly, call 999."), `SpeechHelpTile`. The NHS dysarthria link and any
  slurred-speech wording were removed on review; the owner may add them later (resource
  id `nhs-dysarthria` is still in the bundled resources).
- Route `chatSpeechHelpPath` (`/chat/speech-help`, full screen) in `app_router.dart`.
- Summary shows the card only if detection is validated, the switch is on and the saved
  flags say `shown`.
- Settings: the switch is wired (default on, owner decision 4) and a help row; both
  only appear once detection is validated, because before that the switch would do
  nothing.
- Wording is tested: no "stammer", "stutter", "disorder", "diagnosis" or "you have a"
  in the card or help text (link titles that name an organisation, from the approved
  list, are the plan's). Links open only on a tap.

## How to use it (after S4 passes)

1. Set `kSpeechPatternDetectionValidated = true`.
2. Regenerate the goldens listed below on Linux.
3. Put a build on the Pixel 8 Pro and check memory and the time between "I've finished"
   and the next question with detection on (see "Memory and speed").

## S4 measurement steps for the owner

S4 asks: filler precision >= 0.8 and recall >= 0.6; repeated-sound false alarms <= 0.5
per 100 syllables with >= 50% of the real ones caught. It cannot be measured without
your recordings.

1. Record 10-20 clips of 1-3 minutes each, answering Chat-style questions naturally (in
   the voice you will use), in a quiet room and with some background noise, at least
   two speakers if you can. Include fillers ("um", "er", "mm" on their own) and, on
   purpose, some repeated sounds ("b-b-b-but", "ba ba ba"), at least 30 of each over
   the set. Any format ffmpeg reads.
2. For each clip `name.m4a` write `name.labels.json` next to it:
   `{"fillers":[{"startMs":1200,"endMs":1550}],"repetitions":[{"startMs":5300,"endMs":6100}]}`
   (times from the start of the clip; use any audio editor's cursor). You need **at
   least 30 hand labels of each kind** over the set, or the report says FAIL.
3. Fetch the models: the Chat speech model (`python -m tools.models.chat.fetch`) and
   the phoneme model (`python tools/ci/fetch_models.py`; files appear in `.model-cache`
   named by SHA-256: `ee06d16a...` is `light-model.onnx`, `6792ce4b...` is the vocab).
   For the full tier use the full model and its vocab.
4. Run on **Linux or WSL** (on Windows the phoneme model does not load: A2's loader
   gives ONNX Runtime a UTF-8 path, which the Windows library reads as wide characters;
   seen when this was tried here). From the repository root, ffmpeg on PATH:
   ```
   CHAT_S4_DIR=C:/path/to/clips \
   CHAT_S4_MODEL=C:/path/to/light-model.onnx CHAT_S4_VOCAB=C:/path/to/vocab.json \
   flutter test test/engine/chat/patterns/spike_s4_test.dart
   ```
   It prints and writes `report.txt` in the clips folder (not in git), with the numbers
   above and PASS or FAIL for each. It scores fillers **as the app counts them**: only
   regions where the recogniser wrote nothing are predictions, and a label the
   recogniser already wrote down as "um" is left out. (Precision and recall with
   nothing predicted or labelled are 0, not 1.) Run it once with the light model and once with the
   full model; the app uses whichever tier the phone has loaded.
5. If both pass, flip the constant. If not, leave it `false`; the rule constants are all in
   `pattern_validation.dart`, and the rule is in `speech_patterns.dart`.
6. Record the result in `docs/chat-spike.md` (S4).

The harness (`spike_s4_test.dart`, with the pure scoring in `s4_measure.dart`, which has
unit tests) has not run end to end: the speech model loaded here, then the phoneme
model failed on Windows as above. The scoring maths is unit-tested; the wiring is not.

## Memory and speed

- Answers over 18 s run in 15 s pieces (see T14), so peak model memory no longer
  depends on the answer's length. Pieces are written to disk beside the clip (up to
  17 s of 16 kHz audio each, one at a time).
- Loading the phoneme model adds the model's size in memory beside the speech model
  (light tier: 90 MB file, about twice that loaded; full tier: 355 MB file) and, with
  Phase 3, beside the conversation model (1.1 GB). Read already loads it; Chat leaves it
  loaded like Read does (it is the app's shared recognizer; Chat never unloads it).
- Per answer: the worker reads the WAV (or a piece), runs the model and sends the
  frames back (about 392 floats per 20 ms: 3 MB per minute of answer, 9 MB at the 180 s
  cap); the joined frames are decoded and dropped.
- Inference runs in the recognizer's own isolate. The decode (argmax over 392 symbols)
  runs on the main isolate in slices of 500 frames with a yield between; 9,000 frames
  (180 s) decode in a few tens of milliseconds on the host (test prints no figure; the
  test bounds it at 500 ms). Not measured on the phone.
- A phone with little memory should not run this. Device gating is Phase 3's T12; until
  then detection is all-or-nothing by the constant. Consider also gating on the same
  RAM check.
- Each answer is analysed in parallel with recognition and the next question does not
  wait, so the cost is CPU contention with recognition and the next recording, not
  waiting. Unmeasured on a phone. The first analysis of a session also loads the light
  model if none is loaded, in the background.

## Files touched outside new files

`lib/engine/chat/analysis/bands.dart` (`analysisVersion` 2),
`lib/engine/chat/analysis/metrics_calculator.dart` (`extraFillers`),
`lib/ui/chat/session/chat_session_controller.dart`, `lib/ui/chat/chat_session_screen.dart`,
`lib/ui/chat/summary/session_record.dart`, `lib/ui/chat/summary/chat_summary_screen.dart`,
`lib/ui/chat/chat_settings_section.dart`, `lib/ui/chat/chat_routes.dart`,
`lib/ui/shell/app_router.dart`; tests `test/ui/chat/chat_harness.dart`,
`test/data/chat/chat_samples.dart`, `test/ui/chat/chat_session_screen_test.dart`,
`test/ui/chat/summary/session_record_test.dart`, `test/ui/shell/app_router_test.dart`.
No change in `lib/core`, `lib/engine/runtime`, `pubspec.yaml` or Android/iOS code.

## Goldens that change (regenerate on Linux)

`settings_phone` and `settings_tablet` (the Chat section loses its switch row while
detection is off; they change again when the constant is flipped). Nothing else uses the
Chat summary or help screens in a golden.

## Known gaps

- Spike S4 not run; rule thresholds are the plan's, untuned.
- Light-tier quality (PER 24.5%) may make filler precision poor; S4 should be run on both
  tiers.
- A cancelled or given-up analysis keeps the recogniser busy until its current piece
  finishes; the next answer is simply not analysed meanwhile (see T14). Fixed in chat-complete-b: with no model loaded the tier Read would use is loaded
  (Settings' choice, else the full model when it is on the phone, else light).
- Fillers per 100 words divide by the transcript's word count; acoustic fillers are not
  words in it, so the rate can read slightly high.
- The Chat summary shows no per-answer marks for acoustic fillers or repeated sounds.
- The help page and card text have not been reviewed by a speech and language therapist.
  They should be before the switch is flipped.
- Export/import carries the flags inside each conversation's `flagsJson` (contract request 2, done).
