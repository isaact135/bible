import BibleKit
import Observation

/// A place in the text that stays the same however it is divided into pages.
struct Place: Equatable {
    var chapter: ChapterReference
    /// Nil at the start of the chapter.
    var verse: Int?
    /// How far into the verse, for a page that begins partway through one.
    var character = 0
}

/// Where someone is reading, and the verses they have selected.
@Observable
final class Reader {
    var place: Place
    var selection: Set<VerseReference> = []

    init(passage: Passage) {
        place = Place(chapter: passage.chapter, verse: passage.verse)
    }

    /// Selects the verse as well, so it stands out and is ready to save or share.
    func go(to verse: VerseReference) {
        selection = [verse]
        place = Place(chapter: verse.chapterReference, verse: verse.verse)
    }
}
