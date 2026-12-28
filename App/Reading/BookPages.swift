import BibleKit
import SwiftUI

/// Pages that turn like a book's: one at a time, or in pairs around the fold when two pages face each other.
/// With Reduce Motion on, they slide instead of curling.
struct BookPages: UIViewControllerRepresentable {
    let reader: Reader
    /// The reader's place, so that a change to it updates this view.
    var place: Place
    let layout: PageLayout
    let model: AppModel
    let curls: Bool

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIViewController(context: Context) -> PageTurner {
        let spine: UIPageViewController.SpineLocation = layout.isSpread ? .mid : .min
        let turner = PageTurner(
            transitionStyle: curls ? .pageCurl : .scroll, navigationOrientation: .horizontal,
            options: curls ? [.spineLocation: spine.rawValue] : nil
        )
        if curls { turner.isDoubleSided = layout.isSpread }
        turner.view.backgroundColor = UIColor(Palette.page)
        turner.dataSource = context.coordinator
        turner.delegate = context.coordinator
        // A tap selects a verse, so only a swipe or the page buttons turn the page.
        for case let tap as UITapGestureRecognizer in turner.gestureRecognizers { tap.isEnabled = false }
        context.coordinator.turner = turner
        return turner
    }

    func updateUIViewController(_ turner: PageTurner, context: Context) {
        context.coordinator.parent = self
        context.coordinator.update()
    }

    final class PageTurner: UIPageViewController {
        override func viewIsAppearing(_ animated: Bool) {
            super.viewIsAppearing(animated)
            // Swiping back a page would otherwise leave the chapter. Swiping from the edge of the display still does.
            guard let back = navigationController?.interactiveContentPopGestureRecognizer else { return }
            for case let pan as UIPanGestureRecognizer in gestureRecognizers { back.require(toFail: pan) }
        }
    }

    final class Coordinator: NSObject, UIPageViewControllerDataSource, UIPageViewControllerDelegate {
        var parent: BookPages
        weak var turner: PageTurner?
        private var pagination: Pagination
        /// The place on display. It differs from the reader's when they have asked to go somewhere.
        private var shownPlace: Place?
        private var isTurning = false

        init(_ parent: BookPages) {
            self.parent = parent
            pagination = Pagination(layout: parent.layout, model: parent.model)
        }

        private var isSpread: Bool { parent.layout.isSpread }
        /// Curling pages are the two sides of a sheet. Sliding pages move as a whole spread.
        private var pagesPerLeaf: Int { isSpread && !parent.curls ? 2 : 1 }
        private var leaves: [LeafController] { turner?.viewControllers as? [LeafController] ?? [] }

        // MARK: Going to a place

        func update() {
            guard !isTurning else { return }
            let place = parent.place
            let isNewLayout = pagination.layout != parent.layout
            if isNewLayout { pagination = Pagination(layout: parent.layout, model: parent.model) }
            guard isNewLayout || place != shownPlace else { return }

            let pages = pagination.pages(of: place.chapter)
            guard !pages.isEmpty else { return }
            var index = place.verse.flatMap { Pages.index(ofVerse: $0, character: place.character, in: pages) } ?? 0
            if isSpread { index -= index % 2 }
            let old = leaves.first?.leaf
            let new = Leaf(chapter: place.chapter, index: index)
            shownPlace = place
            guard isNewLayout || old != new else { return }
            show(
                new, forward: old.map { $0.chapter != new.chapter || $0.index < new.index } ?? true,
                animated: old != nil && !isNewLayout && parent.curls
            )
        }

        private func show(_ leaf: Leaf, forward: Bool, animated: Bool) {
            var controllers = [controller(for: leaf)]
            if isSpread, parent.curls {
                controllers.append(controller(for: Leaf(chapter: leaf.chapter, index: leaf.index + 1)))
            }
            isTurning = animated
            turner?.setViewControllers(controllers, direction: forward ? .forward : .reverse, animated: animated) {
                [weak self] _ in
                guard animated else { return }
                self?.finishTurning()
            }
        }

        // MARK: Turning

        func turn(forward: Bool) {
            guard !isTurning, let edge = forward ? leaves.last : leaves.first,
                  var leaf = leaf(beside: edge.leaf, forward: forward) else { return }
            if isSpread { leaf.index -= leaf.index % 2 }
            show(leaf, forward: forward, animated: true)
        }

        private func finishTurning() {
            isTurning = false
            // Unless they asked to go elsewhere during the turn, they are now where the page begins.
            if parent.reader.place == shownPlace, let leaf = leaves.first?.leaf {
                let place = place(at: leaf)
                shownPlace = place
                if parent.reader.place.chapter != place.chapter { parent.reader.selection = [] }
                if parent.reader.place != place { parent.reader.place = place }
                announce(leaf)
            }
            parent.place = parent.reader.place
            update()
        }

        private func place(at leaf: Leaf) -> Place {
            let start = Place(chapter: leaf.chapter)
            let pages = pagination.pages(of: leaf.chapter)
            guard leaf.index > 0, pages.indices.contains(leaf.index) else { return start }
            for case .verse(let verse, let part) in pages[leaf.index] {
                return Place(chapter: leaf.chapter, verse: verse.reference.verse, character: part.lowerBound)
            }
            return start
        }

        private func announce(_ leaf: Leaf) {
            let title = parent.model.translation.title(of: leaf.chapter)
            UIAccessibility.post(notification: .pageScrolled, argument: "\(title), page \(leaf.index + 1)")
        }

        private func leaf(beside leaf: Leaf, forward: Bool) -> Leaf? {
            let index = leaf.index + (forward ? pagesPerLeaf : -pagesPerLeaf)
            if index >= 0, index < pagination.pages(of: leaf.chapter).count {
                return Leaf(chapter: leaf.chapter, index: index)
            }
            let translation = parent.model.translation
            guard let chapter = forward
                ? translation.chapter(after: leaf.chapter) : translation.chapter(before: leaf.chapter) else { return nil }
            let count = pagination.pages(of: chapter).count
            guard count > 0 else { return nil }
            return Leaf(chapter: chapter, index: forward ? 0 : count - pagesPerLeaf)
        }

        private func controller(for leaf: Leaf) -> LeafController {
            let pages = pagination.pages(of: leaf.chapter)
            let translation = parent.model.translation
            return LeafController(leaf: leaf, view: LeafView(
                pages: (leaf.index..<leaf.index + pagesPerLeaf).map { index in
                    LeafView.Page(index: index, items: pages.indices.contains(index) ? pages[index] : [])
                },
                pageCount: pages.last?.isEmpty == true ? pages.count - 1 : pages.count,
                canTurnBack: leaf.index > 1 || translation.chapter(before: leaf.chapter) != nil
                    || (!isSpread && leaf.index > 0),
                canTurnForward: leaf.index + (isSpread ? 2 : 1) < pages.count
                    || translation.chapter(after: leaf.chapter) != nil,
                layout: pagination.layout,
                model: parent.model,
                reader: parent.reader
            ) { [weak self] in self?.turn(forward: $0) })
        }

        // MARK: UIPageViewController

        func pageViewController(
            _ pageViewController: UIPageViewController, viewControllerAfter viewController: UIViewController
        ) -> UIViewController? {
            neighbor(of: viewController, forward: true)
        }

        func pageViewController(
            _ pageViewController: UIPageViewController, viewControllerBefore viewController: UIViewController
        ) -> UIViewController? {
            neighbor(of: viewController, forward: false)
        }

        private func neighbor(of controller: UIViewController, forward: Bool) -> UIViewController? {
            guard let current = controller as? LeafController else { return nil }
            return leaf(beside: current.leaf, forward: forward).map(self.controller)
        }

        func pageViewController(
            _ pageViewController: UIPageViewController, willTransitionTo pendingViewControllers: [UIViewController]
        ) {
            isTurning = true
        }

        func pageViewController(
            _ pageViewController: UIPageViewController, didFinishAnimating finished: Bool,
            previousViewControllers: [UIViewController], transitionCompleted completed: Bool
        ) {
            if completed {
                finishTurning()
            } else {
                isTurning = false
                update()
            }
        }
    }
}

/// One side of a sheet, or a whole spread when pages slide.
struct Leaf: Equatable {
    var chapter: ChapterReference
    /// Its first page.
    var index: Int
}

final class LeafController: UIHostingController<LeafView> {
    let leaf: Leaf

    init(leaf: Leaf, view: LeafView) {
        self.leaf = leaf
        super.init(rootView: view)
        // Pages lie under the bars and keep their own margins.
        safeAreaRegions = []
        self.view.backgroundColor = UIColor(Palette.page)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) isn't used") }
}
