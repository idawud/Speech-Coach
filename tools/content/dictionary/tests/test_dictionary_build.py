import re
from pathlib import Path

import pytest

from tools.content.dictionary import build as b
from tools.content.dictionary import fetch, wnlmf
from tools.content.dictionary.wnlmf import SenseRaw

WORDNET = Path(__file__).parent / "fixtures" / "mini-wn.xml.gz"

TSV = "# Britfone\n" + "".join(
    f"{w}\tx\n"
    for w in ("abandon bright ghost lantern london mouse murder nitwit quietly vehicle zzz".split())
)


@pytest.fixture
def root(tmp_path):
    def write(path, text):
        f = tmp_path / path
        f.parent.mkdir(parents=True, exist_ok=True)
        f.write_text(text, encoding="utf-8")

    write(b.BRITFONE, TSV)
    write(b.BLOCKLIST, "# comment\nmurder  # inline comment\n")
    write(
        b.WOTD_WORDS,
        "# comment\nquietly abandon mouse bright lantern\nmurder nitwit vehicle London zzz\n",
    )
    write(b.COMMON_WORDS, "# everyday words\nhave code\n")
    write(b.OVERRIDES, "# none\n")
    write(b.EASY_PASSAGES[0], "# comment\n=== l1-001 | Tea\nCould I have a cup of tea?\n")
    write(b.EASY_PASSAGES[1], "=== l2-001 | Home\nI go home.\n")
    write(b.NOTICE, "Princeton WordNet. CC BY 4.0.\n")
    return tmp_path


def read_asset(text):
    """The asset as a dict, the reverse of [b.dump_asset]."""
    lines = text.split("\n")
    assert lines.pop() == ""
    assert lines[0] == "#dictionary 2"
    head = dict(line.split("\t", 1) for line in lines[1:4])
    entries, pronounced = {}, set()
    for line in lines[4:]:
        word, flags, *fields = line.split("\t")
        senses = []
        for field in fields:
            definition, *examples = field[1:].split(b.EXAMPLE_MARK)
            sense = {"p": field[0], "d": definition}
            if examples:
                sense["x"] = examples
            senses.append(sense)
        entries[word] = senses
        if flags == "b":
            pronounced.add(word)
    return {
        "source": head["#source"],
        "entries": entries,
        "pronounced": pronounced,
        "forms": {
            form: lemmas.split(",")
            for form, lemmas in (pair.split("=") for pair in head["#forms"].split())
        },
        "wordOfDay": head["#wotd"].split(),
    }


def built(root):
    out = b.build(root, WORDNET)
    return read_asset(out.files[root / b.ASSET]), out


def test_parse_reads_senses_in_order_and_forms():
    senses, forms = wnlmf.parse(WORDNET)
    assert [s.definition for s in senses["abandon"]] == [
        "leave behind",
        "give up",
        "a third verb sense that is over the cap per part of speech",
        "lack of restraint",
    ]
    assert senses["abandon"][0].examples == ("they deserted the ship", "We abandoned the old car")
    assert senses["bright"][0].pos == "a"  # satellite
    assert forms == {"mouse": {"mice"}}
    assert "ghost" not in senses  # missing synset
    assert "ignored" not in senses  # unknown part of speech
    assert "London" in senses


def test_synonym_only_examples_are_dropped(root):
    asset, _ = built(root)
    abandon = asset["entries"]["abandon"]
    assert abandon[0] == {
        "p": "v",
        "d": "leave behind",
        "x": ["We abandoned the old car"],
    }
    assert abandon[1]["x"] == ["abandon all hope"]
    # Two examples per word at most: the noun sense keeps none.
    assert abandon[2] == {"p": "n", "d": "lack of restraint"}
    assert len(abandon) == 3


def test_irregular_forms_count_and_are_mapped(root):
    asset, _ = built(root)
    assert asset["entries"]["mouse"][0]["x"] == ["the mice ate the cheese"]
    # Regular plurals the app can work out are not listed.
    assert asset["forms"]["mice"] == ["mouse"]
    assert asset["forms"]["abandoned"] == ["abandon"]
    assert "lanterns" not in asset["forms"]


def test_an_example_only_ever_comes_from_its_own_sense(root):
    # Passage sentences used to fill the gap and landed on the wrong sense ("may",
    # the shrub, with "Some schools may close").
    asset, out = built(root)
    assert "x" not in asset["entries"]["quietly"][0]
    assert "x" not in asset["entries"]["bright"][0]
    assert out.stats["with_example"] == 6
    assert not hasattr(b, "passage_example")
    senses = [SenseRaw("n", "a shrub"), SenseRaw("v", "be allowed", ("You may go",))]
    assert b.build_entry("may", senses, set()) == [
        {"p": "n", "d": "a shrub"},
        {"p": "v", "d": "be allowed", "x": ["You may go"]},
    ]


def test_every_single_word_lemma_is_a_headword_with_its_casing(root):
    asset, out = built(root)
    # In lower-case order. "ghost" has no synset; London is in Britfone as "london".
    assert list(asset["entries"]) == [
        "abandon",
        "bright",
        "lantern",
        "London",
        "mouse",
        "murder",
        "nitwit",
        "quietly",
        "vehicle",
    ]
    assert asset["pronounced"] == set(asset["entries"])
    assert out.stats["capitalised"] == 1
    assert out.stats["covered"] == 9


def test_only_britfone_words_are_marked_as_pronounced(root):
    (root / b.BRITFONE).write_text("lantern\tx\n", encoding="utf-8")
    asset, _ = built(root)
    assert asset["pronounced"] == {"lantern"}
    assert len(asset["entries"]) == 9
    assert asset["wordOfDay"] == ["lantern"]


def test_phrases_digits_and_stray_letters_are_dropped(root, monkeypatch):
    sense = [SenseRaw("n", "a thing")]
    lemmas = "bath well-being can't DNA April a x I ice_cream 3D e.g. 'hood".split()
    lemmas += ["ice cream", "polish", "Polish"]
    monkeypatch.setattr(b.wnlmf, "parse", lambda _: ({w: sense for w in lemmas}, {}))
    (root / b.BRITFONE).write_text("polish\tx\nbath\tx\n", encoding="utf-8")
    asset, _ = built(root)
    assert list(asset["entries"]) == [
        "a",
        "April",
        "bath",
        "can't",
        "DNA",
        "I",
        "Polish",
        "polish",
        "well-being",
    ]
    # "Polish" is said differently from the Britfone word.
    assert asset["pronounced"] == {"bath", "polish"}


def test_candidates_follow_the_rules_in_a_stable_order(root):
    asset, out = built(root)
    # murder: blocked; vehicle: its example uses a blocked word; nitwit: offensive;
    # London: capitalised; zzz: no entry.
    # quietly and bright have no example of their own.
    assert asset["wordOfDay"] == ["abandon", "mouse", "lantern"]
    assert out.stats["listed"] == 10
    assert out.stats["candidates"] == 3


def test_candidate_filters():
    def entry(d="a thing", x="x"):
        return [{"p": "n", "d": d, "x": [x]}]

    entries = {
        "table": entry(),
        "unlisted": entry(),
        "silent": entry(),
        "kettle": [{"p": "n", "d": "a pot"}],
        "insult": entry("a derogatory name"),
        "murders": entry(),
        "mixed": entry("a thing") + [{"p": "n", "d": "(slur) a name"}],
        "worse": entry("(vulgar) a name") + [{"p": "n", "d": "a thing"}],
        "Table": entry(),
    }
    listed = set(entries) - {"unlisted"}
    got = b.wotd_candidates(entries, set(entries) - {"silent"}, listed, {"murder"})
    assert sorted(got) == ["mixed", "table"]


@pytest.mark.parametrize(
    ("path", "text"),
    [
        (b.COMMON_WORDS, "lantern  # everyday\n"),
        (b.COMMON_WORDS, "lanterns\n"),
        (b.EASY_PASSAGES[0], "=== l1-001 | A\nTwo lanterns, please.\n"),
        (b.EASY_PASSAGES[1], "=== l2-001 | A\nThe lantern’s light.\n"),
    ],
)
def test_everyday_words_are_never_words_of_the_day(root, path, text):
    (root / path).write_text(text, encoding="utf-8")
    asset, _ = built(root)
    assert asset["wordOfDay"] == ["abandon", "mouse"]
    assert "lantern" in asset["entries"]


def test_the_guard_covers_inflected_forms():
    entry = [{"p": "v", "d": "a thing", "x": ["x"]}]
    entries = dict.fromkeys(
        "have had having code coded codes coding make made run ran mouse key find abate".split(),
        entry,
    )
    common = {"have", "code", "make", "run", "mice", "keys", "found"}
    got = b.wotd_candidates(entries, set(entries), set(entries), set(), common)
    assert got == ["abate"]


def test_the_committed_lists_keep_everyday_words_out():
    def load(path):
        return b.load_blocklist((b.ROOT / path).read_text(encoding="utf-8"))

    common = load(b.COMMON_WORDS)
    assert all(re.fullmatch(r"[a-z]+", w) for w in common)
    named = "have code run make get tough group award default extent exotic expedition"
    assert set(named.split()) <= common
    for path in b.EASY_PASSAGES:
        common |= b.passage_words((b.ROOT / path).read_text(encoding="utf-8"))
    listed = load(b.WOTD_WORDS)
    everyday = b.everyday_words(listed, common)
    assert {"having", "had", "codes", "coded", "coding", "made", "ran", "got"} <= everyday
    assert not listed & everyday
    lines = (b.ROOT / b.ASSET).read_text(encoding="utf-8").split("\n")
    name, shipped = lines[2].split("\t")
    assert name == "#wotd" and len(shipped.split()) > 365
    assert not set(shipped.split()) & everyday


def test_an_override_puts_its_sense_first_with_its_example(root):
    (root / b.OVERRIDES).write_text(
        "abandon | n | lack of | wild freedom\nmouse | drop | a reason\n", encoding="utf-8"
    )
    asset, out = built(root)
    senses = asset["entries"]["abandon"]
    assert senses[0] == {"p": "n", "d": "wild freedom", "x": ["she danced with abandon"]}
    assert [s["d"] for s in senses[1:]] == ["leave behind", "give up"]
    assert senses[1]["x"] == ["We abandoned the old car"]
    assert asset["wordOfDay"] == ["abandon", "lantern"]
    assert "mouse" in asset["entries"]
    report = out.files[root / b.REPORT]
    assert "1 words with a chosen first meaning (1 of them reworded), 1 dropped" in report


def test_a_chosen_sense_beyond_the_caps_is_shown_first():
    senses = [SenseRaw("v", f"verb {i}", (f"I lamp {i}",)) for i in range(5)]
    senses += [SenseRaw("n", f"noun {i}") for i in range(2)]
    got = b.build_entry("lamp", senses, set(), b.Override("v", "verb 4"))
    assert got[0] == {"p": "v", "d": "verb 4", "x": ["I lamp 4"]}
    assert [s["d"] for s in got] == ["verb 4", "verb 0", "noun 0", "noun 1"]


@pytest.mark.parametrize(
    ("line", "message"),
    [
        ("gone | n | a thing", "stale override: no headword"),
        ("gone | drop | reason", "stale override: no headword"),
        ("abandon | n | no such sense", "stale override: 0 senses"),
        ("abandon | a | leave behind", "stale override: 0 senses"),
        ("abandon | v | ", "bad line"),
        ("abandon | v", "bad line"),
        ("abandon | x | leave", "bad part of speech"),
        ("abandon | drop | a\nabandon | v | leave", "listed twice"),
        ("abandon | v | leave | " + "long " * 50, "too long"),
    ],
)
def test_a_stale_or_bad_override_fails_the_build(root, line, message):
    (root / b.OVERRIDES).write_text(line + "\n", encoding="utf-8")
    with pytest.raises(b.BuildError, match=message):
        b.build(root, WORDNET)


def test_an_override_matching_two_senses_is_stale():
    senses = [SenseRaw("n", "a lamp"), SenseRaw("n", "a lantern")]
    with pytest.raises(b.BuildError, match="2 senses"):
        b.first_sense("lamp", senses, b.Override("n", "a la"))


def test_the_committed_overrides_agree_with_the_committed_asset():
    firsts, drops = b.load_overrides((b.ROOT / b.OVERRIDES).read_text(encoding="utf-8"))
    lines = (b.ROOT / b.ASSET).read_text(encoding="utf-8").split("\n")
    candidates = set(lines[2].split("\t")[1].split())
    rows = {line.split("\t", 1)[0]: line.split("\t") for line in lines[4:] if line}
    assert not drops & candidates
    assert set(firsts) <= candidates
    for word, override in firsts.items():
        first = rows[word][2].split(b.EXAMPLE_MARK)[0]
        assert first[0] == override.pos, word
        assert first[1:].startswith(override.definition or override.start), word


def test_the_committed_word_list_is_british_and_lower_case():
    words = b.load_blocklist((b.ROOT / b.WOTD_WORDS).read_text(encoding="utf-8"))
    assert len(words) > 2000
    assert all(re.fullmatch(r"[a-z]+", w) for w in words)
    assert not words & {"tough", "group", "award", "rumor", "characterize", "color", "honor"}
    assert "demeanour" in words  # British; "rumour" is now an everyday word


def test_inflections_and_mentions():
    assert {"hops", "hopped", "hopping"} <= b.inflections("hop")
    assert "hoping" not in b.inflections("hop")
    assert {"tries", "tried", "trying"} <= b.inflections("try")
    assert {"makes", "made", "making"} - b.inflections("make") == {"made"}
    assert {"lies", "lied", "lying"} <= b.inflections("lie")
    assert {"goes", "boxes"} <= b.inflections("go") | b.inflections("box")
    assert "cares" not in b.inflections("car")
    assert {"visited", "visiting"} <= b.inflections("visit")
    assert b.inflections("a") == {"a"}
    assert b.example_mentions("The dog’s bone", "dog")
    assert b.example_mentions("Don’t go", "don't")
    assert not b.example_mentions("a doghouse", "dog")
    assert not b.example_mentions("he can't", "can")
    assert b.example_mentions("they ran home", "run", {"ran"})


def test_caps_on_senses_and_text():
    senses = [SenseRaw("n", f"noun {i}") for i in range(3)]
    senses += [SenseRaw("v", f"verb {i}") for i in range(5)]
    senses += [SenseRaw("a", "adj"), SenseRaw("r", "adv"), SenseRaw("r", "adv")]
    got = [s.definition for s in b.pick_senses(senses)]
    assert got == ["verb 0", "noun 0", "adj", "adv"]
    assert [s.definition for s in b.pick_senses(senses[:8])] == [
        "verb 0",
        "verb 1",
        "noun 0",
        "noun 1",
    ]
    assert b.truncate("short", 200) == "short"
    cut = b.truncate("word, " * 60, 20)
    assert cut.endswith("…") and len(cut) <= 20 and not cut.endswith(",…")
    assert len(b.truncate("x" * 300, 200)) == 200
    long_example = SenseRaw("n", "d", ("lamp " * 60,))
    assert b.build_entry("lamp", [long_example], set()) == [{"p": "n", "d": "d"}]


def lemmas_of(spec, pronounced, wordnet_forms=None):
    """spec: "word:nnv ..." -> form_map over words with those senses."""
    senses = {}
    for item in spec.split():
        word, parts = item.split(":")
        senses[word] = [SenseRaw(p, f"{word} {i}") for i, p in enumerate(parts)]
    return b.form_map(senses, set(senses), set(pronounced.split()), wordnet_forms or {})


def test_forms_go_to_the_right_headword():
    got = lemmas_of(
        "do:vvv doe:n die:vvnn Dy:n hop:vv hope:vn car:n care:vn star:nv stare:v rat:nv"
        " rate:vn not:r note:vn cod:nv code:vn pass:vvvn passe:a lens:n lense:n install:v"
        " instal:v cookie:n cooky:n",
        "do doe die hop hope car care star stare rat rate not note cod code pass lens"
        " install cookie",
    )
    expected = {
        "does": ["do", "doe"],
        "died": ["die"],
        "hoped": ["hope"],
        "cared": ["care"],
        "stared": ["stare"],
        "rated": ["rate"],
        "noting": ["note"],
        "coded": ["code"],
        "passes": ["pass"],
        "lenses": ["lens"],
        "installed": ["install"],
    }
    assert {form: got[form] for form in expected} == expected
    # "dies" -> "die" and "cookies" -> "cookie" are the app's own rule, so not listed.
    assert "cookies" not in got and "dies" not in got
    assert got["hopped"] == ["hop"]


def test_forms_that_are_headwords_keep_only_irregular_bases():
    got = lemmas_of(
        "are:n be:vv ar:n saw:nv see:vv found:v find:v fee:v feed:v even:v evening:n"
        " April:n IT:n it:n AIDS:n aid:n",
        "are be saw see found find",
    )
    assert got["are"] == ["be"]
    assert got["saw"] == ["see"]
    assert got["found"] == ["find"]
    assert got["is"] == ["be"]
    assert "evening" not in got and "feed" not in got
    # Only capitalised headwords are spelt "aids": the plural of "aid" is the app's rule.
    assert "aids" not in got and "aprils" in got


def test_the_app_rule_is_overridden_when_it_would_be_wrong():
    senses = {"passe": [SenseRaw("a", "x")], "pass": [SenseRaw("v", "y")]}
    assert b.default_lemmas("passes", senses, set(senses)) == []
    assert b.default_lemmas("passs", senses, set(senses)) == ["pass"]
    assert b.default_lemmas("as", {"a": [SenseRaw("n", "z")]}, {"a"}) == []


def test_spelling_of_regular_forms():
    assert "dyeing" in b.tense_forms("dye") and "dying" not in b.tense_forms("dye")
    assert "singeing" in b.tense_forms("singe") and "singing" not in b.tense_forms("singe")
    assert {"ageing", "aging"} <= b.tense_forms("age")
    assert "seeing" in b.tense_forms("see")
    assert "stomachs" in b.plural_forms("stomach")
    assert "quizzes" in b.plural_forms("quiz")
    assert (
        b.form_map({"singe": [SenseRaw("v", "x")]}, {"singe"}, set(), {"singe": {"singing"}}).get(
            "singing"
        )
        is None
    )


def test_size_guard(root):
    with pytest.raises(b.BuildError, match="byte limit"):
        b.build(root, WORDNET, max_bytes=100)


def test_no_headwords_is_an_error(root):
    (root / b.BRITFONE).write_text("zzz\tx\n", encoding="utf-8")
    with pytest.raises(b.BuildError, match="no headword"):
        b.build(root, WORDNET)


def test_main_writes_checks_and_reports_stale_outputs(root, capsys):
    args = ["--source", str(WORDNET), "--root", str(root)]
    assert b.main([*args, "--check"]) == 1
    assert b.main(args) == 0
    assert b.main([*args, "--check"]) == 0
    assert b"\r" not in (root / b.ASSET).read_bytes()
    assert "Words of the day: 3 of 10" in (root / b.REPORT).read_text(encoding="utf-8")
    (root / b.ASSET).write_text("{}", encoding="utf-8")
    assert b.main([*args, "--check"]) == 1
    assert "dictionary.v2.txt" in capsys.readouterr().out


def test_main_reports_failures(root, monkeypatch, capsys):
    def boom():
        raise fetch.FetchError("bad hash")

    monkeypatch.setattr(b.fetch, "fetch", boom)
    assert b.main(["--root", str(root)]) == 1
    assert "bad hash" in capsys.readouterr().err
