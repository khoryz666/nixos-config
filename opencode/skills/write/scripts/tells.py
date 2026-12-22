#!/usr/bin/env python3
"""Point at voice-rule breaks in prose, paragraph by paragraph.

Usage: tells.py DOC...   (DOC is .md, .txt or .odt)
Checks AI tells, banned connectives, semicolons, centre dots, em dashes, exclamation marks,
first person, contractions and "There is/are" openers, plus sentences over 35
words, in paragraphs of 20 or more words. Exits 1 on findings.
"""

from __future__ import annotations

import re
import sys
from pathlib import Path

from doctext import paragraphs
from style_profile import AI_TELLS, CONTRACTIONS, FIRST_PERSON, SENTENCE_SPLIT

BANNED = ["Moreover", "Thus", "Additionally", "In conclusion"]
CHECKS = [(f"AI tell “{t}”", re.compile(rf"\b{re.escape(t)}\b", re.I)) for t in AI_TELLS] + [
    (f"connective “{c}”", re.compile(rf"\b{c}\b")) for c in BANNED] + [
    ("em dash", re.compile("—")), ("exclamation", re.compile(r"!(?!\[)")),
    ("semicolon", re.compile(";")), ("centre dot", re.compile("[·•]")),
    ("first person", FIRST_PERSON), ("contraction", CONTRACTIONS),
    ("“There is/are” opener", re.compile(r"(?:^|(?<=[.!?]\s))There (?:is|are|was|were)\b"))]
LONG = 35
MIN_WORDS = 20


def tells(path: Path) -> list[str]:
    found = []
    for location, text in paragraphs(path):
        if len(text.split()) < MIN_WORDS:
            continue
        for name, rx in CHECKS:
            for m in rx.finditer(text):
                found.append(f"{location}: {name}: …{text[max(0, m.start() - 40):m.end() + 40]}…")
        for sentence in SENTENCE_SPLIT.split(text):
            if (n := len(sentence.split())) > LONG:
                found.append(f"{location}: {n}-word sentence: {sentence[:80]}…")
    return found


if __name__ == "__main__":
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    hits = [hit for doc in map(Path, sys.argv[1:]) for hit in tells(doc)]
    print("\n".join(hits) or "no tells")
    sys.exit(1 if hits else 0)
