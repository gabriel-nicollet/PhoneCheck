import SwiftUI
import WidgetKit

@main
struct PhoneCheckApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("bubble.enabled") private var showBubble = false

    var body: some Scene {
        WindowGroup {
            TabView {
                StatusView()
                    .tabItem { Label("Status", systemImage: "gauge.medium") }
                TestsView()
                    .tabItem { Label("Tests", systemImage: "checklist") }
                DiagnosticsView()
                    .tabItem { Label("Diagnostics", systemImage: "stethoscope") }
            }
            .overlay(alignment: .topTrailing) {
                if showBubble { FloatingBubble() }
            }
        }
        .onChange(of: scenePhase) {
            // Refresh the widget whenever the app is opened or left.
            WidgetCenter.shared.reloadAllTimelines()
        }
    }
}
