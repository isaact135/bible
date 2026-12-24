import Foundation

/// One reference for each day of the year. It holds no words, so it works in every translation.
public struct DailyVerses: Sendable {
    private let references: [String: VerseReference]

    /// Reads a JSON object from `MM-DD` to a reference such as `PSA 46:10`. All 366 days must be there.
    public init(json: Data) throws {
        references = try JSONDecoder().decode([String: VerseReference].self, from: json)
        for month in 1...12 {
            for day in 1...Self.daysInMonth[month - 1] where references[Self.key(month, day)] == nil {
                throw DatabaseError(description: "No verse for \(Self.key(month, day))")
            }
        }
    }

    public func reference(for date: Date, timeZone: TimeZone = .current) -> VerseReference {
        // Always Gregorian: the list is keyed that way whatever calendar the person uses.
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let day = calendar.dateComponents([.month, .day], from: date)
        return references[Self.key(day.month!, day.day!)]!
    }

    var all: [String: VerseReference] { references }

    private static let daysInMonth = [31, 29, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]

    private static func key(_ month: Int, _ day: Int) -> String {
        (month < 10 ? "0" : "") + "\(month)-" + (day < 10 ? "0" : "") + "\(day)"
    }
}
