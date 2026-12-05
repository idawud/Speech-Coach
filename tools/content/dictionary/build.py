"""Builds the offline dictionary bundle (dev-side only).

Inputs:
  data/english-wordnet-2025.xml.gz        Open English WordNet (fetch.py; not committed)
  assets/content/britfone.v1.tsv          which words the app can show IPA for
  tools/content/dictionary/wotd_words.txt hand-written words of the day (British spelling)
  tools/content/dictionary/common_words.txt  everyday words, never a word of the day
  tools/content/passages/level1.txt, level2.txt  their words are never one either
  tools/content/dictionary/wotd_overrides.txt  hand review: first meanings and drops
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
    #forms<TAB>form=headword,headword space separated
    headword<TAB>flags<TAB>sense<TAB>sense...    (sorted by lower-case headword)

flags is "b" when Britfone has the word's pronunciation, else empty. A sense is the
part of speech letter, the definition and then any examples, each preceded by
U+001F. Examples come only from the WordNet sense they are shown under.

#forms maps an inflected form to the headwords it belongs to, best first. The app
has one rule of its own: a form ending in "s" belongs to the lower-case noun or verb
without the "s". Only forms for which that rule is wrong or silent are listed. A
form that is itself a lower-case headword is listed only if it is in IRREGULAR
("saw" is also shown under "see").

Not part of the CI `content` job: it needs the download.
"""

from __future__ import annotations

import argparse
import hashlib
import os
import re
import sys
import zlib
from dataclasses import dataclass, replace
from pathlib import Path

from tools.content.build import parse_sources
from tools.content.dictionary import fetch, wnlmf
from tools.content.dictionary.wnlmf import SenseRaw

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent.parent.parent
ASSET = Path("assets/content/dictionary.v2.txt")
LICENCE_ASSET = Path("assets/content/DICTIONARY_LICENSE.txt")
REPORT = Path("tools/content/dictionary/report.md")
BRITFONE = Path("assets/content/britfone.v1.tsv")
BLOCKLIST = Path("tools/content/dictionary/wotd_blocklist.txt")
WOTD_WORDS = Path("tools/content/dictionary/wotd_words.txt")
NOTICE = Path("tools/content/dictionary/LICENSE_NOTICE.txt")
COMMON_WORDS = Path("tools/content/dictionary/common_words.txt")
OVERRIDES = Path("tools/content/dictionary/wotd_overrides.txt")
EASY_PASSAGES = (
    Path("tools/content/passages/level1.txt"),
    Path("tools/content/passages/level2.txt"),
)

VERSION = 2
SOURCE = (
    "Open English WordNet 2025 (CC BY 4.0), derived from Princeton WordNet "
    "(WordNet License); filtered, shortened and partly reworded by Speech Coach. "
    "See DICTIONARY_LICENSE.txt."
)
MAX_BYTES = 10 * 1024 * 1024
MAX_SENSES = 4
MAX_PER_POS = 2
MAX_DEFINITION = 200
MAX_EXAMPLE = 200
MAX_EXAMPLES_PER_WORD = 2
MAX_LEMMAS = 2
WOTD_SEED = "speech-coach-wotd-v1:"
POS_ORDER = "nvar"
HEADWORD = re.compile(r"[A-Za-z]+(?:['-][A-Za-z]+)*")
SINGLE_LETTERS = ("a", "I")
# Capitalisation changes how these are said and Britfone has only one of the two, so the
# other casing shows no IPA.
NO_IPA = frozenset({"Job", "Nice", "Polish", "Reading", "august"})
EXAMPLE_MARK = "\x1f"
# "base past participle ..." (and the forms of be, have, do, go, say), then plurals.
# Ordinary English, written out here; WordNet lists only some of them.
IRREGULAR_TEXT = """
be am is are was were been being; have has had having; do does did done doing;
go goes went gone going; say says said; arise arose arisen; awake awoke awoken;
bear bore borne; beat beaten; become became; begin began begun; bend bent; bind bound;
bite bit bitten; bleed bled; blow blew blown; break broke broken; breed bred;
bring brought; build built; burn burnt; buy bought; catch caught; choose chose chosen;
cling clung; come came; creep crept; deal dealt; dig dug; draw drew drawn;
dream dreamt; drink drank drunk; drive drove driven; dwell dwelt; eat ate eaten;
fall fell fallen; feed fed; feel felt; fight fought; find found; flee fled; fling flung;
fly flew flown; forbid forbade forbidden; forget forgot forgotten;
forgive forgave forgiven; freeze froze frozen; get got gotten; give gave given;
grind ground; grow grew grown; hang hung; hear heard; hide hid hidden; hold held;
keep kept; kneel knelt; know knew known; lay laid; lead led; lean leant; leap leapt;
learn learnt; leave left; lend lent; lie lay lain; light lit; lose lost; make made;
mean meant; meet met; mistake mistook mistaken; pay paid; ride rode ridden;
ring rang rung; rise rose risen; run ran; see saw seen; seek sought; sell sold;
send sent; sew sewn; shake shook shaken; shine shone; shoot shot; show shown;
shrink shrank shrunk; sing sang sung; sink sank sunk; sit sat; slay slew slain;
sleep slept; slide slid; sling slung; smell smelt; sow sown; speak spoke spoken;
speed sped; spell spelt; spend spent; spill spilt; spin spun; spit spat; spoil spoilt;
spring sprang sprung; stand stood; steal stole stolen; stick stuck; sting stung;
stink stank stunk; stride strode stridden; strike struck stricken; string strung;
strive strove striven; swear swore sworn; sweep swept; swell swollen; swim swam swum;
swing swung; take took taken; teach taught; tear tore torn; tell told; think thought;
throw threw thrown; tread trod trodden; understand understood; wake woke woken;
wear wore worn; weave wove woven; weep wept; win won; wind wound; withdraw withdrew
withdrawn; wring wrung; write wrote written;
man men; woman women; child children; foot feet; tooth teeth; goose geese;
mouse mice; louse lice; ox oxen; knife knives; wife wives; half halves; self selves;
shelf shelves; wolf wolves; thief thieves; loaf loaves; calf calves; axe axes; axis axes
"""
# Form -> bases.
IRREGULAR: dict[str, list[str]] = {}
for _group in IRREGULAR_TEXT.split(";"):
    _base, *_forms = _group.split()
    for _form in _forms:
        IRREGULAR.setdefault(_form, []).append(_base)
# Wrong or missing in the rules below. WordNet itself lists "singing" under "singe".
KEEP_E = ("ee", "oe", "ye")
KEEPS_E = frozenset({"binge", "singe", "swinge", "tinge", "twinge", "whinge"})
EITHER_E = frozenset({"age", "queue"})
WRONG_FORMS = frozenset({("singe", "singing")})
CAPITALISED_PLURAL = re.compile(r"[A-Z][a-z]{3,}")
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


def plural_forms(word: str) -> set[str]:
    """The regular plural (also the third person singular) of [word]."""
    if len(word) < 2 or "'" in word:
        return set()
    if word.endswith("y") and word[-2] not in _VOWELS:
        return {word[:-1] + "ies"}
    if word.endswith(("o", "ch")):
        return {word + "es", word + "s"}  # "goes", "pianos", "churches", "stomachs"
    if word.endswith("z") and not word.endswith("zz"):
        return {word + "es", word + "zes"}  # "waltzes", "quizzes"
    if word.endswith(("s", "x", "z", "sh")):
        return {word + "es"}
    return {word + "s"}


def tense_forms(word: str) -> set[str]:
    """The regular -ed and -ing forms of [word]."""
    out: set[str] = set()
    if len(word) < 2 or "'" in word:
        return out
    consonant_y = word.endswith("y") and word[-2] not in _VOWELS
    short = re.fullmatch(r"[^aeiou]*[aeiou][^aeiouwxy]", word) is not None
    doubles = short or re.search(r"[^aeiou][aeiou][^aeiouwxy]$", word) is not None
    if doubles:
        out |= {word + word[-1] + "ed", word + word[-1] + "ing"}
    if short:  # "hop" must not match "hoped" / "hoping"
        return out
    if consonant_y:
        out.add(word[:-1] + "ied")
    elif word.endswith("e"):
        out.add(word + "d")
    else:
        out.add(word + "ed")
    if word.endswith("ie"):
        out.add(word[:-2] + "ying")
    elif word.endswith(KEEP_E) or word in KEEPS_E:
        out.add(word + "ing")  # "seeing", "dyeing", "singeing"
    elif word.endswith("e"):
        out.add(word[:-1] + "ing")
        if word in EITHER_E:
            out.add(word + "ing")
    else:
        out.add(word + "ing")
    return out


def inflections(word: str) -> set[str]:
    """[word] and its regular -s, -ed and -ing forms."""
    return {word} | plural_forms(word) | tense_forms(word)


def mention_pattern(word: str, forms: set[str] = frozenset()) -> re.Pattern[str]:
    """Matches [word], a regular inflection of it or one of [forms] as a whole word."""
    options = sorted(inflections(word) | set(forms), key=lambda w: (-len(w), w))
    body = "|".join(re.escape(w).replace("'", "['’]") for w in options)
    return re.compile(rf"(?<![\w'’-])(?:{body})(?:['’]s)?(?![\w'’-])", re.IGNORECASE)


def example_mentions(example: str, word: str, forms: set[str] = frozenset()) -> bool:
    return mention_pattern(word, forms).search(example) is not None


def tokens(text: str) -> list[str]:
    """Lower-case words, curly apostrophes straightened, possessive 's removed."""
    found = re.findall(r"[a-z]+(?:'[a-z]+)*", text.replace("’", "'").lower())
    return [t[:-2] if t.endswith("'s") else t for t in found]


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


@dataclass(frozen=True)
class Override:
    """The sense of a word to show first, optionally reworded."""

    pos: str
    start: str
    definition: str = ""


def load_overrides(text: str) -> tuple[dict[str, Override], set[str]]:
    """The first senses and the dropped words of the overrides file."""
    firsts: dict[str, Override] = {}
    drops: set[str] = set()
    for line in text.splitlines():
        if not line.strip() or line.startswith("#"):
            continue
        fields = [f.strip() for f in line.split("|")]
        if len(fields) not in (3, 4) or not all(fields):
            raise BuildError(f"{OVERRIDES.name}: bad line {line!r}")
        word, pos, start = fields[:3]
        if word in firsts or word in drops:
            raise BuildError(f"{OVERRIDES.name}: {word} is listed twice")
        if pos == "drop":
            drops.add(word)
        elif pos in POS_ORDER:
            new = fields[3] if len(fields) == 4 else ""
            if len(new) > MAX_DEFINITION:
                raise BuildError(f"{OVERRIDES.name}: definition of {word} is too long")
            firsts[word] = Override(pos, start, new)
        else:
            raise BuildError(f"{OVERRIDES.name}: bad part of speech in {line!r}")
    return firsts, drops


def first_sense(word: str, senses: list[SenseRaw], override: Override) -> list[SenseRaw]:
    """The shown senses with the overridden one first. Raises [BuildError] when stale."""
    found = [s for s in senses if s.pos == override.pos and s.definition.startswith(override.start)]
    if len({s.definition for s in found}) != 1:
        raise BuildError(
            f"{OVERRIDES.name}: stale override: {len(found)} senses of {word!r} are "
            f"{override.pos!r} starting {override.start!r}"
        )
    chosen = found[0]
    first = replace(chosen, definition=override.definition or chosen.definition)
    out, same_pos = [first], 1
    for sense in pick_senses(senses):
        if sense.definition == chosen.definition and sense.pos == chosen.pos:
            continue
        if sense.pos == chosen.pos:
            if same_pos == MAX_PER_POS:
                continue
            same_pos += 1
        out.append(sense)
    return out[:MAX_SENSES]


def build_entry(
    word: str,
    senses: list[SenseRaw],
    forms: set[str],
    override: Override | None = None,
) -> list[dict]:
    """Sense dicts for one headword: {"p", "d"} plus "x" when the sense has an example.

    An example is only ever taken from its own sense, and must use the word or a form
    of it.
    """
    pattern = mention_pattern(word, forms)
    out, used = [], set()
    shown = first_sense(word, senses, override) if override else pick_senses(senses)
    for sense in shown:
        item = {"p": sense.pos, "d": truncate(sense.definition, MAX_DEFINITION)}
        if len(used) < MAX_EXAMPLES_PER_WORD:
            for example in sense.examples:
                if len(example) <= MAX_EXAMPLE and example not in used and pattern.search(example):
                    used.add(example)
                    item["x"] = [example]
                    break
        out.append(item)
    return out


def load_blocklist(text: str) -> set[str]:
    return {w for line in text.splitlines() for w in line.split("#", 1)[0].split()}


def everyday_words(words: set[str], common: set[str]) -> set[str]:
    """What [common] rules out: its words, their regular and irregular inflections and
    any of [words] that one of them is an inflection of ("keys" rules out "key")."""
    out = {f for w in common for f in inflections(w)}
    out |= {f for f, bases in IRREGULAR.items() if not common.isdisjoint(bases)}
    out |= {base for f in common for base in IRREGULAR.get(f, ())}
    return out | {w for w in words if not inflections(w).isdisjoint(common)}


def passage_words(text: str) -> set[str]:
    """The words of a passage source file."""
    return {t for source in parse_sources(text) for t in tokens(source.text)}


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
    common: set[str] = frozenset(),
) -> list[str]:
    """The [words] that can be a word of the day, in a fixed pseudo-random order.

    Each needs a lower-case entry, a Britfone pronunciation and an example. A blocklisted
    word also rules out any entry whose definitions or examples use it. A [common] word
    is never a candidate, nor is an inflection or the base of one.
    """
    blocked = {w for b in blocklist for w in inflections(b)}
    everyday = everyday_words(words, common)
    usable = [
        word
        for word in words
        if word == word.lower()
        and word in entries
        and word in pronounced
        and any("x" in s for s in entries[word])
        and word not in blocked
        and word not in everyday
        and blocked.isdisjoint(entry_tokens(entries[word]))
        and not is_offensive(entries[word])
    ]
    return sorted(usable, key=lambda w: hashlib.sha256((WOTD_SEED + w).encode()).hexdigest())


def form_map(
    senses: dict[str, list[SenseRaw]],
    words: set[str],
    pronounced: set[str],
    wordnet_forms: dict[str, set[str]],
) -> dict[str, list[str]]:
    """Inflected form (lower case) -> headwords, best first (see the module docstring).

    The best lemma is one given by IRREGULAR, then one the app can pronounce (others
    are then dropped: "cooky", "lense"), then the one with most senses of the part of
    speech that makes the form.
    """
    lower = {w for w in words if w == w.lower()}
    found: dict[str, dict[str, int]] = {}  # form -> lemma -> senses behind it

    def add(form: str, lemma: str, weight: int) -> None:
        if HEADWORD.fullmatch(form) and form != lemma.lower():
            lemmas = found.setdefault(form.lower(), {})
            lemmas[lemma] = max(weight, lemmas.get(lemma, 0))

    for lemma in words:
        nouns = sum(1 for s in senses[lemma] if s.pos == "n")
        verbs = sum(1 for s in senses[lemma] if s.pos == "v")
        if lemma in lower:
            if nouns:
                for form in plural_forms(lemma):
                    add(form, lemma, nouns)
            if verbs:
                for form in plural_forms(lemma) | tense_forms(lemma):
                    add(form, lemma, verbs)
        elif nouns and CAPITALISED_PLURAL.fullmatch(lemma):
            for form in plural_forms(lemma):
                add(form.lower(), lemma, nouns)
        for form in wordnet_forms.get(lemma, ()):
            if (lemma, form) not in WRONG_FORMS:
                add(form, lemma, nouns + verbs or len(senses[lemma]))

    out: dict[str, list[str]] = {}
    for form in sorted(set(found) | set(IRREGULAR)):
        curated = [b for b in IRREGULAR.get(form, ()) if b in words]
        if form in lower and not curated:
            continue
        others = {w: n for w, n in found.get(form, {}).items() if w not in curated}
        # A form listed in IRREGULAR already has its base ("are" is not just "ar").
        if curated and form in lower:
            others = {}
        if any(w in pronounced for w in others):
            others = {w: n for w, n in others.items() if w in pronounced}
        ranked = sorted(
            others,
            key=lambda w: (w not in lower, -others[w], -len(os.path.commonprefix([w, form])), w),
        )
        lemmas = (curated + ranked)[:MAX_LEMMAS]
        if lemmas and (form in lower or lemmas != default_lemmas(form, senses, lower)):
            out[form] = lemmas
    return out


def default_lemmas(form: str, senses: dict[str, list[SenseRaw]], lower: set[str]) -> list[str]:
    """What the app's own rule gives for [form] (see the module docstring)."""
    base = form[:-1]
    if form.endswith("s") and len(base) > 1 and base in lower:
        if any(s.pos in "nv" for s in senses[base]):
            return [base]
    return []


def entry_line(word: str, senses: list[dict], pronounced: bool) -> str:
    fields = [word, "b" if pronounced else ""]
    for sense in senses:
        fields.append(
            sense["p"] + sense["d"] + "".join(EXAMPLE_MARK + x for x in sense.get("x", ()))
        )
    return "\t".join(fields)


def dump_asset(
    entries: dict[str, list[dict]],
    pronounced: set[str],
    forms: dict[str, list[str]],
    candidates: list[str],
) -> str:
    """The deterministic asset text (format in the module docstring)."""
    lines = [
        f"#dictionary {VERSION}",
        f"#source\t{SOURCE}",
        "#wotd\t" + " ".join(candidates),
        "#forms\t" + " ".join(f"{f}={','.join(w)}" for f, w in sorted(forms.items())),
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
            f"- Senses: {stats['senses']}",
            f"- Inflected forms listed: {stats['forms']}",
            f"- Words of the day: {stats['candidates']} of {stats['listed']} in `wotd_words.txt`"
            f" are usable ({stats['candidates'] // 5} days at 5 words a day before repeating,"
            f" {stats['candidates']} days at 1)",
            f"- Hand review (`wotd_overrides.txt`): {stats['first_chosen']} words with a chosen"
            f" first meaning ({stats['reworded']} of them reworded), {stats['dropped']} dropped",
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

    words = {w for w in senses if HEADWORD.fullmatch(w) and (len(w) > 1 or w in SINGLE_LETTERS)}
    firsts, drops = load_overrides((root / OVERRIDES).read_text(encoding="utf-8"))
    if missing := sorted((set(firsts) | drops) - words):
        raise BuildError(f"{OVERRIDES.name}: stale override: no headword {missing}")
    entries = {
        w: build_entry(w, senses[w], forms.get(w, set()), firsts.get(w)) for w in sorted(words)
    }
    pronounced = {w for w in entries if w.lower() in britfone and w not in NO_IPA}
    if not pronounced:
        raise BuildError("no headword is in both Britfone and the wordnet")

    listed = load_blocklist((root / WOTD_WORDS).read_text(encoding="utf-8"))
    blocklist = load_blocklist((root / BLOCKLIST).read_text(encoding="utf-8"))
    common = load_blocklist((root / COMMON_WORDS).read_text(encoding="utf-8"))
    for path in EASY_PASSAGES:
        common |= passage_words((root / path).read_text(encoding="utf-8"))
    candidates = wotd_candidates(entries, pronounced, listed - drops, blocklist, common)
    mapped = form_map(senses, words, pronounced, forms)

    asset = dump_asset(entries, pronounced, mapped, candidates)
    size = len(asset.encode("utf-8"))
    if size > max_bytes:
        raise BuildError(f"{ASSET.name} is {size} bytes, over the {max_bytes} byte limit")

    stats = {
        "britfone": len(britfone),
        "covered": len(britfone & {w.lower() for w in entries}),
        "entries": len(entries),
        "capitalised": sum(1 for w in entries if w != w.lower()),
        "hyphenated": sum(1 for w in entries if "-" in w),
        "pronounced": len(pronounced),
        "with_example": sum(1 for e in entries.values() if any("x" in s for s in e)),
        "senses": sum(len(e) for e in entries.values()),
        "forms": len(mapped),
        "listed": len(listed),
        "first_chosen": len(firsts),
        "reworded": sum(1 for o in firsts.values() if o.definition),
        "dropped": len(drops),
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
