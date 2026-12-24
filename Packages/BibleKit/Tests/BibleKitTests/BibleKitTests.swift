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

@Suite struct SpreadsTests {
    @Test func shortChapterFillsOneSpread() {
        let spreads = Spreads.divide(lengths: [100, 100, 100, 100], pageCapacity: 600)
        #expect(spreads.count == 1)
        #expect(spreads[0] == (0..<2, 2..<4))
    }

    @Test func longChapterKeepsEveryVerseInOrder() {
        let lengths = (0..<176).map { 60 + ($0 * 37) % 200 }
        let spreads = Spreads.divide(lengths: lengths, pageCapacity: 700)
        #expect(spreads.count > 5)
        #expect(spreads.flatMap { Array($0.left) + Array($0.right) } == Array(0..<176))
    }

    @Test func verseLongerThanAPageStillFits() {
        let spreads = Spreads.divide(lengths: [900, 10], pageCapacity: 100)
        #expect(spreads.map(\.left) == [0..<1, 1..<2])
        #expect(Spreads.divide(lengths: [], pageCapacity: 100).isEmpty)
    }
}
