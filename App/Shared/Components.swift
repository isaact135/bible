import BibleKit
import SwiftUI

/// Somewhere to read: a chapter, and the verse to open it at.
struct Passage: Hashable {
    var chapter: ChapterReference
    var verse: Int?

    init(_ chapter: ChapterReference, verse: Int? = nil) {
        self.chapter = chapter
        self.verse = verse
    }

    init(_ verse: VerseReference) {
        self.init(verse.chapterReference, verse: verse.verse)
    }
}

struct SaveButton: View {
    @Environment(AppModel.self) private var model
    let verses: [VerseReference]

    var body: some View {
        let isSaved = verses.allSatisfy(model.isSaved)
        Button(
            isSaved ? "Remove from Saved" : verses.count == 1 ? "Save Verse" : "Save Verses",
            systemImage: isSaved ? "bookmark.fill" : "bookmark"
        ) {
            model.toggleSaved(verses)
        }
        .sensoryFeedback(.selection, trigger: isSaved)
    }
}

struct ShareButton: View {
    @Environment(AppModel.self) private var model
    /// Verses of one chapter, in order.
    let verses: [Verse]

    var body: some View {
        ShareLink(item: model.translation.quotation(of: verses)) {
            Label(verses.count == 1 ? "Share Verse" : "Share Verses", systemImage: "square.and.arrow.up")
        }
    }
}

/// Chapter or verse numbers to choose from. The name goes before each number for VoiceOver, as in "Psalm 46".
struct NumberGrid: View {
    let numbers: [Int]
    let name: String
    let choose: (Int) -> Void

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 46), spacing: 6)], spacing: 6) {
            ForEach(numbers, id: \.self) { number in
                Button { choose(number) } label: {
                    Text("\(number)")
                        .foregroundStyle(Palette.ink)
                        .frame(maxWidth: .infinity, minHeight: 46)
                        .background(Palette.groupedPage, in: .rect(cornerRadius: 14))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(name) \(number)")
            }
        }
    }
}

/// A woodcut across the top of a page, ending in a wave.
struct HeroArt: View {
    let name: String
    var height: CGFloat = 268

    var body: some View {
        GeometryReader { proxy in
            // iPhone Duo keeps its controls at the side, so the picture and its wave run beneath them.
            let insets = proxy.safeAreaInsets
            Color.clear
                .overlay { Image(name).resizable().scaledToFill() }
                .clipped()
                .backgroundExtensionEffect()
                .overlay(alignment: .bottom) {
                    Wave().fill(Palette.groupedPage).frame(height: 44)
                }
                .frame(width: proxy.size.width + insets.leading + insets.trailing)
                .offset(x: -insets.leading)
        }
        .frame(height: height)
        .accessibilityHidden(true)
    }
}

private nonisolated struct Wave: Shape {
    func path(in rect: CGRect) -> Path {
        func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: rect.minX + x / 390 * rect.width, y: rect.minY + y / 44 * rect.height)
        }
        return Path { path in
            path.move(to: point(0, 26))
            path.addCurve(to: point(210, 22), control1: point(70, 2), control2: point(140, 6))
            path.addCurve(to: point(390, 18), control1: point(280, 38), control2: point(330, 38))
            path.addLine(to: point(390, 45))
            path.addLine(to: point(0, 45))
        }
    }
}

struct Card<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Palette.card, in: .rect(cornerRadius: 26))
            .clipShape(.rect(cornerRadius: 26))
    }
}

struct ProgressLine: View {
    let read: Int
    let total: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ProgressView(value: Double(read), total: Double(total))
            Text("\(read) of \(total) days read")
                .font(.footnote)
                .foregroundStyle(Palette.secondaryInk)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(read) of \(total) days read")
    }
}
