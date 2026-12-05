# Handoff: dictionary and word of the day

Branch `feat/dictionary`.

## What was built

- **Dictionary tab** (`/dictionary`, between Coach and Settings; Settings is now
  branch 5): search with suggestions, a card with the day's words, recent words, and
  a word page with British IPA (Britfone), play and play slowly, definitions and
  playable examples. `lib/ui/dictionary/`.
- **Word of the day**: one local notification a day holding that day's words.
  Off until switched on; 08:00 and 1 word by default, at most 5. Controls are in
  Settings; tapping a notification opens the Dictionary on that day.
- **Data**: `assets/content/dictionary.v2.txt` from Open English WordNet 2025, built
  by `tools/content/dictionary/` (see its README and `report.md`). Every single and
  hyphenated word (74,605 headwords), looked up ignoring case and shown with its own
  casing; IPA only for the 11,112 that Britfone has; playback for all.
- **Size and cost**: 8.30 MB (2.80 MB deflated, about what it adds to a download);
  guard 10 MB. The app keeps the bytes and a headword index and decodes entries on
  demand. In the test VM on this PC: 214 ms to index (off the UI isolate), about
  25 MB more memory, lookup 0.3 ms, suggestions and near matches under 1 ms.
- **Daily words**: the hand-written British-spelling list `wotd_words.txt`, kept to
  words that have IPA and an example (371). The build also drops everyday words:
  those of `common_words.txt` (hand-written) and of the level 1 and 2 passages, with
  their inflections. Every candidate's first meaning and examples were reviewed:
  `wotd_overrides.txt` re-orders or rewords 108 of them and drops 32 (violent or
  martial examples, or only specialist senses).
- **Shared notification set-up**: `lib/ui/settings/local_notifications_init.dart`,
  now used by the daily reminder too.
- `JsonFileCoachStore` takes a `fileName`; dictionary settings and recent words live
  in `dictionary_store.json`. "Delete all data" clears it and cancels the words.
- Licences: owner-approved (2026-12-05) row in `docs/licences.md`, entry on the
  Licences page, full notice in `assets/content/DICTIONARY_LICENSE.txt`.

## How to use

`python -m tools.content.dictionary.build` rebuilds the data (downloads the pinned
release on first use). Nothing in the app uses the network.

## Known gaps and limits

- Notifications are booked 28 days ahead and topped up at each app start (a cold
  start, not a resume). Without one for 4 weeks they stop.
- Every start brings the bookings into line with the saved setting, cancelling any
  left over while it is off. All changes run one at a time through
  `WordOfDayController`. If changing the time or count fails while on, the setting is
  unchanged but bookings may be a mix of old and new until the next start.
- Re-booking, changing the settings and switching off cancel only pending
  notifications; delivered ones stay in the tray (switching off and "Delete all
  data" leave them too). A day still in the tray is not booked again. If today's was
  delivered and dismissed and the time is then moved later, it is shown again.
- The word-of-the-day settings are not part of progress export / import
  (`ProgressBackup` is frozen; see `docs/contract-requests/dictionary.md`). Import
  leaves them as they are.
- Open English WordNet 2025 has few proper names: months, days, continents and some
  adjectives ("British", "Ghanaian") are there, but "London", "Ghana" and "Paris"
  are not. They show "isn't in the offline dictionary" (with playback). Adding them
  needs a second source, which needs the owner's approval.
- Phrases ("ice cream") and lemmas with digits or full stops are dropped. Function
  words such as "the" are not in WordNet.
- 27% of headwords have an example sentence. Examples come only from WordNet, under
  their own sense. The reader and word page still understand "From your reading
  passages" examples, but the build no longer makes any.
- Inflected forms come from a build-time table. A word that is a headword in its own
  right ("making", "used", "stopped") shows only its own entry, except irregular
  forms ("saw", "are", "found"), which show the base too. Of 3,231 -d, -ing and -s
  forms of 1,077 Britfone verbs ending in "e", 888 are headwords in their own right
  and none leads to a different word.
- Comparatives ("bigger") are found only if WordNet lists them. "its" and "us" have
  no entry. "it's" and similar contractions show "not found".
- A capitalised word shares its IPA with the lower-case Britfone word. Known
  exceptions are listed in `NO_IPA` (`build.py`); there may be others.
- Definitions are WordNet's, mostly in American spelling, shown with British IPA.
  Headwords include both spellings.
- The day's card is worked out when the screen builds; an app left open past
  midnight shows yesterday's word until the screen rebuilds.
- Only 371 daily words qualify (IPA, an example, not everyday, reviewed), 6 above the
  bundle test's minimum: they repeat after 74 days at 5 words a day, 371 days at 1.
  "Everyday" is a judgement made by hand, so
  some may still seem ordinary or too specialised; move those to `common_words.txt`.
  Dropping the IPA requirement would give several times as many, most without IPA.
- The lists and the review of meanings were done by hand by one reviewer. Many first
  meanings are still WordNet's wording, in American spelling and sometimes formal. For
  91 of the 371 the meaning shown first has no example of its own. Review `wotd_words.txt`,
  `common_words.txt`, `wotd_overrides.txt` and `wotd_blocklist.txt`.
- At large text sizes, other tab labels ("Practise", "Progress", "Settings") can
  break onto two lines on narrow phones now that there are six tabs.
- The dictionary build is not in CI (it needs the download).

## Not verified

- On a phone or emulator: notification delivery, tap deep links (app closed and in
  the background), rescheduling after a reboot, the permission prompt, switching
  off, and text-to-speech. Checklist:
  1. Switch word of the day on for 2 minutes from now; the notification arrives.
  2. Tap it with the app closed: the Dictionary opens on that day.
  3. Tap it with the app in the background: the same.
  4. Reboot: the next day's notification is still pending.
  5. Switch off: none arrive.
  6. Deny permission: a message appears and the switch stays off.

The Home, Settings and Dictionary goldens were regenerated on a Linux CI runner on
2026-12-05.

## Checks run (Windows host, 2026-12-05)

- `dart format`, `flutter analyze --fatal-infos`: clean.
- `flutter test --coverage --exclude-tags golden,perf`: 1592 passed, 46 skipped,
  2 failed. Coverage: engine 87.6%, practice 99.6%, data 93.1%, ui 96.8%.
- `flutter test --tags perf --concurrency=1`: passed.
- `pytest tools/ --cov`: 328 passed, 13 failed, 93.22% coverage; `ruff` clean.
- Licence, content and both build `--check` runs: passed.

The failures also happen on a clean copy of `main` on this host:

- `test/e2e/fixture_clips_test.dart` (device copy of the clips) and
  `licences_screen_test.dart` "the asset files exist and are bundled" (it looks for
  an LF line ending in `pubspec.yaml`, which is checked out with CRLF here).
- The same 13 Python tests (the same test ids fail on both).
- 13 CI-variant goldens (home, onboarding, practise, progress, read, results, fix,
  settings tablet) differ on this host. A copy of the last commit gives the same
  tests and the same differences, so the uncommitted changes alter no golden.

## Differences from the plan

- The upstream Princeton notice reads "WordNet 3.1 Copyright 2011" (in the release's
  `WNDB_License.txt`), not 3.0 / 2006; the docs and notice follow the file.
- Headwords are all single-word lemmas, not only Britfone ones, and the asset is a
  line-based text file, not JSON (approved follow-up).
- `wnlmf.parse` returns lemma to forms; the build derives the form to lemma map.
- Senses: the part of speech with the most senses comes first.
- Daily words come from a curated list instead of rules on length and passage level;
  a blocked word anywhere in a definition or example, or an offensive first sense,
  still rules a word out. The bundle test now asks for more than 365 candidates
  (it asked for two years at 5 a day).
- The word-list test used "rumour" as its British-spelling example; it is now an
  everyday word, so the test looks for "demeanour".
- The tab is labelled "Dictionary", and "Define" only on the bottom bar when the
  word would break in two (narrower than 360 dp, or large text on narrow phones).
- Switching on or changing a setting books first and saves only on success, like the
  daily reminder.
- One existing assertion in `settings_screen_test.dart` is now scoped to the
  "Reminder time" row, because both time rows read 08:00 there.
