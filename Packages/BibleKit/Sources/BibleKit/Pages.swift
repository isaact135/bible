/// Something printed on a page of a chapter.
public enum PageItem: Hashable, Sendable {
    case title(ChapterReference)
    case heading(Heading)
    /// A verse, or the part of it that fits: `part` counts characters of its text.
    case verse(Verse, part: Range<Int>)

    /// Whether this introduces the text below it, and so shouldn't be the last thing on a page.
    fileprivate var introduces: Bool {
        switch self {
        case .title: true
        case .heading(let heading): heading.kind != .subscription
        case .verse: false
        }
    }
}

/// Divides a chapter into pages, as a printed book does: each page is filled before the next begins,
/// and a verse that doesn't fit carries on over the page.
public enum Pages {
    /// - Parameters:
    ///   - height: The height of a page.
    ///   - spacing: The space between items.
    ///   - measure: The height of an item on the page with this index.
    public static func divide(
        _ chapter: Chapter, height: Double, spacing: Double, measure: (PageItem, Int) -> Double
    ) -> [[PageItem]] {
        var pages: [[PageItem]] = []
        var page: [PageItem] = []
        var filled = 0.0
        var waiting = items(of: chapter)[...]
        while let item = waiting.first {
            let gap = page.isEmpty ? 0 : spacing
            let room = height - filled - gap
            let needed = measure(item, pages.count)
            if needed <= room {
                page.append(item)
                filled += gap + needed
                waiting.removeFirst()
                continue
            }
            if let (first, rest) = split(item, room: room, mustSplit: page.isEmpty, measure: { measure($0, pages.count) }) {
                page.append(first)
                waiting[waiting.startIndex] = rest
            } else if page.isEmpty {
                page.append(item)
                waiting.removeFirst()
            } else if let last = page.lastIndex(where: { !$0.introduces }) {
                waiting = (page[(last + 1)...] + waiting)[...]
                page.removeSubrange((last + 1)...)
            }
            pages.append(page)
            page = []
            filled = 0
        }
        if !page.isEmpty { pages.append(page) }
        return pages
    }

    /// The index of the page where this character of a verse is printed.
    public static func index(ofVerse number: Int, character: Int = 0, in pages: [[PageItem]]) -> Int? {
        pages.firstIndex { page in
            page.contains { item in
                guard case .verse(let verse, let part) = item else { return false }
                return verse.reference.verse == number && part.contains(character)
            }
        }
    }

    private static func items(of chapter: Chapter) -> [PageItem] {
        func headings(before verse: Int) -> [PageItem] {
            chapter.headings.filter { $0.beforeVerse == verse }.map(PageItem.heading)
        }
        var items = [PageItem.title(chapter.reference)]
        for verse in chapter.verses {
            items += headings(before: verse.reference.verse)
            items.append(.verse(verse, part: 0..<verse.text.plain.count))
        }
        if let last = chapter.verses.last { items += headings(before: last.reference.verse + 1) }
        return items
    }

    /// Splits a verse between words so that its first part fills the room left on a page.
    private static func split(
        _ item: PageItem, room: Double, mustSplit: Bool, measure: (PageItem) -> Double
    ) -> (PageItem, PageItem)? {
        guard case .verse(let verse, let part) = item else { return nil }
        var breaks = verse.text.wordStarts.filter { $0 > part.lowerBound && $0 < part.upperBound }
        // Don't strand a word or two on either page.
        if !mustSplit { breaks = Array(breaks.dropFirst(3).dropLast(3)) }
        var fitting = 0, tooLong = breaks.count
        while fitting < tooLong {
            let middle = (fitting + tooLong) / 2
            if measure(.verse(verse, part: part.lowerBound..<breaks[middle])) <= room {
                fitting = middle + 1
            } else {
                tooLong = middle
            }
        }
        if fitting == 0, mustSplit, !breaks.isEmpty { fitting = 1 }
        guard fitting > 0 else { return nil }
        let end = breaks[fitting - 1]
        return (.verse(verse, part: part.lowerBound..<end), .verse(verse, part: end..<part.upperBound))
    }
}
