# tools/content/dictionary

Builds the offline dictionary from Open English WordNet 2025 (CC BY 4.0 plus the
WordNet licence; see docs/licences.md). Dev-side only, standard library only.

```bash
python -m tools.content.dictionary.build          # downloads on first use, then builds
python -m tools.content.dictionary.build --check  # committed outputs up to date?
python -m tools.content.dictionary.fetch --print-hash
pytest tools/content/dictionary
```

The download goes to `data/` (gitignored) and is checked against the SHA-256 pinned
in `fetch.py`. Outputs, all committed: `assets/content/dictionary.v2.txt`,
`assets/content/DICTIONARY_LICENSE.txt` and `report.md`. Not part of the CI
`content` job, which has no download: rerun it after changing Britfone, the
the word lists or the notice. It takes under a minute.

Rules:

- Headwords: every single-word or hyphenated WordNet lemma, with its own casing
  ("April", "march" and "March"). Phrases, digits and full stops are dropped.
- IPA only for words in Britfone. A few words whose capitalised form is said
  differently ("Polish") are listed in `NO_IPA` in `build.py`.
- Up to 4 senses, 2 per part of speech; the part of speech with the most senses
  first. Definitions and examples of at most 200 characters.
- Examples come only from the WordNet sense they are shown under, and must use the
  word or a form of it (WordNet examples may use a synonym). Nothing fills the gap:
  sentences from elsewhere cannot be matched to a sense reliably.
- Inflected forms are resolved at build time (`form_map`): irregular forms written
  out in `build.py`, WordNet's listed forms and regular -s, -ed and -ing spellings.
  Lemmas Britfone has win over ones it lacks ("lens", not "lense"), then the lemma
  with more senses. At most two per form. The app adds one rule (drop a final "s"
  from a noun or verb), so forms it gets right are not stored.
- Words of the day: the words of `wotd_words.txt` (hand-written, British spelling,
  no everyday words) that have IPA and an example and are not offensive; neither the
  word nor its definitions and examples may use a word of `wotd_blocklist.txt`.
- Everyday words are never a word of the day: the build drops every word of
  `common_words.txt` (hand-written: function words and ordinary verbs, nouns and
  adjectives) and of the level 1 and 2 passages, with their regular and irregular
  inflections ("have", "had", "codes"). To retire a daily word that turns out to be
  ordinary, add it to `common_words.txt` and remove it from `wotd_words.txt`; a test
  checks that the two do not overlap. The words stay in the dictionary.
- Hand review: `wotd_overrides.txt` picks the sense shown first for a daily word
  (optionally with a definition written for the app, in British spelling and not
  copied from any dictionary) or drops it from the daily words. It changes the entry
  itself, so the word page, card and notification agree. The build fails if a named
  word or sense is gone or the sense is ambiguous. Review the first meaning and the
  examples of any new daily word and add a line here if needed.
  Ordered by a SHA-256 of the word, so every build gives the same order. Changing the
  list changes which words fall on which day.
- Size guard: 10 MB.

The asset format is described at the top of `build.py`; the app reads it in
`lib/data/dictionary/dictionary.dart`. Open English WordNet 2025 has few proper
names (months, days and continents are there; most cities and countries are not).
