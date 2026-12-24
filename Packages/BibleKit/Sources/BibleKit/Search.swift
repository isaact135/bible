import Foundation

/// Words to look for. A verse matches when it has all of them; the last may be the start of a word,
/// so results follow along as someone types.
public struct SearchQuery: Hashable, Sendable {
    private let words: [String]

    public init(_ text: String) {
        words = Self.wordRanges(in: text).map { Self.fold(text[$0]) }
    }

    public var isEmpty: Bool { words.isEmpty }

    /// Words hold only letters and digits, so quoting them is enough to keep FTS5 syntax out.
    var matchExpression: String {
        words.map { "\"\($0)\"" }.joined(separator: " ") + "*"
    }

    /// The parts of `text` to highlight.
    public func ranges(in text: String) -> [Range<String.Index>] {
        guard let last = words.last else { return [] }
        return Self.wordRanges(in: text).filter { range in
            let word = Self.fold(text[range])
            return word.hasPrefix(last) || words.contains(word)
        }
    }

    private static func fold(_ word: Substring) -> String {
        word.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
    }

    private static func wordRanges(in text: String) -> [Range<String.Index>] {
        var ranges: [Range<String.Index>] = []
        var start: String.Index?
        for index in text.indices {
            if text[index].isLetter || text[index].isNumber {
                start = start ?? index
            } else if let wordStart = start {
                ranges.append(wordStart..<index)
                start = nil
            }
        }
        if let start { ranges.append(start..<text.endIndex) }
        return ranges
    }
}

/// Where a typed reference such as "John 3:16" or "1 cor 13" leads.
public struct TypedReference: Hashable, Sendable {
    public let chapter: ChapterReference
    public let verse: Int?
}

extension Translation {
    /// Nil unless `text` is a book name, or the start of one, followed by a chapter this translation has.
    public func reference(typed text: String) -> TypedReference? {
        guard let match = text.wholeMatch(of: /\s*([1-3]?\s*[\p{L} ]+?)\.?\s*(\d+)(?:\s*[:. ]\s*(\d+))?\s*/),
              let number = Int(match.2) else { return nil }

        let typed = Self.key(match.1)
        guard typed.count >= 2 else { return nil }
        let named = books.first { Self.key($0.name) == typed || Self.key($0.chapterName) == typed }
        guard let book = named ?? books.first(where: { Self.key($0.name).hasPrefix(typed) }),
              (1...book.chapterCount).contains(number) else { return nil }

        let chapter = ChapterReference(book: book.code, chapter: number)
        guard let typedVerse = match.3 else { return TypedReference(chapter: chapter, verse: nil) }
        guard let verse = Int(typedVerse), (try? self.verse(chapter.verse(verse))) != nil else { return nil }
        return TypedReference(chapter: chapter, verse: verse)
    }

    /// Books whose name contains `text`.
    public func books(matching text: String) -> [Book] {
        let typed = Self.key(text)
        return books.filter { Self.key($0.name).contains(typed) }
    }

    private static func key(_ name: some StringProtocol) -> String {
        name.lowercased().filter { !$0.isWhitespace }
    }
}
