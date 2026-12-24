import SwiftUI
import WidgetKit

@main
struct PhoneCheckApp: App {
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            TabView {
                StatusView()
                    .tabItem { Label("Status", systemImage: "gauge.medium") }
                TestsView()
                    .tabItem { Label("Tests", systemImage: "checklist") }
            }
        }
        .onChange(of: scenePhase) {
            // Refresh the widget whenever the app is opened or left.
            WidgetCenter.shared.reloadAllTimelines()
        }
    }
}
