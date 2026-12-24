import BibleKit
import SwiftUI

@main
struct BibleApp: App {
    @State private var model = AppModel()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
                #if DEBUG
                // Lets UI tests see the dark colors: -dark YES
                .preferredColorScheme(UserDefaults.standard.bool(forKey: "dark") ? .dark : nil)
                #endif
        }
    }
}

struct RootView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        TabView {
            Tab("Today", systemImage: "sun.max.fill") { TodayTab() }
            Tab("Plans", systemImage: "checkmark.square.fill") { PlansTab() }
            Tab("Bible", systemImage: "book.fill") { BibleTab() }
            Tab(role: .search) { SearchTab() }
        }
        .onChange(of: scenePhase) {
            if scenePhase == .active { model.refreshDate() }
        }
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged).receive(on: RunLoop.main)) { _ in
            model.refreshDate()
        }
        .alert("Your changes couldn’t be saved", isPresented: Bindable(model).showsSaveError) {
        } message: {
            Text("Check that your iPhone has free storage, then try again.")
        }
    }
}
