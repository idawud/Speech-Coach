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
passages, the word lists or the notice.

Rules:

- Headwords: every single-word or hyphenated WordNet lemma, with its own casing
  ("April", "march" and "March"). Phrases, digits and full stops are dropped.
- IPA only for words in Britfone. A few words whose capitalised form is said
  differently ("Polish") are listed in `NO_IPA` in `build.py`.
- Up to 4 senses, 2 per part of speech; the part of speech with the most senses
  first. Definitions and examples of at most 200 characters.
- Examples must use the word or a form of it (WordNet examples may use a synonym).
  A word without one gets the shortest passage sentence (3 to 25 words) that has it.
- Words of the day: the words of `wotd_words.txt` (hand-written, British spelling,
  no everyday words) that have IPA and an example and are not offensive; neither the
  word nor its definitions and examples may use a word of `wotd_blocklist.txt`.
  Ordered by a SHA-256 of the word, so every build gives the same order. Changing the
  list changes which words fall on which day.
- Size guard: 10 MB.

The asset format is described at the top of `build.py`; the app reads it in
`lib/data/dictionary/dictionary.dart`. Open English WordNet 2025 has few proper
names (months, days and continents are there; most cities and countries are not).
