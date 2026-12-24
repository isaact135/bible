import BibleKit
import Foundation
import Observation

@Observable
final class AppModel {
    /// Every translation in the app. Adding a `.sqlite` file to App/Resources adds it here.
    let translations: [Translation]
    var translation: Translation {
        didSet { UserDefaults.standard.set(translation.id, forKey: Self.translationKey) }
    }

    private(set) var date: Date
    private(set) var library: Library
    var showsSaveError = false

    @ObservationIgnored private let dailyVerses: DailyVerses
    @ObservationIgnored private let file: LibraryFile

    private static let translationKey = "translation"

    init() {
        // These files ship inside the app, so a failure here is a broken build, not something to recover from.
        do {
            let urls = Bundle.main.urls(forResourcesWithExtension: "sqlite", subdirectory: nil) ?? []
            translations = try urls.map(Translation.init).sorted { $0.name < $1.name }
            let daily = Bundle.main.url(forResource: "DailyVerses", withExtension: "json")!
            dailyVerses = try DailyVerses(json: Data(contentsOf: daily))
        } catch {
            fatalError("Bundled text can't be read: \(error)")
        }
        let chosen = UserDefaults.standard.string(forKey: Self.translationKey)
        translation = translations.first { $0.id == chosen } ?? translations.first { $0.id == "KJV" } ?? translations[0]

        file = LibraryFile(url: .applicationSupportDirectory.appending(path: "library.json"))
        library = file.load()
        date = .now
        #if DEBUG
        if UserDefaults.standard.bool(forKey: "resetLibrary") { library = Library() }
        #endif
        refreshDate()
    }

    // MARK: Today

    var dailyVerse: VerseReference { dailyVerses.reference(for: date) }

    func refreshDate() {
        date = .now
        #if DEBUG
        // Lets UI tests pick the day: -today 2026-12-24
        if let day = UserDefaults.standard.string(forKey: "today"),
           let fixed = try? Date("\(day)T12:00:00Z", strategy: .iso8601) {
            date = fixed
        }
        #endif
    }

    // MARK: Plans

    var plans: [ReadingPlan] { ReadingPlan.all(for: translation) }

    // MARK: Library

    func change(_ edit: (inout Library) -> Void) {
        edit(&library)
        do {
            try file.save(library)
        } catch {
            showsSaveError = true
        }
    }

    func isSaved(_ verse: VerseReference) -> Bool { library.isSaved(verse) }

    func toggleSaved(_ verse: VerseReference) {
        change { $0.toggleSaved(verse) }
    }

    // MARK: Text

    func verse(_ reference: VerseReference) -> Verse? {
        try? translation.verse(reference)
    }

    /// “Be still, …” Psalm 46:10 (KJV)
    func shareText(for verse: Verse) -> String {
        "“\(verse.text.plain)”\n\(translation.title(of: verse.reference)) (\(translation.id))"
    }
}
