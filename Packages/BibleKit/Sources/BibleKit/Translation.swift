import Foundation

public struct Book: Identifiable, Hashable, Sendable {
    public enum Testament: String, Sendable { case old, new }

    public let code: String
    /// The book's title, such as "Psalms".
    public let name: String
    /// The name used with a chapter number, such as "Psalm" in "Psalm 46".
    public let chapterName: String
    public let testament: Testament
    public let chapterCount: Int

    public var id: String { code }
}

public struct Verse: Identifiable, Hashable, Sendable {
    public let reference: VerseReference
    public let text: StyledText

    public var id: VerseReference { reference }
}

/// Text printed outside the numbered verses.
public struct Heading: Hashable, Sendable {
    public enum Kind: String, Sendable {
        /// The line above a Psalm.
        case title
        /// The Hebrew letters that divide Psalm 119.
        case acrostic
        /// The note after the last verse of some epistles.
        case subscription
    }

    public let kind: Kind
    public let beforeVerse: Int
    public let text: StyledText
}

public struct Chapter: Sendable {
    public let reference: ChapterReference
    public let verses: [Verse]
    public let headings: [Heading]
}

public struct SearchResults: Sendable {
    /// Every match, including those past the limit.
    public let total: Int
    public let verses: [Verse]
}

/// One translation, read from its own database file. The layout is described in docs/translations.md.
public final class Translation: Identifiable, Sendable {
    public let id: String
    public let name: String
    public let language: String
    public let copyright: String
    public let books: [Book]

    private let database: Database
    private let booksByCode: [String: Book]

    public init(url: URL) throws {
        database = try Database(url: url)
        let details = try database.query("SELECT id, name, language, copyright FROM translation") {
            [$0.text(0), $0.text(1), $0.text(2), $0.text(3)]
        }
        guard let details = details.first else {
            throw DatabaseError(description: "\(url.lastPathComponent) doesn't name its translation")
        }
        id = details[0]
        name = details[1]
        language = details[2]
        copyright = details[3]
        books = try database.query("""
            SELECT code, name, chapter_name, testament,
                   (SELECT max(chapter) FROM verses WHERE book = code)
            FROM books ORDER BY position
            """) { row in
            guard let testament = Book.Testament(rawValue: row.text(3)) else {
                throw DatabaseError(description: "Unknown testament for \(row.text(0))")
            }
            return Book(
                code: row.text(0), name: row.text(1), chapterName: row.text(2),
                testament: testament, chapterCount: row.int(4)
            )
        }
        booksByCode = Dictionary(uniqueKeysWithValues: books.map { ($0.code, $0) })
    }

    // MARK: Text

    public func chapter(_ reference: ChapterReference) throws -> Chapter {
        let key: [Database.Value] = [.text(reference.book), .int(reference.chapter)]
        let verses = try database.query(
            "SELECT verse, text FROM verses WHERE book = ? AND chapter = ? ORDER BY verse", key
        ) {
            Verse(reference: reference.verse($0.int(0)), text: StyledText(markup: $0.text(1)))
        }
        let headings = try database.query(
            "SELECT kind, before_verse, text FROM headings WHERE book = ? AND chapter = ? ORDER BY before_verse, rowid", key
        ) { row in
            guard let kind = Heading.Kind(rawValue: row.text(0)) else {
                throw DatabaseError(description: "Unknown heading kind \(row.text(0))")
            }
            return Heading(kind: kind, beforeVerse: row.int(1), text: StyledText(markup: row.text(2)))
        }
        return Chapter(reference: reference, verses: verses, headings: headings)
    }

    /// Nil when this translation has no such verse.
    public func verse(_ reference: VerseReference) throws -> Verse? {
        try database.query(
            "SELECT text FROM verses WHERE book = ? AND chapter = ? AND verse = ?",
            [.text(reference.book), .int(reference.chapter), .int(reference.verse)]
        ) {
            Verse(reference: reference, text: StyledText(markup: $0.text(0)))
        }.first
    }

    public func search(_ query: SearchQuery, limit: Int = 200) throws -> SearchResults {
        guard !query.isEmpty else { return SearchResults(total: 0, verses: []) }
        let expression = Database.Value.text(query.matchExpression)
        let total = try database.query("SELECT count(*) FROM search WHERE search MATCH ?", [expression]) { $0.int(0) }
        let verses = try database.query("""
            SELECT book, chapter, verse, text FROM verses
            WHERE id IN (SELECT rowid FROM search WHERE search MATCH ? ORDER BY rowid LIMIT ?)
            ORDER BY id
            """, [expression, .int(limit)]) {
            Verse(
                reference: VerseReference(book: $0.text(0), chapter: $0.int(1), verse: $0.int(2)),
                text: StyledText(markup: $0.text(3))
            )
        }
        return SearchResults(total: total.first ?? 0, verses: verses)
    }

    // MARK: Names and order

    public func book(_ code: String) -> Book? { booksByCode[code] }

    /// "Psalm 46"
    public func title(of reference: ChapterReference) -> String {
        "\(book(reference.book)?.chapterName ?? reference.book) \(reference.chapter)"
    }

    /// "Psalm 46:10"
    public func title(of reference: VerseReference) -> String {
        "\(title(of: reference.chapterReference)):\(reference.verse)"
    }

    /// "Psalms 46–50, Proverbs 1"
    public func title(of chapters: [ChapterReference]) -> String {
        var spans: [(book: String, first: Int, last: Int)] = []
        for chapter in chapters {
            if let last = spans.last, last.book == chapter.book, last.last + 1 == chapter.chapter {
                spans[spans.count - 1].last = chapter.chapter
            } else {
                spans.append((chapter.book, chapter.chapter, chapter.chapter))
            }
        }
        return spans.map { span in
            span.first == span.last
                ? title(of: ChapterReference(book: span.book, chapter: span.first))
                : "\(book(span.book)?.name ?? span.book) \(span.first)–\(span.last)"
        }.joined(separator: ", ")
    }

    public func chapter(after reference: ChapterReference) -> ChapterReference? {
        guard let index = books.firstIndex(where: { $0.code == reference.book }) else { return nil }
        if reference.chapter < books[index].chapterCount {
            return ChapterReference(book: reference.book, chapter: reference.chapter + 1)
        }
        return index + 1 < books.count ? ChapterReference(book: books[index + 1].code, chapter: 1) : nil
    }

    public func chapter(before reference: ChapterReference) -> ChapterReference? {
        guard let index = books.firstIndex(where: { $0.code == reference.book }) else { return nil }
        if reference.chapter > 1 {
            return ChapterReference(book: reference.book, chapter: reference.chapter - 1)
        }
        return index > 0 ? ChapterReference(book: books[index - 1].code, chapter: books[index - 1].chapterCount) : nil
    }
}
