import SwiftUI

struct DiagnosticsView: View {
    var body: some View {
        NavigationStack {
            List {
                Section("Sensors") {
                    link("Sensors", "gyroscope") { SensorsView() }
                    link("Compass", "safari") { CompassView() }
                }
                Section("Network") {
                    link("Traffic Statistics", "arrow.up.arrow.down") { TrafficView() }
                    link("Speed Test", "speedometer") { SpeedTestView() }
                }
                Section("Performance") {
                    link("Performance Test", "cpu") { PerformanceTestView() }
                    link("Benchmark Chart", "chart.bar") { BenchmarkChartView() }
                }
                Section("Screen and sound") {
                    link("Floating Bubble", "circle.circle") { BubbleSettingsView() }
                    link("RGB Pickup Lamp", "waveform") { PickupLampView() }
                    link("LED Marquee", "textformat.size") { MarqueeView() }
                    link("Blue-Green Boundary Test", "rectangle.lefthalf.filled") { BlueGreenView() }
                    link("Speaker Clean", "speaker.wave.3") { SpeakerCleanView() }
                }
                Section("Utilities") {
                    link("Regex Test", "text.magnifyingglass") { RegexView() }
                    link("Ruler", "ruler") { RulerView() }
                    link("Pasteboard", "doc.on.clipboard") { PasteboardView() }
                    link("System Fonts", "textformat") { FontsView() }
                }
            }
            .navigationTitle("Diagnostics")
        }
    }

    private func link<Destination: View>(_ title: String,
                                         _ symbol: String,
                                         @ViewBuilder destination: @escaping () -> Destination) -> some View {
        NavigationLink {
            destination()
                .navigationTitle(title)
                .navigationBarTitleDisplayMode(.inline)
        } label: {
            Label(title, systemImage: symbol)
        }
    }
}
