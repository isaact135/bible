import BibleKit
import SwiftUI

/// A chapter. On a wide display, such as an open iPhone Duo, it reads across two pages.
struct ChapterView: View {
    @Environment(AppModel.self) private var model
    private let opening: Passage
    @State private var reference: ChapterReference
    @State private var selection: VerseReference?
    @State private var showsTranslations = false

    init(passage: Passage) {
        opening = passage
        _reference = State(initialValue: passage.chapter)
    }

    var body: some View {
        Group {
            if let chapter = try? model.translation.chapter(reference), !chapter.verses.isEmpty {
                ChapterPages(chapter: chapter, openingVerse: openingVerse, selection: $selection) { turn(to: $0) }
                    .id(reference)
            } else {
                ContentUnavailableView(
                    "Chapter Not Found", systemImage: "book.closed",
                    description: Text("\(model.translation.name) doesn’t have this chapter.")
                )
            }
        }
        .background { Palette.page.ignoresSafeArea() }
        .navigationTitle(model.translation.title(of: reference))
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button(model.translation.id) { showsTranslations = true }
                    .accessibilityLabel("Translation: \(model.translation.name)")
            }
        }
        .sheet(isPresented: $showsTranslations) { TranslationPicker() }
    }

    private var openingVerse: VerseReference? {
        guard reference == opening.chapter, let verse = opening.verse else { return nil }
        return reference.verse(verse)
    }

    private func turn(to chapter: ChapterReference) {
        selection = nil
        reference = chapter
    }
}

private struct ChapterPages: View {
    @Environment(AppModel.self) private var model
    let chapter: Chapter
    let openingVerse: VerseReference?
    @Binding var selection: VerseReference?
    let turn: (ChapterReference) -> Void

    @ScaledMetric private var textSize = 20.0

    var body: some View {
        GeometryReader { proxy in
            ScrollViewReader { scroll in
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        if proxy.size.width >= 700, proxy.size.height >= 500 {
                            facingPages(in: proxy)
                        } else {
                            LazyVStack(alignment: .leading, spacing: 10) {
                                verses(chapter.verses.indices)
                            }
                            .frame(maxWidth: 620)
                            .padding(.horizontal, 20)
                            .frame(maxWidth: .infinity)
                        }
                        ChapterTurner(reference: chapter.reference, turn: turn)
                            .padding(20)
                    }
                }
                .onAppear {
                    if let openingVerse, openingVerse.verse > 1 { scroll.scrollTo(openingVerse, anchor: .center) }
                }
            }
        }
        .safeAreaInset(edge: .bottom) {
            if let verse = chapter.verses.first(where: { $0.reference == selection }) {
                VerseActions(verse: verse)
            }
        }
        .animation(.snappy, value: selection)
    }

    @ViewBuilder private func verses(_ range: Range<Int>) -> some View {
        ForEach(chapter.verses[range]) { verse in
            ForEach(headings(before: verse.reference.verse), id: \.self) { HeadingText(heading: $0) }
            VerseRow(verse: verse, selection: $selection).id(verse.reference)
        }
        if range.upperBound == chapter.verses.count, let last = chapter.verses.last {
            ForEach(headings(before: last.reference.verse + 1), id: \.self) { HeadingText(heading: $0) }
        }
    }

    private func headings(before verse: Int) -> [Heading] {
        chapter.headings.filter { $0.beforeVerse == verse }
    }

    /// The gutter sits at the center of the display, so the fold never crosses a line of text.
    private func facingPages(in proxy: GeometryProxy) -> some View {
        let insets = proxy.safeAreaInsets
        let center = (proxy.size.width + insets.leading + insets.trailing) / 2 - insets.leading
        let spreads = Spreads.divide(
            lengths: chapter.verses.map { $0.text.plain.count },
            pageCapacity: pageCapacity(width: proxy.size.width - center, height: proxy.size.height)
        )
        return LazyVStack(alignment: .leading, spacing: 28) {
            ForEach(spreads, id: \.left) { spread in
                HStack(alignment: .top, spacing: 0) {
                    VStack(alignment: .leading, spacing: 6) { verses(spread.left) }
                        .padding(.horizontal, 32)
                        .frame(width: center, alignment: .leading)
                    VStack(alignment: .leading, spacing: 6) { verses(spread.right) }
                        .padding(.horizontal, 32)
                        .frame(width: proxy.size.width - center, alignment: .leading)
                }
                .overlay(alignment: .topLeading) {
                    Rectangle().fill(Palette.line).frame(width: 1).offset(x: center)
                }
            }
        }
    }

    /// Roughly how many characters fit a page: serif letters average a little under half their point size.
    private func pageCapacity(width: CGFloat, height: CGFloat) -> Int {
        let perLine = max(width - 64, 100) / (textSize * 0.46)
        let lines = height / (textSize * 1.8)
        return max(Int(perLine * lines * 0.8), 1)
    }
}

private struct VerseRow: View {
    @Environment(AppModel.self) private var model
    let verse: Verse
    @Binding var selection: VerseReference?

    var body: some View {
        let isToday = verse.reference == model.dailyVerse
        let isSelected = verse.reference == selection
        Button {
            selection = isSelected ? nil : verse.reference
        } label: {
            VStack(alignment: .leading, spacing: 4) {
                if isToday {
                    Text("Verse of the day")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.tint)
                }
                ScriptureText(verse.text, number: verse.reference.verse, size: 20)
                    .foregroundStyle(Palette.ink)
                    .multilineTextAlignment(.leading)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, isToday ? 12 : 2)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(isToday ? Palette.highlight : .clear, in: .rect(cornerRadius: 14))
            .overlay {
                if isSelected { RoundedRectangle(cornerRadius: 14).strokeBorder(.tint, lineWidth: 2) }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .padding(.horizontal, -10)
        .accessibilityIdentifier("verse-\(verse.reference.verse)")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityHint("Shows Save and Share")
        .accessibilityAction(named: model.isSaved(verse.reference) ? "Remove from Saved" : "Save Verse") {
            model.toggleSaved(verse.reference)
        }
    }
}

private struct HeadingText: View {
    let heading: Heading

    var body: some View {
        Group {
            if heading.kind == .acrostic {
                Text(heading.text.plain).font(.subheadline.weight(.semibold)).padding(.top, 12)
            } else {
                Text(heading.text.plain).font(.system(.body, design: .serif)).italic().padding(.bottom, 8)
            }
        }
        .foregroundStyle(Palette.secondaryInk)
        .accessibilityAddTraits(heading.kind == .acrostic ? .isHeader : [])
    }
}

private struct VerseActions: View {
    @Environment(AppModel.self) private var model
    let verse: Verse

    var body: some View {
        HStack(spacing: 0) {
            Text(model.translation.title(of: verse.reference))
                .font(.subheadline.weight(.semibold))
            Spacer()
            SaveButton(verse: verse.reference).frame(minWidth: 48, minHeight: 48)
            ShareButton(verse: verse).frame(minWidth: 48, minHeight: 48)
        }
        .labelStyle(.iconOnly)
        .foregroundStyle(Palette.ink)
        .padding(.leading, 18)
        .padding(.trailing, 6)
        .frame(maxWidth: 360, minHeight: 52)
        .glassEffect(.regular.interactive())
        .padding(.horizontal, 20)
        .padding(.bottom, 10)
        .transition(.move(edge: .bottom).combined(with: .opacity))
    }
}

private struct ChapterTurner: View {
    @Environment(AppModel.self) private var model
    let reference: ChapterReference
    let turn: (ChapterReference) -> Void

    var body: some View {
        VStack(spacing: 12) {
            if let next = model.translation.chapter(after: reference) {
                button("Next: \(model.translation.title(of: next))") { turn(next) }
            }
            if let previous = model.translation.chapter(before: reference) {
                button("Previous: \(model.translation.title(of: previous))") { turn(previous) }
            }
        }
        .frame(maxWidth: 420)
        .frame(maxWidth: .infinity)
    }

    private func button(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(.headline).frame(maxWidth: .infinity, minHeight: 38)
        }
        .buttonStyle(.bordered)
        .buttonBorderShape(.capsule)
    }
}
