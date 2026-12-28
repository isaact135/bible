import Foundation
import Testing
@testable import BibleKit

private let resources = URL(filePath: #filePath)
    .deletingLastPathComponent().appending(path: "../../../../App/Resources").standardized
private let kjv = try! Translation(url: resources.appending(path: "KJV.sqlite"))

@Suite struct TranslationTests {
    @Test func hasTheWholeBible() throws {
        #expect(kjv.id == "KJV")
        #expect(kjv.books.count == 66)
        #expect(kjv.books.map(\.chapterCount).reduce(0, +) == 1189)
        let verses = try kjv.books.flatMap { book in
            try (1...book.chapterCount).flatMap { try kjv.chapter(ChapterReference(book: book.code, chapter: $0)).verses }
        }
        #expect(verses.count == 31102)
        #expect(verses.allSatisfy { !$0.text.plain.isEmpty && !$0.text.plain.contains(where: "<>[]#".contains) })
    }

    @Test func keepsHeadingsAndStyling() throws {
        let psalm = try kjv.chapter(ChapterReference(book: "PSA", chapter: 46))
        #expect(psalm.verses.count == 11)
        #expect(psalm.headings.map(\.text.plain) == ["To the chief Musician for the sons of Korah, A Song upon Alamoth."])
        #expect(psalm.verses[0].text.runs[1] == StyledText.Run(text: "is", style: .added))
        #expect(psalm.verses[6].text.runs[1] == StyledText.Run(text: "Lord", style: .divineName))
        #expect(try kjv.chapter(ChapterReference(book: "PSA", chapter: 119)).headings.count == 22)
        let galatians = try kjv.chapter(ChapterReference(book: "GAL", chapter: 6))
        #expect(galatians.headings.first?.beforeVerse == galatians.verses.count + 1)
    }

    @Test func missingVerseIsNil() throws {
        #expect(try kjv.verse(VerseReference(book: "PSA", chapter: 46, verse: 12)) == nil)
    }

    @Test func titles() {
        #expect(kjv.title(of: VerseReference(book: "PSA", chapter: 46, verse: 10)) == "Psalm 46:10")
        let chapters = [("MAT", 27), ("MAT", 28), ("MRK", 1)].map { ChapterReference(book: $0.0, chapter: $0.1) }
        #expect(kjv.title(of: chapters) == "Matthew 27–28, Mark 1")
    }

    @Test func titlesJoinNeighboringVerses() {
        let psalm = ChapterReference(book: "PSA", chapter: 46)
        #expect(kjv.title(of: [10].map(psalm.verse)) == "Psalm 46:10")
        #expect(kjv.title(of: [1, 2, 3, 10].map(psalm.verse)) == "Psalm 46:1–3, 10")
        #expect(kjv.title(of: [1, 3, 5, 6].map(psalm.verse)) == "Psalm 46:1, 3, 5–6")
        #expect(kjv.title(of: [VerseReference]()) == "")
    }

    @Test func quotationMarksVersesLeftOut() throws {
        let john = try kjv.chapter(ChapterReference(book: "JHN", chapter: 11)).verses
        #expect(kjv.quotation(of: [john[34]]) == "“Jesus wept.”\nJohn 11:35 (KJV)")
        #expect(kjv.quotation(of: [john[34], john[35]])
            == "“Jesus wept. Then said the Jews, Behold how he loved him!”\nJohn 11:35–36 (KJV)")
        #expect(kjv.quotation(of: [john[34], john[36]]).hasPrefix("“Jesus wept. … And some of them said,"))
    }

    @Test func chapterOrderCrossesBooks() {
        let malachi = ChapterReference(book: "MAL", chapter: 4), matthew = ChapterReference(book: "MAT", chapter: 1)
        #expect(kjv.chapter(after: malachi) == matthew)
        #expect(kjv.chapter(before: matthew) == malachi)
        #expect(kjv.chapter(before: ChapterReference(book: "GEN", chapter: 1)) == nil)
        #expect(kjv.chapter(after: ChapterReference(book: "REV", chapter: 22)) == nil)
    }
}

@Suite struct SearchTests {
    @Test func findsWordsInAnyOrder() throws {
        let results = try kjv.search(SearchQuery("exalted still"))
        #expect(results.verses.map(\.reference.description).contains("PSA 46:10"))
        #expect(try kjv.search(SearchQuery("refu")).total >= kjv.search(SearchQuery("refuge")).total)
    }

    @Test func countsPastTheLimit() throws {
        let results = try kjv.search(SearchQuery("the"), limit: 5)
        #expect(results.verses.count == 5)
        #expect(results.total > 20_000)
    }

    @Test(arguments: ["", "  ", "\"", "* OR", "NEAR(", "god's \" -x", "a:b", "’"])
    func acceptsAnyTyping(text: String) throws {
        _ = try kjv.search(SearchQuery(text))
    }

    @Test func highlightsMatches() {
        let text = "God is our refuge; a Refuge."
        #expect(SearchQuery("ref").ranges(in: text).map { String(text[$0]) } == ["refuge", "Refuge"])
        #expect(SearchQuery("god our").ranges(in: text).map { String(text[$0]) } == ["God", "our"])
    }

    @Test(arguments: [
        ("John 3:16", "JHN 3:16"), ("1 cor 13:4", "1CO 13:4"), ("psalm 46:10", "PSA 46:10"),
        ("ps 23 1", "PSA 23:1"), ("song of solomon 2:12", "SNG 2:12"),
    ])
    func readsTypedReferences(typed: String, expected: String) throws {
        let found = try #require(kjv.reference(typed: typed))
        #expect(try found.chapter.verse(#require(found.verse)).description == expected)
    }

    @Test(arguments: ["refuge", "john", "john 99", "john 3:99", "xyz 3", "40 days", "3"])
    func ignoresOtherText(typed: String) {
        #expect(kjv.reference(typed: typed) == nil)
    }
}

@Suite struct DailyVersesTests {
    private let verses = try! DailyVerses(json: Data(contentsOf: resources.appending(path: "DailyVerses.json")))

    @Test func everyDayHasAVerse() throws {
        #expect(verses.all.count == 366)
        for (day, reference) in verses.all {
            #expect(try kjv.verse(reference) != nil, "\(day) \(reference)")
        }
    }

    @Test func changesAtLocalMidnight() throws {
        let date = try Date("2026-12-25T04:30:00Z", strategy: .iso8601)
        #expect(verses.reference(for: date, timeZone: try #require(TimeZone(identifier: "America/New_York"))).description == "PSA 46:10")
        #expect(verses.reference(for: date, timeZone: .gmt).description == "LUK 2:11")
    }

    @Test func rejectsAMissingDay() {
        #expect(throws: DatabaseError.self) { try DailyVerses(json: Data(#"{"01-01": "PSA 1:1"}"#.utf8)) }
    }
}

@Suite struct PlanTests {
    @Test func plansCoverEveryChapterOnce() {
        let plans = ReadingPlan.all(for: kjv)
        #expect(plans.map(\.days.count) == [30, 30, 31, 21, 365])
        #expect(plans.map { $0.days.joined().count } == [150, 89, 31, 21, 1189])
        #expect(plans.allSatisfy { plan in plan.days.allSatisfy { !$0.isEmpty } })
        #expect(plans.map(\.pace) == [
            "5 chapters a day", "2 or 3 chapters a day", "1 chapter a day", "1 chapter a day", "3 or 4 chapters a day",
        ])
        #expect(kjv.title(of: plans[0].days[9]) == "Psalms 46–50")
    }

    @Test func progressStaysWithinThePlan() {
        let plan = ReadingPlan.all(for: kjv)[3]
        var library = Library()
        library.markNextDayRead(in: plan)
        #expect(library.daysRead[plan.id] == nil)
        library.start(plan)
        for _ in 0..<30 { library.markNextDayRead(in: plan) }
        #expect(library.daysRead[plan.id] == 21)
        library.markLastDayUnread(in: plan)
        #expect(library.daysRead[plan.id] == 20)
        library.start(plan)
        #expect(library.daysRead[plan.id] == 20)
        library.stop(plan)
        #expect(library.daysRead.isEmpty)
    }
}

@Suite struct LibraryFileTests {
    private let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)

    @Test func roundTrips() throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = LibraryFile(url: folder.appending(path: "library.json"))
        #expect(file.load() == Library())
        var library = Library()
        library.toggleSaved(VerseReference(book: "PSA", chapter: 23, verse: 1))
        library.toggleSaved(VerseReference(book: "PSA", chapter: 46, verse: 10))
        try file.save(library)
        #expect(file.load() == library)
        #expect(file.load().savedVerses.map(\.description) == ["PSA 46:10", "PSA 23:1"])
        library.toggleSaved(VerseReference(book: "PSA", chapter: 46, verse: 10))
        #expect(library.savedVerses.count == 1)
    }

    @Test func savesSeveralVersesTogether() {
        let verses = (1...3).map(ChapterReference(book: "PSA", chapter: 23).verse)
        var library = Library()
        library.toggleSaved(verses[1])
        library.toggleSaved(verses)
        #expect(library.savedVerses == [verses[0], verses[2], verses[1]])
        library.toggleSaved(verses)
        #expect(library.savedVerses.isEmpty)
    }

    @Test func setsAsideAnUnreadableFile() throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appending(path: "library.json")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data("not json".utf8).write(to: url)
        #expect(LibraryFile(url: url).load() == Library())
        #expect(try String(contentsOf: url.appendingPathExtension("unreadable"), encoding: .utf8) == "not json")
    }
}

@Suite struct PagesTests {
    /// Ten characters to a line, each line one unit high.
    private func lines(_ item: PageItem, page: Int) -> Double {
        guard case .verse(_, let part) = item else { return 1 }
        return (Double(part.count) / 10).rounded(.up)
    }

    private func chapter(_ verses: [String], headings: [Heading] = []) -> Chapter {
        let reference = ChapterReference(book: "PSA", chapter: 1)
        return Chapter(
            reference: reference,
            verses: verses.enumerated().map { Verse(reference: reference.verse($0 + 1), text: StyledText(markup: $1)) },
            headings: headings
        )
    }

    /// The text of each verse, joined from its parts.
    private func text(of pages: [[PageItem]]) -> [Int: String] {
        var text: [Int: String] = [:]
        for case .verse(let verse, let part) in pages.joined() {
            text[verse.reference.verse, default: ""] += verse.text.part(part).plain
        }
        return text
    }

    @Test func shortChapterFillsOnePage() {
        let pages = Pages.divide(chapter(["In the", "beginning"]), height: 10, spacing: 0, measure: lines)
        #expect(pages.count == 1)
        #expect(pages[0].count == 3)
        #expect(pages[0].first == .title(ChapterReference(book: "PSA", chapter: 1)))
    }

    @Test func longChapterKeepsEveryWordAndFillsNoPageTooFar() {
        let verses = (0..<176).map { verse in (0...(verse * 7) % 40).map { "word\($0)" }.joined(separator: " ") }
        let pages = Pages.divide(chapter(verses), height: 12, spacing: 0.5, measure: lines)
        #expect(pages.count > 20)
        for page in pages {
            let height = page.map { lines($0, page: 0) }.reduce(0, +) + Double(page.count - 1) * 0.5
            #expect(height <= 12)
        }
        let text = text(of: pages)
        for (index, verse) in verses.enumerated() { #expect(text[index + 1] == verse) }
    }

    @Test func verseCarriesOnOverThePage() throws {
        let verse = "one two three <i>four five six</i> seven eight nine ten"
        let pages = Pages.divide(chapter([verse]), height: 4, spacing: 0, measure: lines)
        #expect(pages.count == 2)
        #expect(text(of: pages)[1] == StyledText(markup: verse).plain)
        #expect(Pages.index(ofVerse: 1, in: pages) == 0)
        #expect(Pages.index(ofVerse: 1, character: 40, in: pages) == 1)
        #expect(Pages.index(ofVerse: 2, in: pages) == nil)
    }

    @Test func headingMovesWithItsVerse() {
        let heading = Heading(kind: .acrostic, beforeVerse: 2, text: StyledText(markup: "BETH"))
        let pages = Pages.divide(chapter(["Blessed", "Wherewithal"], headings: [heading]), height: 3, spacing: 0, measure: lines)
        #expect(pages.count == 2)
        #expect(pages[1].first == .heading(heading))
    }

    @Test func textTooLargeForThePageStillMovesOn() {
        let pages = Pages.divide(chapter(["one two three"]), height: 0.5, spacing: 0, measure: lines)
        #expect(pages.count == 4)
        #expect(text(of: pages)[1] == "one two three")
    }

    @Test func partsKeepTheirStyles() {
        let text = StyledText(markup: "the <sc>Lord</sc> <i>is</i> good")
        #expect(text.wordStarts == [4, 9, 12])
        #expect(text.part(4..<11).runs.map(\.style) == [.divineName, .plain, .added])
        #expect(text.part(4..<11).plain == "Lord is")
    }
}
