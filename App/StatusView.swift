import SwiftUI

struct StatusView: View {
    @State private var stats = SystemStats()

    var body: some View {
        NavigationStack {
            List {
                thermalSection
                tilesSection
                usageSection
                stateSection
                deviceSection
            }
            .navigationTitle("Status")
            .task {
                while !Task.isCancelled {
                    stats.refresh()
                    try? await Task.sleep(for: .seconds(1))
                }
            }
        }
    }

    private var thermalSection: some View {
        Section {
            VStack(spacing: 8) {
                Image(systemName: stats.thermal.symbol)
                    .font(.system(size: 56))
                    .foregroundStyle(stats.thermal.color)
                Text(stats.thermal.label)
                    .font(.largeTitle.bold())
                Text(stats.thermal.hint)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical)
        }
    }

    private var tilesSection: some View {
        Section {
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 20) {
                tile("Battery", value: batteryLevel.map(percent) ?? "–", symbol: "battery.100")
                tile("Brightness", value: percent(stats.brightness), symbol: "sun.max")
                tile("CPU", value: stats.cpuUsage.map(percent) ?? "–", symbol: "cpu")
                tile("RAM", value: memoryFraction.map(percent) ?? "–", symbol: "memorychip")
            }
            .padding(.vertical, 8)
        }
    }

    private var usageSection: some View {
        Section {
            LabeledContent("RAM used", value: memoryText)
            LabeledContent("Storage", value: storageText)
        }
    }

    private var stateSection: some View {
        Section {
            LabeledContent("Charging", value: chargingText)
            LabeledContent("Low Power Mode", value: stats.lowPowerMode ? "On" : "Off")
            LabeledContent("Network", value: stats.network)
            LabeledContent("Awake since restart", value: awakeText)
        }
    }

    private var deviceSection: some View {
        Section("Device") {
            LabeledContent("Model", value: stats.modelIdentifier)
            LabeledContent("iOS", value: stats.systemVersion)
            LabeledContent("Resolution", value: stats.resolution)
            LabeledContent("Max refresh rate", value: "\(stats.maxRefreshRate) Hz")
            LabeledContent("CPU cores", value: "\(stats.cores)")
        }
    }

    private func tile(_ title: String, value: String, symbol: String) -> some View {
        VStack(spacing: 4) {
            Label(title, systemImage: symbol)
                .font(.footnote)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.title.bold().monospacedDigit())
        }
        .frame(maxWidth: .infinity)
    }

    private var batteryLevel: Double? {
        stats.batteryLevel < 0 ? nil : Double(stats.batteryLevel)
    }

    private var memoryFraction: Double? {
        stats.memoryUsed.map { Double($0) / Double(stats.memoryTotal) }
    }

    private var memoryText: String {
        guard let used = stats.memoryUsed else { return "–" }
        return "\(memory(used)) of \(memory(stats.memoryTotal))"
    }

    private var storageText: String {
        guard let free = stats.storageFree, let total = stats.storageTotal else { return "–" }
        return "\(free.formatted(.byteCount(style: .file))) free of \(total.formatted(.byteCount(style: .file)))"
    }

    private var chargingText: String {
        switch stats.batteryState {
        case .charging: return "Charging"
        case .full: return "Full"
        case .unplugged: return "On battery"
        default: return "Unknown"
        }
    }

    private var awakeText: String {
        let minutes = Int(stats.awakeTime) / 60
        return "\(minutes / 1440) d \(minutes / 60 % 24) h \(minutes % 60) min"
    }

    private func percent(_ value: Double) -> String {
        value.formatted(.percent.precision(.fractionLength(0)))
    }

    private func memory(_ bytes: UInt64) -> String {
        Int64(bytes).formatted(.byteCount(style: .memory))
    }
}
