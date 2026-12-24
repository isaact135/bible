/// A list of days, each with chapters to read.
public struct ReadingPlan: Identifiable, Hashable, Sendable {
    public let id: String
    public let name: String
    public let days: [[ChapterReference]]

    /// "5 chapters a day" or "3 or 4 chapters a day"
    public var pace: String {
        let counts = days.map(\.count)
        let low = counts.min() ?? 0, high = counts.max() ?? 0
        if low == high { return low == 1 ? "1 chapter a day" : "\(low) chapters a day" }
        return "\(low) or \(high) chapters a day"
    }

    /// Spreads the chapters as evenly as whole chapters allow.
    init(id: String, name: String, chapters: [ChapterReference], dayCount: Int) {
        self.id = id
        self.name = name
        let perDay = Double(chapters.count) / Double(dayCount)
        days = (0..<dayCount).map { day in
            Array(chapters[Int((Double(day) * perDay).rounded())..<Int((Double(day + 1) * perDay).rounded())])
        }
    }

    public static func all(for translation: Translation) -> [ReadingPlan] {
        func chapters(_ codes: Set<String>? = nil) -> [ChapterReference] {
            translation.books
                .filter { codes?.contains($0.code) ?? true }
                .flatMap { book in (1...book.chapterCount).map { ChapterReference(book: book.code, chapter: $0) } }
        }
        return [
            ReadingPlan(id: "psalms", name: "Psalms in 30 days", chapters: chapters(["PSA"]), dayCount: 30),
            ReadingPlan(id: "gospels", name: "The four Gospels in 30 days",
                        chapters: chapters(["MAT", "MRK", "LUK", "JHN"]), dayCount: 30),
            ReadingPlan(id: "proverbs", name: "Proverbs in 31 days", chapters: chapters(["PRO"]), dayCount: 31),
            ReadingPlan(id: "john", name: "The Gospel of John in 21 days", chapters: chapters(["JHN"]), dayCount: 21),
            ReadingPlan(id: "bible", name: "The whole Bible in a year", chapters: chapters(), dayCount: 365),
        ]
    }
}
