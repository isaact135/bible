import BibleKit
import SwiftUI

/// Books and saved verses beside the chapter being read, or one at a time where there's less room.
struct BibleTab: View {
    private enum Detail: Hashable {
        case saved
        case chapter(ChapterReference)
    }

    @State private var detail: Detail?
    @State private var path: [Passage] = []
    @State private var column = NavigationSplitViewColumn.sidebar

    var body: some View {
        NavigationSplitView(preferredCompactColumn: $column) {
            BookList(
                openSaved: { show(.saved) },
                openChapter: { show(.chapter($0)) }
            )
        } detail: {
            NavigationStack(path: $path) {
                Group {
                    switch detail {
                    case .saved: SavedVersesView()
                    case .chapter(let chapter): ChapterView(passage: Passage(chapter)).id(chapter)
                    case nil:
                        ContentUnavailableView(
                            "Choose a Chapter", systemImage: "book",
                            description: Text("Pick a book, then a chapter, to start reading.")
                        )
                    }
                }
                .navigationDestination(for: Passage.self) { ChapterView(passage: $0) }
            }
        }
    }

    private func show(_ detail: Detail) {
        path = []
        self.detail = detail
        column = .detail
    }
}

private struct BookList: View {
    @Environment(AppModel.self) private var model
    let openSaved: () -> Void
    let openChapter: (ChapterReference) -> Void

    @State private var testament = Book.Testament.old
    @State private var query = ""
    @State private var openBook: String?

    var body: some View {
        List {
            if query.isEmpty {
                Section {
                    Button(action: openSaved) {
                        HStack {
                            Label { Text("Saved Verses").foregroundStyle(Palette.ink) } icon: { Image(systemName: "bookmark.fill") }
                            Spacer()
                            Image(systemName: "chevron.forward")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(Palette.secondaryInk)
                                .accessibilityHidden(true)
                        }
                    }
                }
            }
            Section {
                ForEach(books) { book in
                    DisclosureGroup(isExpanded: isOpen(book)) {
                        chapters(of: book)
                    } label: {
                        Text(book.name).foregroundStyle(Palette.ink)
                    }
                }
            } header: {
                if query.isEmpty {
                    Picker("Testament", selection: $testament) {
                        Text("Old Testament").tag(Book.Testament.old)
                        Text("New Testament").tag(Book.Testament.new)
                    }
                    .pickerStyle(.segmented)
                    .textCase(nil)
                    .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 12, trailing: 0))
                }
            }
            .listRowBackground(Palette.card)
        }
        .scrollContentBackground(.hidden)
        .background(Palette.groupedPage)
        .overlay {
            if books.isEmpty { ContentUnavailableView.search(text: query) }
        }
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Find a book")
        .navigationTitle("Bible")
    }

    private var books: [Book] {
        query.isEmpty
            ? model.translation.books.filter { $0.testament == testament }
            : model.translation.books(matching: query)
    }

    private func isOpen(_ book: Book) -> Binding<Bool> {
        Binding { openBook == book.code } set: { openBook = $0 ? book.code : nil }
    }

    private func chapters(of book: Book) -> some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 46), spacing: 6)], spacing: 6) {
            ForEach(1...book.chapterCount, id: \.self) { number in
                Button {
                    openChapter(ChapterReference(book: book.code, chapter: number))
                } label: {
                    Text("\(number)")
                        .foregroundStyle(Palette.ink)
                        .frame(maxWidth: .infinity, minHeight: 46)
                        .background(Palette.groupedPage, in: .rect(cornerRadius: 14))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(book.chapterName) \(number)")
            }
        }
        .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 16, trailing: 16))
    }
}

struct SavedVersesView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 14) {
                ForEach(model.library.savedVerses, id: \.self) { reference in
                    SavedVerseCard(reference: reference)
                }
            }
            .frame(maxWidth: 620)
            .padding(16)
            .frame(maxWidth: .infinity)
        }
        .background { Palette.groupedPage.ignoresSafeArea() }
        .overlay {
            if model.library.savedVerses.isEmpty {
                ContentUnavailableView(
                    "No Saved Verses", systemImage: "bookmark",
                    description: Text("Tap a verse while reading, then tap the bookmark.")
                )
            }
        }
        .navigationTitle("Saved")
    }
}

private struct SavedVerseCard: View {
    @Environment(AppModel.self) private var model
    let reference: VerseReference

    var body: some View {
        let title = model.translation.title(of: reference)
        Card {
            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(.tint)
                    Spacer()
                    Button("Remove \(title) from Saved", systemImage: "bookmark.fill") {
                        withAnimation { model.toggleSaved(reference) }
                    }
                    .labelStyle(.iconOnly)
                    .frame(width: 44, height: 44)
                }
                NavigationLink(value: Passage(reference)) {
                    Group {
                        if let verse = model.verse(reference) {
                            ScriptureText(verse.text, size: 17)
                        } else {
                            Text("\(model.translation.name) doesn’t have this verse.")
                        }
                    }
                    .foregroundStyle(Palette.ink)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .padding(.trailing, 10)
            }
            .padding(EdgeInsets(top: 8, leading: 18, bottom: 18, trailing: 8))
        }
    }
}
