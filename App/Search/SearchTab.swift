import BibleKit
import SwiftUI

struct SearchTab: View {
    @Environment(AppModel.self) private var model
    @State private var text = ""
    @State private var path: [Passage] = []

    var body: some View {
        NavigationStack(path: $path) {
            GeometryReader { proxy in
                let page = proxy.fullSize
                if proxy.size.width >= 700, page.height >= 500 {
                    // Each side takes half the display, so the fold falls between them.
                    let insets = proxy.safeAreaInsets
                    let center = page.width / 2 - insets.leading
                    HStack(spacing: 0) {
                        SearchTopics(pageSize: CGSize(width: center, height: page.height)) { text = $0 }
                            .frame(width: center)
                        if isSearching {
                            SearchResultsView(text: text, pageHeight: page.height)
                        } else {
                            ContentUnavailableView(
                                "Search the Bible", systemImage: "magnifyingglass",
                                description: Text("Type a word, or a reference such as John 3:16.")
                            )
                        }
                    }
                } else if isSearching {
                    SearchResultsView(text: text, pageHeight: page.height)
                } else {
                    SearchTopics(pageSize: page) { text = $0 }
                }
            }
            .background { Palette.groupedPage.ignoresSafeArea() }
            .navigationTitle("Search")
            .toolbarTitleDisplayMode(.inline)
            .navigationDestination(for: Passage.self) { ChapterView(passage: $0) }
        }
        // The default placement leaves the field off the screen on a closed iPhone Duo.
        .searchable(text: $text, placement: .navigationBarDrawer(displayMode: .always), prompt: "Search the Bible")
        .onSubmit(of: .search) {
            if let reference = model.translation.reference(typed: text) {
                path.append(Passage(reference.chapter, verse: reference.verse))
            }
        }
    }

    private var isSearching: Bool {
        text.trimmingCharacters(in: .whitespaces).count > 1
    }
}

private enum Topic: String, CaseIterable {
    case refuge = "Refuge", mercy = "Mercy", trust = "Trust", strength = "Strength"

    var art: String { "Topic\(rawValue)" }
}

private struct SearchTopics: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    let pageSize: CGSize
    let choose: (String) -> Void

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                HeroArt(name: "SearchSheep", pageHeight: pageSize.height)
                let columns = Array(
                    repeating: GridItem(.flexible(), spacing: 14, alignment: .top),
                    count: typeSize.isAccessibilitySize ? 1 : pageSize.width >= 700 ? 4 : 2
                )
                LazyVGrid(columns: columns, spacing: 16) {
                    ForEach(Topic.allCases, id: \.self) { topic in
                        Button { choose(topic.rawValue) } label: { ArtTile(art: topic.art, title: topic.rawValue) }
                            .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 16)
            }
            .padding(.bottom, 20)
        }
    }
}

private struct SearchResultsView: View {
    @Environment(AppModel.self) private var model
    let text: String
    let pageHeight: CGFloat

    private struct Request: Equatable {
        let text: String
        let translation: String
    }

    @State private var results: SearchResults?

    var body: some View {
        let query = SearchQuery(text)
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 14) {
                if let topic = Topic.allCases.first(where: { $0.rawValue.lowercased() == text.lowercased() }) {
                    HeroArt(name: topic.art, pageHeight: pageHeight).padding(.horizontal, -16)
                }
                if let reference = model.translation.reference(typed: text) {
                    referenceLink(reference)
                }
                if let results, results.total > 0 || model.translation.reference(typed: text) == nil {
                    Text(summary(of: results)).font(.subheadline).foregroundStyle(Palette.secondaryInk)
                        .padding(.horizontal, 4)
                    if !results.verses.isEmpty {
                        Card {
                            LazyVStack(alignment: .leading, spacing: 0) {
                                ForEach(results.verses) { verse in
                                    if verse != results.verses.first { Divider().overlay(Palette.line) }
                                    row(verse, query: query)
                                }
                            }
                            .padding(.horizontal, 18)
                        }
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 20)
        }
        .task(id: Request(text: text, translation: model.translation.id)) {
            let translation = model.translation
            let found = await Task.detached { try? translation.search(query) }.value
            if !Task.isCancelled { results = found }
        }
    }

    private func referenceLink(_ reference: TypedReference) -> some View {
        let title = reference.verse.map { model.translation.title(of: reference.chapter.verse($0)) }
            ?? model.translation.title(of: reference.chapter)
        return NavigationLink(value: Passage(reference.chapter, verse: reference.verse)) {
            Card {
                Label("Go to \(title)", systemImage: "book").font(.headline).padding(18)
            }
        }
        .buttonStyle(.plain)
        .foregroundStyle(.tint)
        .padding(.top, 14)
    }

    private func row(_ verse: Verse, query: SearchQuery) -> some View {
        NavigationLink(value: Passage(verse.reference)) {
            VStack(alignment: .leading, spacing: 4) {
                Text(model.translation.title(of: verse.reference))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.tint)
                ScriptureText(verse.text, highlighting: query, size: 17)
                    .foregroundStyle(Palette.ink)
                    .multilineTextAlignment(.leading)
            }
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }

    private func summary(of results: SearchResults) -> String {
        switch results.total {
        case 0: "No verses found"
        case 1: "1 verse"
        case ...results.verses.count: "\(results.total.formatted()) verses"
        default: "\(results.total.formatted()) verses, first \(results.verses.count) shown"
        }
    }
}
