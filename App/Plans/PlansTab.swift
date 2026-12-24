import BibleKit
import SwiftUI

struct PlansTab: View {
    @Environment(AppModel.self) private var model
    @State private var selected: String?
    @State private var path: [Passage] = []
    @State private var column = NavigationSplitViewColumn.sidebar

    var body: some View {
        NavigationSplitView(preferredCompactColumn: $column) {
            PlanList { plan in
                path = []
                selected = plan.id
                column = .detail
            }
        } detail: {
            NavigationStack(path: $path) {
                // With room for both, start on the plan in progress rather than an empty pane.
                let plans = model.plans
                let plan = plans.first { $0.id == selected }
                    ?? plans.first { model.library.daysRead[$0.id] != nil }
                    ?? plans[0]
                PlanView(plan: plan)
                    .id(plan.id)
                    .navigationDestination(for: Passage.self) { ChapterView(passage: $0) }
            }
        }
    }
}

extension ReadingPlan {
    var art: String {
        switch id {
        case "psalms": "PlanPsalms"
        case "gospels": "PlanGospels"
        case "proverbs": "PlanProverbs"
        case "john": "PlanJohn"
        default: "PlanBible"
        }
    }
}

private struct PlanList: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var typeSize
    let open: (ReadingPlan) -> Void

    var body: some View {
        let started = model.plans.filter { model.library.daysRead[$0.id] != nil }
        let others = model.plans.filter { model.library.daysRead[$0.id] == nil }
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                if !started.isEmpty {
                    heading("In progress")
                    ForEach(started) { plan in
                        Button { open(plan) } label: { StartedPlanCard(plan: plan, read: model.library.daysRead[plan.id] ?? 0) }
                    }
                }
                if !others.isEmpty {
                    heading(started.isEmpty ? "Choose a plan" : "More plans")
                    let columns = Array(
                        repeating: GridItem(.flexible(), spacing: 14, alignment: .top),
                        count: typeSize.isAccessibilitySize ? 1 : 2
                    )
                    LazyVGrid(columns: columns, alignment: .leading, spacing: 18) {
                        ForEach(others) { plan in
                            Button { open(plan) } label: {
                                ArtTile(art: plan.art, title: plan.name, detail: plan.pace)
                            }
                        }
                    }
                }
            }
            .buttonStyle(.plain)
            .padding(16)
        }
        .background { Palette.groupedPage.ignoresSafeArea() }
        .navigationTitle("Plans")
    }

    private func heading(_ text: LocalizedStringKey) -> some View {
        Text(text).font(.title3.weight(.semibold)).foregroundStyle(Palette.ink)
            .padding(.top, 6)
            .accessibilityAddTraits(.isHeader)
    }
}

/// A small woodcut with a caption, used for plans and search topics.
struct ArtTile: View {
    let art: String
    let title: String
    var detail: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Color.clear
                .frame(height: 128)
                .overlay { Image(art).resizable().scaledToFill() }
                .clipShape(.rect(cornerRadius: 22))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(Palette.ink)
                if let detail { Text(detail).font(.footnote).foregroundStyle(Palette.secondaryInk) }
            }
            .multilineTextAlignment(.leading)
            .padding(.horizontal, 4)
        }
        .contentShape(.rect)
    }
}

private struct StartedPlanCard: View {
    @Environment(AppModel.self) private var model
    let plan: ReadingPlan
    let read: Int

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 0) {
                Color.clear
                    .frame(height: 178)
                    .overlay { Image(plan.art).resizable().scaledToFill() }
                    .clipped()
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 10) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(plan.name).font(.headline).foregroundStyle(Palette.ink)
                        Text(next).font(.subheadline).foregroundStyle(Palette.secondaryInk)
                    }
                    ProgressLine(read: read, total: plan.days.count)
                }
                .padding(EdgeInsets(top: 14, leading: 18, bottom: 16, trailing: 18))
            }
        }
        .contentShape(.rect(cornerRadius: 26))
    }

    private var next: String {
        read < plan.days.count ? "Day \(read + 1): \(model.translation.title(of: plan.days[read]))" : "Finished"
    }
}
