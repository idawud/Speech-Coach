"""Builds the offline dictionary bundle (dev-side only).

Inputs:
  data/english-wordnet-2025.xml.gz        Open English WordNet (fetch.py; not committed)
  assets/content/britfone.v1.tsv          which words the app can show IPA for
  tools/content/passages/*.txt            example sentences when WordNet has none
  tools/content/dictionary/wotd_words.txt hand-written words of the day (British spelling)
  tools/content/dictionary/wotd_blocklist.txt, LICENSE_NOTICE.txt

Outputs (committed):
  assets/content/dictionary.v2.txt
  assets/content/DICTIONARY_LICENSE.txt
  tools/content/dictionary/report.md

    python -m tools.content.dictionary.build                  # fetch if needed, build
    python -m tools.content.dictionary.build --source X.gz    # build from a given file
    python -m tools.content.dictionary.build --check          # fail if outputs differ

Every single-word or hyphenated WordNet lemma is a headword, with its own casing
("April"). Phrases and lemmas with digits or full stops are dropped.

Asset format (UTF-8, LF), read by lib/data/dictionary/dictionary.dart::

    #dictionary 2
    #source<TAB>attribution
    #wotd<TAB>words of the day, space separated, in order
    #forms<TAB>form=headword, space separated
    headword<TAB>flags<TAB>sense<TAB>sense...    (sorted by lower-case headword)

flags is "b" when Britfone has the word's pronunciation, else empty. A sense is the
part of speech letter, the definition and then any examples, each preceded by
U+001F (from WordNet) or U+001E (from the app's passages).

Not part of the CI `content` job: it needs the download.
"""

from __future__ import annotations

import argparse
import hashlib
import re
import sys
import zlib
from dataclasses import dataclass
from pathlib import Path

from tools.content.build import SENTENCE_END, parse_sources
from tools.content.dictionary import fetch, wnlmf
from tools.content.dictionary.wnlmf import SenseRaw

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent.parent.parent
ASSET = Path("assets/content/dictionary.v2.txt")
LICENCE_ASSET = Path("assets/content/DICTIONARY_LICENSE.txt")
REPORT = Path("tools/content/dictionary/report.md")
BRITFONE = Path("assets/content/britfone.v1.tsv")
PASSAGES = Path("tools/content/passages")
BLOCKLIST = Path("tools/content/dictionary/wotd_blocklist.txt")
WOTD_WORDS = Path("tools/content/dictionary/wotd_words.txt")
NOTICE = Path("tools/content/dictionary/LICENSE_NOTICE.txt")

VERSION = 2
SOURCE = (
    "Open English WordNet 2025 (CC BY 4.0), derived from Princeton WordNet "
    "(WordNet License); filtered and shortened by Speech Coach. "
    "See DICTIONARY_LICENSE.txt."
)
MAX_BYTES = 10 * 1024 * 1024
MAX_SENSES = 4
MAX_PER_POS = 2
MAX_DEFINITION = 200
MAX_EXAMPLE = 200
MAX_EXAMPLES_PER_WORD = 2
MAX_SENTENCE_WORDS = 25
MIN_SENTENCE_WORDS = 3
WOTD_SEED = "speech-coach-wotd-v1:"
POS_ORDER = "nvar"
HEADWORD = re.compile(r"[A-Za-z]+(?:['-][A-Za-z]+)*")
SINGLE_LETTERS = ("a", "I")
# Capitalisation changes how these are said and Britfone has only one of the two, so the
# other casing shows no IPA.
NO_IPA = frozenset({"Job", "Nice", "Polish", "Reading", "august"})
WORDNET_MARK, PASSAGE_MARK = "\x1f", "\x1e"
OFFENSIVE = re.compile(r"\b(offensive|derogatory|obscene|vulgar|slur)", re.IGNORECASE)
_VOWELS = "aeiou"


class BuildError(Exception):
    """Invalid input or output."""


def britfone_words(tsv: str) -> list[str]:
    """The words of the runtime Britfone table."""
    return [
        line.split("\t", 1)[0]
        for line in tsv.splitlines()
        if line and not line.startswith("#") and "\t" in line
    ]


def inflections(word: str) -> set[str]:
    """[word] and its regular -s, -ed and -ing forms."""
    out = {word}
    if len(word) < 2 or "'" in word:
        return out
    consonant_y = word.endswith("y") and word[-2] not in _VOWELS
    # Plural / third person.
    if consonant_y:
        out.add(word[:-1] + "ies")
    elif word.endswith(("s", "x", "z", "ch", "sh", "o")):
        out |= {word + "es", word + "s"} if word.endswith("o") else {word + "es"}
    else:
        out.add(word + "s")
    # Past and -ing.
    short = re.fullmatch(r"[^aeiou]*[aeiou][^aeiouwxy]", word) is not None
    doubles = short or re.search(r"[^aeiou][aeiou][^aeiouwxy]$", word) is not None
    if doubles:
        out |= {word + word[-1] + "ed", word + word[-1] + "ing"}
    if not short:  # "hop" must not match "hoped" / "hoping"
        if consonant_y:
            out.add(word[:-1] + "ied")
        elif word.endswith("e"):
            out.add(word + "d")
        else:
            out.add(word + "ed")
        if word.endswith("ie"):
            out.add(word[:-2] + "ying")
        elif word.endswith("e") and not word.endswith("ee"):
            out.add(word[:-1] + "ing")
        else:
            out.add(word + "ing")
    return out


def mention_pattern(word: str, forms: set[str] = frozenset()) -> re.Pattern[str]:
    """Matches [word], a regular inflection of it or one of [forms] as a whole word."""
    options = sorted(inflections(word) | set(forms), key=lambda w: (-len(w), w))
    body = "|".join(re.escape(w).replace("'", "['’]") for w in options)
    return re.compile(rf"(?<![\w'’-])(?:{body})(?:['’]s)?(?![\w'’-])", re.IGNORECASE)


def example_mentions(example: str, word: str, forms: set[str] = frozenset()) -> bool:
    return mention_pattern(word, forms).search(example) is not None


def passage_sentences(passages_dir: Path) -> list[tuple[int, str]]:
    """(level, sentence) for every sentence of the library passages."""
    out = []
    for path in sorted(passages_dir.glob("level*.txt")):
        for src in parse_sources(path.read_text(encoding="utf-8"), path.name):
            for paragraph in src.text.split("\n\n"):
                start = 0
                for end in [m.end() for m in SENTENCE_END.finditer(paragraph)] + [len(paragraph)]:
                    sentence = paragraph[start:end].strip()
                    start = end
                    if sentence:
                        out.append((src.level, sentence))
    return out


def shortest_sentences(sentences: list[tuple[int, str]]) -> dict[str, list[str]]:
    """token -> sentences containing it (usable length), shortest first."""
    usable = sorted(
        {s for _, s in sentences if MIN_SENTENCE_WORDS <= len(s.split()) <= MAX_SENTENCE_WORDS},
        key=lambda s: (len(s.split()), len(s), s),
    )
    index: dict[str, list[str]] = {}
    for sentence in usable:
        for token in dict.fromkeys(tokens(sentence)):
            index.setdefault(token, []).append(sentence)
    return index


def tokens(text: str) -> list[str]:
    """Lower-case words, curly apostrophes straightened, possessive 's removed."""
    found = re.findall(r"[a-z]+(?:'[a-z]+)*", text.replace("’", "'").lower())
    return [t[:-2] if t.endswith("'s") else t for t in found]


def passage_example(
    word: str, forms: set[str], index: dict[str, list[str]], exact: bool = False
) -> str | None:
    """The shortest passage sentence containing [word] or one of its forms.

    With [exact] (capitalised words) the sentence must have the word as written.
    """
    wanted = {w.lower() for w in inflections(word) | forms}
    found = [s for token in wanted for s in index.get(token, [])]
    if exact:
        pattern = re.compile(rf"(?<![\w'’-]){re.escape(word)}(?![\w-])")
        found = [s for s in found if pattern.search(s)]
    return min(found, key=lambda s: (len(s.split()), len(s), s), default=None)


def truncate(text: str, limit: int) -> str:
    """[text] cut at a word boundary to at most [limit] characters."""
    if len(text) <= limit:
        return text
    cut = text[: limit - 1]
    if " " in cut:
        cut = cut[: cut.rindex(" ")]
    return cut.rstrip(" ,;:(") + "…"


def pick_senses(senses: list[SenseRaw]) -> list[SenseRaw]:
    """Up to [MAX_SENSES], at most [MAX_PER_POS] per part of speech.

    The part of speech with the most senses comes first (a stand-in for "most common").
    Every part of speech gets its first sense before any gets a second. Within a part
    of speech the WordNet order is kept.
    """
    by_pos: dict[str, list[SenseRaw]] = {}
    for sense in senses:
        group = by_pos.setdefault(sense.pos, [])
        if all(s.definition != sense.definition for s in group):
            group.append(sense)
    order = sorted(by_pos, key=lambda p: (-len(by_pos[p]), POS_ORDER.index(p)))
    taken = {p: 0 for p in order}
    left = MAX_SENSES
    for rank in range(MAX_PER_POS):
        for pos in order:
            if left and len(by_pos[pos]) > rank:
                taken[pos] += 1
                left -= 1
    return [s for pos in order for s in by_pos[pos][: taken[pos]]]


def build_entry(
    word: str,
    senses: list[SenseRaw],
    forms: set[str],
    sentences: dict[str, list[str]],
    has_twin: bool = False,
) -> list[dict]:
    """Sense dicts for one headword: {"p", "d"} plus "x" and "s" when there is an example.

    [has_twin] says a lower-case word is spelt like this capitalised one ("May" and
    "may"); passage sentences then belong to the lower-case word only.
    """
    pattern = mention_pattern(word, forms)
    out, used = [], set()
    for sense in pick_senses(senses):
        item = {"p": sense.pos, "d": truncate(sense.definition, MAX_DEFINITION)}
        if len(used) < MAX_EXAMPLES_PER_WORD:
            for example in sense.examples:
                if len(example) <= MAX_EXAMPLE and example not in used and pattern.search(example):
                    used.add(example)
                    item["x"], item["s"] = [example], "w"
                    break
        out.append(item)
    capitalised = word != word.lower()
    if not used and out and not (capitalised and has_twin):
        sentence = passage_example(word, forms, sentences, exact=capitalised)
        if sentence:
            out[0]["x"], out[0]["s"] = [wnlmf.clean(sentence)], "p"
    return out


def load_blocklist(text: str) -> set[str]:
    return {w for line in text.splitlines() for w in line.split("#", 1)[0].split()}


def is_offensive(senses: list[dict]) -> bool:
    """True when the first sense (shown in the notification) or every sense is marked."""
    marked = [bool(OFFENSIVE.search(s["d"])) for s in senses]
    return marked[0] or all(marked)


def entry_tokens(senses: list[dict]) -> set[str]:
    """Every word of an entry's definitions and examples."""
    return {t for s in senses for text in (s["d"], *s.get("x", ())) for t in tokens(text)}


def wotd_candidates(
    entries: dict[str, list[dict]],
    pronounced: set[str],
    words: set[str],
    blocklist: set[str],
) -> list[str]:
    """The [words] that can be a word of the day, in a fixed pseudo-random order.

    Each needs a lower-case entry, a Britfone pronunciation and an example. A blocklisted
    word also rules out any entry whose definitions or examples use it.
    """
    blocked = {w for b in blocklist for w in inflections(b)}
    usable = [
        word
        for word in words
        if word == word.lower()
        and word in entries
        and word in pronounced
        and any("x" in s for s in entries[word])
        and word not in blocked
        and blocked.isdisjoint(entry_tokens(entries[word]))
        and not is_offensive(entries[word])
    ]
    return sorted(usable, key=lambda w: hashlib.sha256((WOTD_SEED + w).encode()).hexdigest())


def form_map(entries: dict[str, list[dict]], forms: dict[str, set[str]]) -> dict[str, str]:
    """Irregular (and listed) form, lower case -> headword, for forms that are not headwords."""
    keys = {w.lower() for w in entries}
    out: dict[str, str] = {}
    for lemma in sorted(entries):
        for form in sorted(forms.get(lemma, ())):
            if HEADWORD.fullmatch(form) and form.lower() not in keys:
                out.setdefault(form.lower(), lemma)
    return out


def entry_line(word: str, senses: list[dict], pronounced: bool) -> str:
    fields = [word, "b" if pronounced else ""]
    for sense in senses:
        mark = PASSAGE_MARK if sense.get("s") == "p" else WORDNET_MARK
        fields.append(sense["p"] + sense["d"] + "".join(mark + x for x in sense.get("x", ())))
    return "\t".join(fields)


def dump_asset(
    entries: dict[str, list[dict]],
    pronounced: set[str],
    forms: dict[str, str],
    candidates: list[str],
) -> str:
    """The deterministic asset text (format in the module docstring)."""
    lines = [
        f"#dictionary {VERSION}",
        f"#source\t{SOURCE}",
        "#wotd\t" + " ".join(candidates),
        "#forms\t" + " ".join(f"{f}={w}" for f, w in sorted(forms.items())),
    ]
    lines += [
        entry_line(w, entries[w], w in pronounced)
        for w in sorted(entries, key=lambda w: (w.lower(), w))
    ]
    return "\n".join(lines) + "\n"


def dump_report(stats: dict[str, int]) -> str:
    def pct(n: int, of: str) -> str:
        return f"{100 * n / max(1, stats[of]):.1f}%"

    return "\n".join(
        [
            "# Dictionary build report",
            "",
            "Generated by `tools/content/dictionary/build.py`. Do not edit by hand.",
            "",
            f"- Source: `{fetch.FILE_NAME}` ({fetch.RELEASE}), SHA-256 `{fetch.SOURCE_SHA256}`",
            f"- Headwords: {stats['entries']} ({stats['capitalised']} capitalised,"
            f" {stats['hyphenated']} hyphenated)",
            f"- Britfone words: {stats['britfone']}, of which {stats['covered']}"
            f" ({pct(stats['covered'], 'britfone')}) have a definition",
            f"- Headwords with IPA (in Britfone): {stats['pronounced']}"
            f" ({pct(stats['pronounced'], 'entries')})",
            f"- With an example: {stats['with_example']}"
            f" ({pct(stats['with_example'], 'entries')} of headwords)",
            f"  - from WordNet: {stats['wordnet_example']}",
            f"  - from the app's passages: {stats['passage_example']}",
            f"- Senses: {stats['senses']}",
            f"- Other forms mapped to a headword: {stats['forms']}",
            f"- Words of the day: {stats['candidates']} of {stats['listed']} in `wotd_words.txt`"
            f" are usable ({stats['candidates'] // 5} days at 5 words a day before repeating,"
            f" {stats['candidates']} days at 1)",
            f"- Asset size: {stats['bytes']} bytes ({stats['bytes'] / 1e6:.2f} MB;"
            f" limit {MAX_BYTES} bytes)",
            f"- Deflated (about what it adds to a download): {stats['deflated'] / 1e6:.2f} MB",
            "",
        ]
    )


@dataclass
class BuildOutput:
    files: dict[Path, str]
    stats: dict[str, int]


def build(root: Path, source_xml: Path, max_bytes: int = MAX_BYTES) -> BuildOutput:
    """Builds every output in memory. Raises [BuildError] on invalid input."""
    britfone = set(britfone_words((root / BRITFONE).read_text(encoding="utf-8")))
    senses, forms = wnlmf.parse(source_xml)
    index = shortest_sentences(passage_sentences(root / PASSAGES))

    words = {w for w in senses if HEADWORD.fullmatch(w) and (len(w) > 1 or w in SINGLE_LETTERS)}
    entries = {
        w: build_entry(
            w, senses[w], forms.get(w, set()), index, has_twin=w != w.lower() and w.lower() in words
        )
        for w in sorted(words)
    }
    pronounced = {w for w in entries if w.lower() in britfone and w not in NO_IPA}
    if not pronounced:
        raise BuildError("no headword is in both Britfone and the wordnet")

    listed = load_blocklist((root / WOTD_WORDS).read_text(encoding="utf-8"))
    blocklist = load_blocklist((root / BLOCKLIST).read_text(encoding="utf-8"))
    candidates = wotd_candidates(entries, pronounced, listed, blocklist)
    mapped = form_map(entries, forms)

    asset = dump_asset(entries, pronounced, mapped, candidates)
    size = len(asset.encode("utf-8"))
    if size > max_bytes:
        raise BuildError(f"{ASSET.name} is {size} bytes, over the {max_bytes} byte limit")

    sources = [next((s["s"] for s in e if "s" in s), None) for e in entries.values()]
    stats = {
        "britfone": len(britfone),
        "covered": len(britfone & {w.lower() for w in entries}),
        "entries": len(entries),
        "capitalised": sum(1 for w in entries if w != w.lower()),
        "hyphenated": sum(1 for w in entries if "-" in w),
        "pronounced": len(pronounced),
        "with_example": sum(1 for s in sources if s),
        "wordnet_example": sources.count("w"),
        "passage_example": sources.count("p"),
        "senses": sum(len(e) for e in entries.values()),
        "forms": len(mapped),
        "listed": len(listed),
        "candidates": len(candidates),
        "bytes": size,
        "deflated": len(zlib.compress(asset.encode("utf-8"), 9)),
    }
    files = {
        root / ASSET: asset,
        root / LICENCE_ASSET: (root / NOTICE).read_text(encoding="utf-8"),
        root / REPORT: dump_report(stats),
    }
    return BuildOutput(files, stats)


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Build the dictionary bundle")
    parser.add_argument("--source", type=Path, help="WN-LMF .xml.gz (default: pinned download)")
    parser.add_argument("--check", action="store_true", help="fail if outputs differ")
    parser.add_argument("--root", type=Path, default=ROOT)
    args = parser.parse_args(argv)
    try:
        source = args.source or fetch.fetch()
        out = build(args.root, source)
    except (BuildError, fetch.FetchError) as e:
        print(f"dictionary build FAILED: {e}", file=sys.stderr)
        return 1
    if args.check:
        stale = [
            p.relative_to(args.root).as_posix()
            for p, text in out.files.items()
            if not p.exists() or p.read_text(encoding="utf-8") != text
        ]
        if stale:
            print("dictionary build: committed outputs are stale or hand-edited:", *stale)
            print("Run `python -m tools.content.dictionary.build` and commit the result.")
            return 1
        print("dictionary build: outputs up to date")
        return 0
    for path, text in out.files.items():
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text, encoding="utf-8", newline="\n")
    s = out.stats
    print(
        f"dictionary build: {s['entries']} words, {s['with_example']} with an example, "
        f"{s['candidates']} word-of-the-day candidates, {s['bytes']} bytes"
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
