#!/usr/bin/env python3
"""Build App/Resources/KJV.sqlite from the public-domain KJV text in the npm package `kjv`.

    npm pack kjv@1.0.0 && tar xzf kjv-1.0.0.tgz
    python3 Tools/import_kjv.py package App/Resources/KJV.sqlite

To add another translation, write the same tables from its source text; the
schema is SCHEMA below and is described in docs/translations.md.
"""
import json
import re
import sqlite3
import sys
from pathlib import Path

SCHEMA = """
CREATE TABLE translation(
    id TEXT PRIMARY KEY, name TEXT NOT NULL, language TEXT NOT NULL,
    copyright TEXT NOT NULL, version TEXT NOT NULL);
CREATE TABLE books(
    code TEXT PRIMARY KEY, position INTEGER NOT NULL UNIQUE,
    name TEXT NOT NULL, chapter_name TEXT NOT NULL, testament TEXT NOT NULL);
CREATE TABLE verses(
    id INTEGER PRIMARY KEY, book TEXT NOT NULL REFERENCES books(code),
    chapter INTEGER NOT NULL, verse INTEGER NOT NULL, text TEXT NOT NULL,
    UNIQUE(book, chapter, verse));
CREATE TABLE headings(
    book TEXT NOT NULL REFERENCES books(code), chapter INTEGER NOT NULL,
    before_verse INTEGER NOT NULL, kind TEXT NOT NULL, text TEXT NOT NULL);
CREATE INDEX headings_by_chapter ON headings(book, chapter);
CREATE VIRTUAL TABLE search USING fts5(text, content='', tokenize='unicode61 remove_diacritics 2');
"""

CODES = """GEN EXO LEV NUM DEU JOS JDG RUT 1SA 2SA 1KI 2KI 1CH 2CH EZR NEH EST JOB PSA PRO ECC SNG
ISA JER LAM EZK DAN HOS JOL AMO OBA JON MIC NAM HAB ZEP HAG ZEC MAL MAT MRK LUK JHN ACT ROM 1CO
2CO GAL EPH PHP COL 1TH 2TH 1TI 2TI TIT PHM HEB JAS 1PE 2PE 1JN 2JN 3JN JUD REV""".split()

EXPECTED = {"books": 66, "chapters": 1189, "verses": 31102}

# Inscriptions printed entirely in capitals; LORD inside these is not the divine name in small caps.
ALL_CAPS = re.compile(r"\b[A-Z]{2,}\b(?:[ ,]+(?:[A-Z]{2,}|A|I)\b)+")


def styled(raw: str) -> str:
    """Source markup to ours: <i> for words the translators added, <sc> for the divine name."""
    text = raw.lstrip("# ").replace("'", "’").replace("--", "—").strip()
    if re.search(r"[<>&]", text):
        raise ValueError(f"unexpected markup in {raw!r}")
    inscriptions = [
        m.span() for m in ALL_CAPS.finditer(text)
        if not set(re.findall(r"[A-Z]+", m.group())) <= {"LORD", "GOD", "I"}
    ]

    def small_caps(match: re.Match) -> str:
        if any(a <= match.start() < b for a, b in inscriptions):
            return match.group()
        return f"<sc>{match.group().capitalize()}</sc>"

    text = re.sub(r"\b(?:LORD|GOD)\b(?:’S\b)?", small_caps, text)
    return text.replace("[", "<i>").replace("]", "</i>")


def plain(text: str) -> str:
    return re.sub(r"</?(?:i|sc)>", "", text)


def main(source: Path, target: Path) -> None:
    verses = json.loads((source / "json/verses-1769.json").read_text())
    layout = json.loads((source / "json/layout-1769.json").read_text())

    target.parent.mkdir(parents=True, exist_ok=True)
    target.unlink(missing_ok=True)
    db = sqlite3.connect(target)
    db.executescript(SCHEMA)
    db.execute(
        "INSERT INTO translation VALUES (?,?,?,?,?)",
        ("KJV", "King James Version", "English",
         "King James Version, 1769 text. Public domain in most of the world. "
         "In the United Kingdom, rights are vested in the Crown.",
         "npm kjv 1.0.0"))

    book = None
    chapter = verse = position = rowid = chapters = 0
    pending = []
    for entry in layout:
        kind, value = entry[0], (entry[1] if len(entry) > 1 else None)
        if kind == "BOOK":
            position += 1
            pending = []
            book = CODES[position - 1]
            name = "Song of Solomon" if value == "Solomon's Song" else value
            db.execute("INSERT INTO books VALUES (?,?,?,?,?)",
                       (book, position, name, "Psalm" if book == "PSA" else name,
                        "old" if position <= 39 else "new"))
        elif kind == "CHAPTER":
            chapter, verse = value, 0
            chapters += 1
            pending = []
        elif kind == "TXT" and book:
            if value.startswith("#"):  # an epistle's subscription, printed after its last verse
                db.execute("INSERT INTO headings VALUES (?,?,?,?,?)",
                           (book, chapter, verse + 1, "subscription", styled(value)))
            else:
                pending.append(value)
        elif kind == "VERSE":
            reference_chapter, verse = map(int, value.rsplit(" ", 1)[1].split(":"))
            if reference_chapter != chapter:
                raise ValueError(f"{value} is listed under chapter {chapter}")
            for heading in pending:
                db.execute("INSERT INTO headings VALUES (?,?,?,?,?)",
                           (book, chapter, verse, "acrostic" if book == "PSA" and chapter == 119 else "title",
                            styled(heading)))
            pending = []
            rowid += 1
            text = styled(verses[value])
            db.execute("INSERT INTO verses VALUES (?,?,?,?,?)", (rowid, book, chapter, verse, text))
            db.execute("INSERT INTO search(rowid, text) VALUES (?,?)", (rowid, plain(text)))

    found = {"books": position, "chapters": chapters, "verses": rowid}
    if found != EXPECTED:
        raise SystemExit(f"expected {EXPECTED}, found {found}")
    db.execute("INSERT INTO search(search) VALUES ('optimize')")
    db.commit()
    db.execute("VACUUM")
    db.close()
    print(f"wrote {target}: {found}")


if __name__ == "__main__":
    if len(sys.argv) != 3:
        raise SystemExit(__doc__)
    main(Path(sys.argv[1]), Path(sys.argv[2]))
