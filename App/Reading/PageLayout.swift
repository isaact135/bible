import BibleKit
import SwiftUI

/// Everything that decides where the pages of a chapter break. When it changes, the text is divided again.
struct PageLayout: Equatable {
    /// The space inside the bars.
    var size: CGSize
    /// The space under the bars, which pages fill so that they turn as whole sheets.
    var insets: EdgeInsets
    var typeSize: DynamicTypeSize
    var legibilityWeight: LegibilityWeight?
    var translation: Translation.ID
    var dailyVerse: VerseReference

    /// Room under the text for the page number, and for the selected verses in its place.
    static let footerHeight: CGFloat = 58
    private static let topMargin: CGFloat = 8

    /// Whether two pages face each other, as on an open iPhone Duo. Only a display wider than it is tall has them,
    /// and only when a sidebar doesn't leave too little of the left page.
    var isSpread: Bool {
        size.width >= 700 && size.height >= 500 && size.width > size.height
            && fullWidth / 2 - max(insets.leading, insets.trailing) >= 350
    }
    var spacing: CGFloat { isSpread ? 6 : 10 }

    var fullWidth: CGFloat { size.width + insets.leading + insets.trailing }
    /// Facing pages meet at the center of the display, so the fold never crosses a line of text.
    var pageWidth: CGFloat { isSpread ? fullWidth / 2 : fullWidth }
    var textHeight: CGFloat { size.height - Self.topMargin - Self.footerHeight }

    func isLeft(_ page: Int) -> Bool { isSpread && page.isMultiple(of: 2) }
    func isRight(_ page: Int) -> Bool { isSpread && !page.isMultiple(of: 2) }

    func margins(of page: Int) -> EdgeInsets {
        let side: CGFloat = isSpread ? 32 : max(20, (size.width - 620) / 2)
        return EdgeInsets(
            top: insets.top + Self.topMargin,
            leading: (isRight(page) ? 0 : insets.leading) + side,
            bottom: insets.bottom,
            trailing: (isLeft(page) ? 0 : insets.trailing) + side
        )
    }

    func textWidth(of page: Int) -> CGFloat {
        let margins = margins(of: page)
        return max(pageWidth - margins.leading - margins.trailing, 1)
    }
}

/// The pages of each chapter in one layout, divided as they are needed.
final class Pagination {
    let layout: PageLayout
    private let model: AppModel
    private var chapters: [ChapterReference: [[PageItem]]] = [:]
    private var measurer: UIHostingController<MeasuredItem>?

    init(layout: PageLayout, model: AppModel) {
        self.layout = layout
        self.model = model
    }

    func pages(of reference: ChapterReference) -> [[PageItem]] {
        if let pages = chapters[reference] { return pages }
        guard let chapter = try? model.translation.chapter(reference) else { return [] }
        var pages = Pages.divide(chapter, height: layout.textHeight, spacing: layout.spacing) {
            height(of: $0, on: $1)
        }
        // Each chapter begins on a left page, so the last spread may end with a blank one.
        if layout.isSpread, !pages.count.isMultiple(of: 2) { pages.append([]) }
        chapters[reference] = pages
        return pages
    }

    /// Measures the view that is shown, so the text always fits its page.
    private func height(of item: PageItem, on page: Int) -> Double {
        let view = MeasuredItem(item: item, layout: layout, model: model)
        let measurer = measurer ?? UIHostingController(rootView: view)
        self.measurer = measurer
        measurer.safeAreaRegions = []
        measurer.rootView = view
        let space = CGSize(width: layout.textWidth(of: page), height: .greatestFiniteMagnitude)
        return measurer.sizeThatFits(in: space).height.rounded(.up)
    }
}

private struct MeasuredItem: View {
    let item: PageItem
    let layout: PageLayout
    let model: AppModel

    var body: some View {
        PageItemView(item: item, reader: nil)
            .environment(model)
            .environment(\.dynamicTypeSize, layout.typeSize)
            .environment(\.legibilityWeight, layout.legibilityWeight)
    }
}
