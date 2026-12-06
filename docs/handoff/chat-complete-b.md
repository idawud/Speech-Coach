# Handoff: Chat completion, part B

Branch `feat/chat-complete-b` (from `main`, which has Chat phases 1-5). Five small
tasks, one commit each. Nothing was run on a phone.

## What was built

1. **Leftover recordings cleared at start-up.** `chatClipsStartupProvider`
   (`lib/ui/chat/chat_ui_providers.dart`) empties only `<app support>/chat_clips`; the
   app listens to it once per launch in `CoachApp` (`lib/app.dart`), fire and forget.
   `ChatClips.tryClear` now catches everything (also errors), so it never throws. Read's
   `recordings` folder is never touched. Tests: `test/ui/chat/chat_clips_startup_test.dart`.
2. **Conversations in export and import** (contract request 2).
   - `ProgressBackup` has one new optional field, `chat` (a map), with no schema bump:
     an old file has none and imports as before; an older app ignores it.
   - `lib/data/chat/chat_backup.dart` writes and reads the section (text and figures
     only: no audio, no paths, no ids; turns are nested in their session). It validates
     everything (dates, enums, figures must be JSON) before any change.
   - `ChatRepository.replaceAll` (Chat's own interface; drift version in one
     transaction, in-memory version) replaces all sessions with fresh ids, oldest first.
   - Settings: Export adds the section; Import parses it first, stops open
     conversations, replaces the conversations, then imports the progress; if the
     progress import fails the conversations are put back, so a failed import changes
     nothing. A file with no `chat` section (old file) leaves conversations alone; a
     section from a newer app (`version` > 1) is ignored; a malformed one is "not a
     backup". Delete all is unchanged (it already clears Chat).
   - "Send feedback with progress" does NOT include conversations (only Export does).
   - Chat settings (the `chat_store.json` switches) are not backed up.
   - Tests: `test/data/chat/chat_backup_test.dart` (round trip, old file, bad files,
     newer section, no audio keys, 1,000 sessions), `test/ui/settings/settings_chat_backup_test.dart`.
3. **Pattern-analysis tier.** `PhonemeEventSource` takes `preferredTier`. With no model
   loaded it uses that tier only if its model is on the phone (`isTierAvailable`),
   else light; a loaded tier is always kept, so two tiers are never loaded. The
   provider passes Read's rule (`preferredTier`: Settings' choice, else full when
   downloaded). `recommendedTier()` (the benchmark) is never called. `lib/engine/runtime` untouched.
4. **Downloader disk full.** `FullModelDownloader._fetch` wrote inside the stream
   callback, so a failed write went to the zone and the download hung. The write is
   now caught, completes the download with the error and cancels the stream; the
   existing handler then marks it failed with "Not enough space on this phone to
   download the model: ... errno = 28" (Chat's `_plainError` matches that text too).
   The `.part` file is kept (as for every other failure) so a retry resumes, and
   `receivedBytes` matches the disk. New optional constructor parameter `openPart` (tests).
5. **Per-answer marks in the summary.** Each answer's saved figures gain a `patterns`
   key (`repeatedSounds`, `extraFillers`), written only when its sounds were analysed
   (so only with detection on). `TurnPatternMarks`
   (`lib/ui/chat/patterns/turn_pattern_marks.dart`) shows "Repeated sounds heard: N" and
   "Extra filler sounds heard: N" with an icon and a spoken label ("... This can be
   wrong."), plus one note that the app often mis-hears and can't diagnose. Hidden
   while `kSpeechPatternDetectionValidated` is false, when the user's switch is off, and
   in sessions without flags. Sessions saved before this have no per-answer data, so no marks.

## Files touched outside Chat's own folders (all authorised)

- `lib/core/models/progress_backup.dart` plus its regenerated `.freezed.dart`/`.g.dart`
  (frozen; one additive optional field). Other generated files that build_runner
  rewrote (line endings only) were reverted.
- `lib/app.dart` (one `ref.listen` and one import).
- `lib/ui/settings/settings_screen.dart` (export/import wiring, `_importAll`).
- `lib/engine/runtime/model_downloader.dart` (task 4) and its test.
- `docs/contract-requests/chat.md` (request 2 done, request 4 dropped: the file only
  ever listed three; 4 is recorded as dropped), `docs/handoff/chat-phase5.md` (two gap lines).
- Not touched: `chat_session_controller.dart`, the reply cleaner, `lib/core/contracts/`, `CLAUDE.md`, `.gitignore`.

## Goldens that may change (regenerate on Linux)

None expected. The summary with detection off is unchanged; `settings_*` goldens
are unaffected (no visible change in Settings).

## Device steps for the owner

1. Kill the app mid-answer in Chat (recording), relaunch: the folder
   `<app support>/chat_clips` is empty after start-up (Read recordings remain).
2. Export progress after two conversations; open the JSON: a `chat` section with
   text and numbers, no audio. Delete all data, import the file: both conversations are
   back in Chat's history. Import an older file: conversations stay.
3. With the full model downloaded but not loaded and detection switched on in a
   test build, check the first answer's analysis loads the full tier (Read loads
   it too); with only the light model it uses light.
4. Fill the phone storage during the full-model download: it should fail, not hang,
   and a retry after freeing space resumes.
5. With `kSpeechPatternDetectionValidated = true` in a test build, finish a
   conversation: answers with repeated or extra filler sounds show the small notes.

## Known gaps

- Chat settings are not in the export; models are not (by design).
- An import is atomic for each store (conversations, progress); the two together
  are made safe by restoring the conversations on failure, which is best effort
  if the second write also fails (logged).
- Per-answer marks give counts, not positions in the text (the saved data has none).
- The pattern tier follows Read's rule, not `recommendedTier()`, so a user who
  downloaded the full model on a phone advised light gets the full tier for the
  analysis (as for Read).
- `ProgressBackup.chat` is a plain map; its shape is owned by `chat_backup.dart`.

## Review fixes (second round)

- Import now checks the progress part first (same rules as `parseBackup`: decodes as a
  backup, schema 1 to current) before stopping conversations or replacing any, so a
  rejected file changes and stops nothing. The rollback after a real write failure
  catches every error. The confirmation text says conversations are replaced and an open one stops.
- Pattern tier (supersedes item 3's tier rule): with nothing loaded the light tier is
  used, unless the phone reports at least 6000 MiB of RAM (unknown means light) and Read's
  rule says full and it is on the phone. Reason: on a 4 GB phone the 355 MB full phoneme
  model beside the speech model and the 1.1 GB language model risks being killed. The
  advised tier / benchmark is never asked and two tiers are never loaded.
- The "sound notes can be wrong" line shows only when an answer actually has a mark.
- Downloader: a failing `closeSync` cannot hide the disk-full error; `sub.cancel()`
  errors are swallowed.
