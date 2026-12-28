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

extension GeometryProxy {
    /// The size with the safe area included, so the keyboard doesn't change it.
    var fullSize: CGSize {
        CGSize(
            width: size.width + safeAreaInsets.leading + safeAreaInsets.trailing,
            height: size.height + safeAreaInsets.top + safeAreaInsets.bottom
        )
    }
}

/// A whole woodcut across the top of a page, ending in a wave.
struct HeroArt: View {
    let name: String
    /// The height of the page it heads. On a wide, short page the picture is made smaller rather than cropped.
    let pageHeight: CGFloat

    /// Every woodcut is drawn in this shape.
    private let aspectRatio: CGFloat = 4 / 3
    /// The wave is cut from a reflection below the picture, so it doesn't cover any of it.
    private let waveHeight: CGFloat = 44

    var body: some View {
        Color.clear
            .aspectRatio(aspectRatio, contentMode: .fit)
            .frame(maxWidth: pageHeight * 0.55 * aspectRatio)
            .frame(maxWidth: .infinity)
            .padding(.bottom, waveHeight)
            .overlay {
                GeometryReader { proxy in
                    let height = proxy.size.height - waveHeight
                    let width = height * aspectRatio
                    let insets = proxy.safeAreaInsets
                    VStack(spacing: 0) {
                        Image(name).resizable().frame(width: width, height: height)
                        Image(name).resizable().frame(width: width, height: height)
                            .scaleEffect(y: -1)
                            .frame(height: waveHeight, alignment: .top)
                            .clipped()
                    }
                    // Carries the picture on into any space beside it, and beneath iPhone Duo's controls at the side.
                    .backgroundExtensionEffect()
                    .safeAreaPadding(.horizontal, max(0, (proxy.size.width - width) / 2))
                    .overlay(alignment: .bottomLeading) {
                        Wave().fill(Palette.groupedPage)
                            .frame(width: proxy.fullSize.width, height: waveHeight)
                            .offset(x: -insets.leading)
                    }
                }
            }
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
