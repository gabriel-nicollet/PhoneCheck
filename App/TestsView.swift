import SwiftUI

enum ScreenTest: String, CaseIterable, Identifiable {
    case deadPixels, touchGrid, multitouch

    var id: String { rawValue }

    var title: String {
        switch self {
        case .deadPixels: return "Dead pixels"
        case .touchGrid: return "Touch grid"
        case .multitouch: return "Multitouch"
        }
    }

    var instructions: String {
        switch self {
        case .deadPixels: return "Tap through 5 colors and look for dots"
        case .touchGrid: return "Swipe until every square is green"
        case .multitouch: return "Put up to 5 fingers on the screen"
        }
    }
}

struct TestsView: View {
    @AppStorage("result.deadPixels") private var deadPixels = ""
    @AppStorage("result.touchGrid") private var touchGrid = ""
    @AppStorage("result.multitouch") private var multitouch = ""
    @State private var running: ScreenTest?

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(ScreenTest.allCases) { test in
                        Button { running = test } label: { row(test) }
                            .foregroundStyle(.primary)
                    }
                } header: {
                    Text("Screen")
                } footer: {
                    Text("Turn the brightness all the way up first.")
                }

                Button("Reset results", role: .destructive) {
                    deadPixels = ""
                    touchGrid = ""
                    multitouch = ""
                }
            }
            .navigationTitle("Tests")
            .fullScreenCover(item: $running) { test in
                TestRunner(test: test) { result in
                    if let result { save(result, for: test) }
                    running = nil
                }
            }
        }
    }

    private func row(_ test: ScreenTest) -> some View {
        HStack {
            VStack(alignment: .leading) {
                Text(test.title)
                Text(test.instructions)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            switch result(for: test) {
            case "pass":
                Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
            case "fail":
                Image(systemName: "xmark.circle.fill").foregroundStyle(.red)
            default:
                Image(systemName: "circle").foregroundStyle(.secondary)
            }
        }
    }

    private func result(for test: ScreenTest) -> String {
        switch test {
        case .deadPixels: return deadPixels
        case .touchGrid: return touchGrid
        case .multitouch: return multitouch
        }
    }

    private func save(_ result: String, for test: ScreenTest) {
        switch test {
        case .deadPixels: deadPixels = result
        case .touchGrid: touchGrid = result
        case .multitouch: multitouch = result
        }
    }
}
