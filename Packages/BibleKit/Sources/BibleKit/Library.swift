import Foundation

/// What a person has kept: saved verses and how far they are in each plan.
public struct Library: Codable, Equatable, Sendable {
    /// Newest first.
    public private(set) var savedVerses: [VerseReference] = []
    /// Days read in each started plan. A plan continues at the next unread day, however long ago the last one was.
    public private(set) var daysRead: [String: Int] = [:]

    public init() {}

    public func isSaved(_ verse: VerseReference) -> Bool { savedVerses.contains(verse) }

    public mutating func toggleSaved(_ verse: VerseReference) {
        toggleSaved([verse])
    }

    /// Saves whichever of these aren't saved yet, keeping them in the order given. When all are saved, removes them.
    public mutating func toggleSaved(_ verses: [VerseReference]) {
        let unsaved = verses.filter { !isSaved($0) }
        if unsaved.isEmpty {
            savedVerses.removeAll(where: verses.contains)
        } else {
            savedVerses.insert(contentsOf: unsaved, at: 0)
        }
    }

    public mutating func start(_ plan: ReadingPlan) {
        if daysRead[plan.id] == nil { daysRead[plan.id] = 0 }
    }

    public mutating func markNextDayRead(in plan: ReadingPlan) {
        guard let days = daysRead[plan.id], days < plan.days.count else { return }
        daysRead[plan.id] = days + 1
    }

    public mutating func markLastDayUnread(in plan: ReadingPlan) {
        guard let days = daysRead[plan.id], days > 0 else { return }
        daysRead[plan.id] = days - 1
    }

    public mutating func stop(_ plan: ReadingPlan) {
        daysRead[plan.id] = nil
    }
}

/// Keeps a `Library` in a JSON file.
public struct LibraryFile: Sendable {
    private let url: URL

    public init(url: URL) { self.url = url }

    /// An empty library when there is no file yet. A file that can't be read is set aside, not overwritten.
    public func load() -> Library {
        guard let data = try? Data(contentsOf: url) else { return Library() }
        if let library = try? JSONDecoder().decode(Library.self, from: data) { return library }
        let aside = url.appendingPathExtension("unreadable")
        try? FileManager.default.removeItem(at: aside)
        try? FileManager.default.moveItem(at: url, to: aside)
        return Library()
    }

    public func save(_ library: Library) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(library).write(to: url, options: .atomic)
    }
}
