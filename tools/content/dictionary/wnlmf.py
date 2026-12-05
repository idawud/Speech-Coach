"""Streaming reader for a gzipped WN-LMF XML wordnet (Open English WordNet).

Layout used (checked against english-wordnet-2025.xml.gz)::

    <Lexicon>
      <LexicalEntry id=".."><Lemma writtenForm="child" partOfSpeech="n"/>
        <Form writtenForm="children"/> <Sense synset="oewn-..-n"/> ...
      <Synset id="oewn-..-n" partOfSpeech="n">
        <Definition>..</Definition> <Example>..</Example>

Entries come first and synsets after them, so senses are resolved at the end.
"""

from __future__ import annotations

import gzip
import xml.etree.ElementTree as ET
from dataclasses import dataclass
from pathlib import Path

#: WN-LMF part of speech -> bundle part of speech (satellite adjectives are adjectives).
POS = {"n": "n", "v": "v", "a": "a", "s": "a", "r": "r"}


@dataclass(frozen=True)
class SenseRaw:
    pos: str
    definition: str
    examples: tuple[str, ...] = ()


def clean(text: str | None) -> str:
    """Collapses white space."""
    return " ".join((text or "").split())


def parse(path: Path) -> tuple[dict[str, list[SenseRaw]], dict[str, set[str]]]:
    """Returns (lemma -> senses in WordNet order, lemma -> other written forms).

    Lemmas keep their capitals ("May" and "may" are different words).
    """
    synsets: dict[str, tuple[str, tuple[str, ...]]] = {}
    entries: list[tuple[str, str, list[str]]] = []
    forms: dict[str, set[str]] = {}
    with gzip.open(path, "rb") as f:
        for _, el in ET.iterparse(f, events=("end",)):
            if el.tag == "LexicalEntry":
                lemma = el.find("Lemma")
                if lemma is not None:
                    word = lemma.get("writtenForm", "")
                    pos = POS.get(lemma.get("partOfSpeech", ""))
                    if pos:
                        ids = [s.get("synset", "") for s in el.findall("Sense")]
                        entries.append((word, pos, ids))
                        for form in el.findall("Form"):
                            forms.setdefault(word, set()).add(form.get("writtenForm", ""))
                el.clear()
            elif el.tag == "Synset":
                definition = clean(el.findtext("Definition"))
                examples = tuple(
                    e for e in (clean("".join(x.itertext())) for x in el.findall("Example")) if e
                )
                synsets[el.get("id", "")] = (definition, examples)
                el.clear()

    senses: dict[str, list[SenseRaw]] = {}
    for word, pos, ids in entries:
        for synset in ids:
            definition, examples = synsets.get(synset, ("", ()))
            if definition:
                senses.setdefault(word, []).append(SenseRaw(pos, definition, examples))
    return senses, forms
