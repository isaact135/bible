# Translations

Each translation is one SQLite file in `App/Resources`. The app lists every `.sqlite` file it finds there, so adding a
translation needs no code changes. Saved verses, plans and the verse of the day store references such as `PSA 46:10`,
never words, so they work in any translation.

| Table | Holds |
|---|---|
| `translation` | One row: short name (`KJV`), full name, language, copyright line, source version |
| `books` | Fixed three-letter code, order, title ("Psalms"), name used with a chapter ("Psalm"), `old` or `new` |
| `verses` | Book code, chapter, verse, text |
| `headings` | Text outside the verses: `title` (Psalm headings), `acrostic` (Psalm 119), `subscription` (after some epistles) |
| `search` | A full-text index of the plain text; its row ids match `verses.id` |

Verse text uses two tags: `<i>` for words the translators added and `<sc>` for the divine name ("Lord" in small capitals).

## Adding one

1. Get permission or a license. Most modern translations are under copyright.
2. Write an import script like `Tools/import_kjv.py`, using the same book codes and `SCHEMA`.
3. Check the book, chapter and verse counts against the source.
4. Put the file in `App/Resources`.

Verse numbers are taken to match the KJV's. A translation that numbers verses differently needs a mapping, which isn't
built yet; the app says when a verse is missing.

## The KJV text

The words, italics, Psalm headings and epistle notes come from the public-domain npm package
[`kjv` 1.0.0](https://www.npmjs.com/package/kjv). All 31,102 verses were compared with CrossWire's KJV: they differ only
in spelling (such as "Judaea" and "Judea") and one word in Joshua 19:2 ("or Sheba").

In the United Kingdom the KJV is under Crown rights administered by Cambridge University Press. Ask them before
releasing the app there.
