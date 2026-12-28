import BibleKit
import SwiftUI

/// The Bible open at a chapter, read by turning pages. Turning past the last page goes on to the next chapter.
/// On a wide display in landscape, such as an open iPhone Duo, two pages face each other.
struct ChapterView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.legibilityWeight) private var legibilityWeight
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var reader: Reader
    @State private var showsTranslations = false
    @State private var showsVerses = false

    init(passage: Passage) {
        _reader = State(initialValue: Reader(passage: passage))
    }

    var body: some View {
        let reference = reader.place.chapter
        let chapter = try? model.translation.chapter(reference)
        Group {
            if let chapter, !chapter.verses.isEmpty {
                pages
            } else {
                ContentUnavailableView(
                    "Chapter Not Found", systemImage: "book.closed",
                    description: Text("\(model.translation.name) doesn’t have this chapter.")
                )
            }
        }
        .background { Palette.page.ignoresSafeArea() }
        .navigationTitle(model.translation.title(of: reference))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Go to Verse", systemImage: "list.number") { showsVerses = true }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button(model.translation.id) { showsTranslations = true }
                    .accessibilityLabel("Translation: \(model.translation.name)")
            }
        }
        .sheet(isPresented: $showsTranslations) { TranslationPicker() }
        .sheet(isPresented: $showsVerses) {
            VersePicker(
                title: model.translation.title(of: reference),
                verses: chapter?.verses.map(\.reference.verse) ?? []
            ) { reader.go(to: reference.verse($0)) }
        }
    }

    private var pages: some View {
        GeometryReader { proxy in
            let layout = PageLayout(
                size: proxy.size, insets: proxy.safeAreaInsets, typeSize: typeSize, legibilityWeight: legibilityWeight,
                translation: model.translation.id, dailyVerse: model.dailyVerse
            )
            if layout.textHeight > 0 {
                BookPages(reader: reader, place: reader.place, layout: layout, model: model, curls: !reduceMotion)
                    // How pages turn is fixed once they are made.
                    .id([layout.isSpread, reduceMotion])
                    .ignoresSafeArea()
                    .overlay(alignment: .bottomLeading) {
                        actions.frame(maxWidth: layout.isSpread ? layout.pageWidth - layout.insets.leading : .infinity)
                    }
            }
        }
    }

    /// In place of the page number, so that it never covers the text.
    private var actions: some View {
        let selected = selectedVerses
        return ZStack {
            if !selected.isEmpty { VerseActions(verses: selected) { reader.selection = [] } }
        }
        .animation(.snappy, value: reader.selection)
    }

    /// In the order they are printed. They stay selected when the page turns, but not when the chapter does.
    private var selectedVerses: [Verse] {
        guard !reader.selection.isEmpty else { return [] }
        let verses = (try? model.translation.chapter(reader.place.chapter).verses) ?? []
        return verses.filter { reader.selection.contains($0.reference) }
    }
}

/// What can be done with the selected verses, named as "Psalm 46:1–3, 10".
private struct VerseActions: View {
    @Environment(AppModel.self) private var model
    let verses: [Verse]
    let clear: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            Text(model.translation.title(of: verses.map(\.reference)))
                .font(.subheadline.weight(.semibold))
                .lineLimit(2)
                .minimumScaleFactor(0.8)
                .accessibilityIdentifier("selected-verses")
            Spacer(minLength: 8)
            SaveButton(verses: verses.map(\.reference)).frame(minWidth: 48, minHeight: 48)
            ShareButton(verses: verses).frame(minWidth: 48, minHeight: 48)
            Button("Clear Selection", systemImage: "xmark", action: clear).frame(minWidth: 48, minHeight: 48)
        }
        .labelStyle(.iconOnly)
        .foregroundStyle(Palette.ink)
        .padding(.leading, 18)
        .padding(.trailing, 6)
        .frame(maxWidth: 360, minHeight: 52)
        .glassEffect(.regular.interactive())
        .padding(.horizontal, 20)
        .padding(.bottom, 4)
        .transition(.move(edge: .bottom).combined(with: .opacity))
    }
}
