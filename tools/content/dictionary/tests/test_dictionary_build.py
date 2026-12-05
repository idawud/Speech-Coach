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
LEVEL1 = "=== l1-001 | Basic\nThe cat sat on the mat.\n"
LEVEL3 = """=== l3-001 | Longer
We spoke quietly in the hall. The bright lamp quietly hummed beside the door! No.
"""


@pytest.fixture
def root(tmp_path):
    def write(path, text):
        f = tmp_path / path
        f.parent.mkdir(parents=True, exist_ok=True)
        f.write_text(text, encoding="utf-8")

    write(b.BRITFONE, TSV)
    write(b.PASSAGES / "level1.txt", LEVEL1)
    write(b.PASSAGES / "level3.txt", LEVEL3)
    write(b.BLOCKLIST, "# comment\nmurder  # inline comment\n")
    write(
        b.WOTD_WORDS,
        "# comment\nquietly abandon mouse bright lantern\nmurder nitwit vehicle London zzz\n",
    )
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
            marks = f"[{b.WORDNET_MARK}{b.PASSAGE_MARK}]"
            definition, *examples = re.split(marks, field[1:])
            sense = {"p": field[0], "d": definition}
            if examples:
                sense["x"] = examples
                sense["s"] = "p" if b.PASSAGE_MARK in field else "w"
            senses.append(sense)
        entries[word] = senses
        if flags == "b":
            pronounced.add(word)
    return {
        "source": head["#source"],
        "entries": entries,
        "pronounced": pronounced,
        "forms": dict(pair.split("=") for pair in head["#forms"].split()),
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
        "s": "w",
    }
    assert abandon[1]["x"] == ["abandon all hope"]
    # Two examples per word at most: the noun sense keeps none.
    assert abandon[2] == {"p": "n", "d": "lack of restraint"}
    assert len(abandon) == 3


def test_irregular_forms_count_and_are_mapped(root):
    asset, _ = built(root)
    assert asset["entries"]["mouse"][0]["x"] == ["the mice ate the cheese"]
    assert asset["forms"] == {"mice": "mouse"}


def test_passage_fallback_takes_the_shortest_sentence(root):
    asset, out = built(root)
    assert asset["entries"]["quietly"][0]["x"] == ["We spoke quietly in the hall."]
    assert asset["entries"]["quietly"][0]["s"] == "p"
    assert asset["entries"]["bright"][0]["s"] == "p"
    assert out.stats["passage_example"] == 2
    assert out.stats["wordnet_example"] == 6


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


def test_capitalised_words_do_not_borrow_passage_sentences():
    index = b.shortest_sentences([(1, "May I come in?"), (1, "We met in April.")])
    senses = [SenseRaw("n", "a month")]
    assert b.build_entry("April", senses, set(), index)[0]["x"] == ["We met in April."]
    assert "x" not in b.build_entry("May", senses, set(), index, has_twin=True)[0]
    assert b.build_entry("may", senses, set(), index)[0]["x"] == ["May I come in?"]
    index = b.shortest_sentences([(1, "She will march on.")])
    assert "x" not in b.build_entry("March", senses, set(), index)[0]


def test_candidates_follow_the_rules_in_a_stable_order(root):
    asset, out = built(root)
    # murder: blocked; vehicle: its example uses a blocked word; nitwit: offensive;
    # London: capitalised; zzz: no entry.
    assert asset["wordOfDay"] == ["quietly", "abandon", "mouse", "bright", "lantern"]
    assert out.stats["listed"] == 10
    assert out.stats["candidates"] == 5


def test_candidate_filters():
    def entry(d="a thing", x="x"):
        return [{"p": "n", "d": d, "x": [x], "s": "w"}]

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


def test_the_committed_word_list_is_british_and_lower_case():
    words = b.load_blocklist((b.ROOT / b.WOTD_WORDS).read_text(encoding="utf-8"))
    assert len(words) > 2000
    assert all(re.fullmatch(r"[a-z]+", w) for w in words)
    assert not words & {"tough", "group", "award", "rumor", "characterize", "color", "honor"}
    assert "rumour" in words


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
    assert b.build_entry("lamp", [long_example], set(), {}) == [{"p": "n", "d": "d"}]


def test_form_map_skips_headwords_whatever_their_case():
    entries = {"mouse": [], "Mice": [], "goose": []}
    assert b.form_map(entries, {"mouse": {"mice"}, "goose": {"Geese", "two geese"}}) == {
        "geese": "goose"
    }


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
    assert "Words of the day: 5 of 10" in (root / b.REPORT).read_text(encoding="utf-8")
    (root / b.ASSET).write_text("{}", encoding="utf-8")
    assert b.main([*args, "--check"]) == 1
    assert "dictionary.v2.txt" in capsys.readouterr().out


def test_main_reports_failures(root, monkeypatch, capsys):
    def boom():
        raise fetch.FetchError("bad hash")

    monkeypatch.setattr(b.fetch, "fetch", boom)
    assert b.main(["--root", str(root)]) == 1
    assert "bad hash" in capsys.readouterr().err
