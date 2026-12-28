import BibleKit
import SwiftUI

/// The page or pages that turn together, up to the edges of the display.
struct LeafView: View {
    struct Page {
        let index: Int
        let items: [PageItem]
    }

    let pages: [Page]
    let pageCount: Int
    let canTurnBack: Bool
    let canTurnForward: Bool
    let layout: PageLayout
    let model: AppModel
    let reader: Reader
    /// Turns forward when true.
    let turn: (Bool) -> Void

    var body: some View {
        HStack(spacing: 0) {
            ForEach(pages, id: \.index) { page($0) }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Palette.page)
        .environment(model)
        .accessibilityScrollAction { edge in
            if edge == .trailing { turn(true) } else if edge == .leading { turn(false) }
        }
    }

    private func page(_ page: Page) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: layout.spacing) {
                ForEach(page.items, id: \.self) { item in
                    PageItemView(item: item, reader: reader).fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            footer(of: page)
        }
        .padding(layout.margins(of: page.index))
        .frame(width: layout.pageWidth)
        .overlay(alignment: .leading) {
            if layout.isRight(page.index) { Rectangle().fill(Palette.line).frame(width: 1) }
        }
    }

    private func footer(of page: Page) -> some View {
        // The selected verses take this place, on the left of two pages.
        let isCovered = !reader.selection.isEmpty && !layout.isRight(page.index)
        return HStack {
            if !layout.isRight(page.index) {
                button("Previous Page", systemImage: "chevron.backward", forward: false, isShown: canTurnBack)
            }
            Spacer()
            if !page.items.isEmpty {
                Text("\(page.index + 1) of \(pageCount)")
                    .font(.footnote)
                    .monospacedDigit()
                    .accessibilityLabel("Page \(page.index + 1) of \(pageCount)")
            }
            Spacer()
            if !layout.isLeft(page.index) {
                button("Next Page", systemImage: "chevron.forward", forward: true, isShown: canTurnForward)
            }
        }
        .foregroundStyle(Palette.secondaryInk)
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .frame(height: PageLayout.footerHeight)
        .opacity(isCovered ? 0 : 1)
        .accessibilityHidden(isCovered)
    }

    private func button(_ title: String, systemImage: String, forward: Bool, isShown: Bool) -> some View {
        ZStack {
            if isShown {
                Button { turn(forward) } label: {
                    Label(title, systemImage: systemImage)
                        .labelStyle(.iconOnly)
                        .frame(width: 44, height: 44)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
            }
        }
        .frame(width: 44, height: 44)
    }
}

struct PageItemView: View {
    @Environment(AppModel.self) private var model
    let item: PageItem
    /// Nil while measuring.
    let reader: Reader?

    var body: some View {
        switch item {
        case .title(let chapter):
            Text(model.translation.title(of: chapter))
                .font(.system(.largeTitle, design: .serif))
                .foregroundStyle(Palette.ink)
                .padding(.bottom, 8)
                .accessibilityAddTraits(.isHeader)
        case .heading(let heading):
            HeadingText(heading: heading)
        case .verse(let verse, let part):
            VerseRow(verse: verse, part: part, reader: reader)
        }
    }
}

private struct VerseRow: View {
    @Environment(AppModel.self) private var model
    let verse: Verse
    /// The characters printed on this page.
    let part: Range<Int>
    let reader: Reader?

    var body: some View {
        let isToday = verse.reference == model.dailyVerse
        let isStart = part.lowerBound == 0
        let isSelected = reader?.selection.contains(verse.reference) == true
        Button {
            withAnimation(.snappy) { reader?.selection.formSymmetricDifference([verse.reference]) }
        } label: {
            VStack(alignment: .leading, spacing: 4) {
                if isToday, isStart {
                    Text("Verse of the day")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.tint)
                }
                ScriptureText(verse.text.part(part), number: isStart ? verse.reference.verse : nil, size: 20)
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
        .accessibilityIdentifier("verse-\(verse.reference.verse)\(isStart ? "" : "-continued")")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityHint(isSelected ? "Deselects this verse" : "Selects this verse to save or share")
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
