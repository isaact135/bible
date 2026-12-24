import Foundation

/// A chapter, named by a fixed book code such as `PSA` so it means the same in every translation.
public struct ChapterReference: Hashable, Codable, Sendable {
    public var book: String
    public var chapter: Int

    public init(book: String, chapter: Int) {
        self.book = book
        self.chapter = chapter
    }

    public func verse(_ number: Int) -> VerseReference {
        VerseReference(book: book, chapter: chapter, verse: number)
    }
}

/// A verse, stored and exchanged as text such as `PSA 46:10`.
public struct VerseReference: Hashable, Sendable, LosslessStringConvertible {
    public var book: String
    public var chapter: Int
    public var verse: Int

    public init(book: String, chapter: Int, verse: Int) {
        self.book = book
        self.chapter = chapter
        self.verse = verse
    }

    public init?(_ description: String) {
        let parts = description.split(separator: " ")
        guard parts.count == 2 else { return nil }
        let numbers = parts[1].split(separator: ":").compactMap { Int($0) }
        guard numbers.count == 2 else { return nil }
        self.init(book: String(parts[0]), chapter: numbers[0], verse: numbers[1])
    }

    public var description: String { "\(book) \(chapter):\(verse)" }

    public var chapterReference: ChapterReference {
        ChapterReference(book: book, chapter: chapter)
    }
}

extension VerseReference: Codable {
    public init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        let text = try container.decode(String.self)
        guard let reference = VerseReference(text) else {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Not a verse reference: \(text)")
        }
        self = reference
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(description)
    }
}
