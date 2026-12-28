import BibleKit
import SwiftUI

struct PlanView: View {
    @Environment(AppModel.self) private var model
    let plan: ReadingPlan
    @State private var showsAllDays = false
    @State private var confirmsStop = false

    var body: some View {
        let read = model.library.daysRead[plan.id]
        GeometryReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    HeroArt(name: plan.art, pageHeight: proxy.fullSize.height)
                    VStack(alignment: .leading, spacing: 14) {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(plan.name).font(.largeTitle.bold()).foregroundStyle(Palette.ink)
                                .accessibilityAddTraits(.isHeader)
                            Text(plan.pace).foregroundStyle(Palette.secondaryInk)
                        }
                        if let read {
                            ProgressLine(read: read, total: plan.days.count)
                            if read < plan.days.count { nextDay(read) }
                        } else {
                            actionButton("Start Plan") { model.change { $0.start(plan) } }
                        }
                        allDays(read: read ?? 0)
                    }
                    .frame(maxWidth: 620)
                    .padding(.horizontal, 20)
                    .padding(.bottom, 20)
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .ignoresSafeArea(edges: .top)
        .background { Palette.groupedPage.ignoresSafeArea() }
        .navigationTitle(plan.name)
        .toolbarTitleDisplayMode(.inline)
        .toolbar {
            // The page shows the plan's name itself, below its picture.
            ToolbarItem(placement: .principal) { Color.clear.frame(width: 1, height: 1).accessibilityHidden(true) }
            if let read {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu("Plan Options", systemImage: "slider.horizontal.3") {
                        if read > 0 {
                            Button("Mark Day \(read) as Unread", systemImage: "arrow.uturn.backward") {
                                model.change { $0.markLastDayUnread(in: plan) }
                            }
                        }
                        Button("Stop Plan", systemImage: "xmark", role: .destructive) { confirmsStop = true }
                    }
                }
            }
        }
        .confirmationDialog("Stop this plan?", isPresented: $confirmsStop, titleVisibility: .visible) {
            Button("Stop Plan", role: .destructive) { model.change { $0.stop(plan) } }
        } message: {
            Text("Your progress in it will be erased.")
        }
    }

    @ViewBuilder private func nextDay(_ day: Int) -> some View {
        heading("Day \(day + 1)")
        Card {
            VStack(spacing: 0) {
                ForEach(plan.days[day], id: \.self) { chapter in
                    if chapter != plan.days[day].first { Divider().overlay(Palette.line) }
                    NavigationLink(value: Passage(chapter)) {
                        HStack {
                            Text(model.translation.title(of: chapter)).foregroundStyle(Palette.ink)
                            Spacer()
                            Image(systemName: "chevron.forward")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(Palette.secondaryInk)
                                .accessibilityHidden(true)
                        }
                        .frame(minHeight: 50)
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 18)
        }
        actionButton("Mark Day \(day + 1) as Read") {
            withAnimation { model.change { $0.markNextDayRead(in: plan) } }
        }
        .sensoryFeedback(.success, trigger: day)
    }

    @ViewBuilder private func allDays(read: Int) -> some View {
        let preview = 6
        let start = showsAllDays ? 0 : max(0, min(read - 1, plan.days.count - preview))
        let shown = start..<(showsAllDays ? plan.days.count : min(start + preview, plan.days.count))
        heading("All days")
        Card {
            LazyVStack(spacing: 0) {
                ForEach(shown, id: \.self) { day in
                    if day != shown.lowerBound { Divider().overlay(Palette.line) }
                    HStack(alignment: .firstTextBaseline, spacing: 12) {
                        Text("Day \(day + 1)").font(.subheadline).foregroundStyle(Palette.secondaryInk)
                            .frame(minWidth: 62, alignment: .leading)
                        Text(model.translation.title(of: plan.days[day])).foregroundStyle(Palette.ink)
                        Spacer(minLength: 0)
                        if day < read {
                            Image(systemName: "checkmark").fontWeight(.semibold).foregroundStyle(.tint)
                                .accessibilityLabel("Read")
                        }
                    }
                    .padding(.vertical, 12)
                    .frame(minHeight: 50)
                    .accessibilityElement(children: .combine)
                }
            }
            .padding(.horizontal, 18)
        }
        if !showsAllDays {
            Button("Show All \(plan.days.count) Days") { showsAllDays = true }
                .font(.headline)
                .frame(maxWidth: .infinity, minHeight: 48)
        }
    }

    private func heading(_ text: LocalizedStringKey) -> some View {
        Text(text).font(.title3.weight(.semibold)).foregroundStyle(Palette.ink)
            .padding(.top, 10)
            .accessibilityAddTraits(.isHeader)
    }

    private func actionButton(_ title: LocalizedStringKey, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(.headline).foregroundStyle(Palette.onAccent).frame(maxWidth: .infinity, minHeight: 38)
        }
        .buttonStyle(.borderedProminent)
        .buttonBorderShape(.capsule)
    }
}
