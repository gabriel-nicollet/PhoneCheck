import SwiftUI

struct StatusView: View {
    @State private var stats = SystemStats()

    var body: some View {
        NavigationStack {
            List {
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

                Section {
                    cpuRow
                    memoryRow
                    batteryRow
                    storageRow
                }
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

    private var cpuRow: some View {
        meter("CPU",
              text: stats.cpuUsage.map(percent) ?? "…",
              value: stats.cpuUsage)
    }

    private var memoryRow: some View {
        let used = stats.memoryUsed
        let total = stats.memoryTotal
        return meter("RAM",
                     text: used.map { "\(memory($0)) of \(memory(total))" } ?? "…",
                     value: used.map { Double($0) / Double(total) })
    }

    private var batteryRow: some View {
        let level = stats.batteryLevel < 0 ? nil : Double(stats.batteryLevel)
        let state: String
        switch stats.batteryState {
        case .charging: state = ", charging"
        case .full: state = ", full"
        default: state = ""
        }
        return meter("Battery",
                     text: level.map { percent($0) + state } ?? "Unavailable",
                     value: level)
    }

    private var storageRow: some View {
        var text = "…"
        var value: Double?
        if let free = stats.storageFree, let total = stats.storageTotal, total > 0 {
            text = "\(free.formatted(.byteCount(style: .file))) free"
            value = 1 - Double(free) / Double(total)
        }
        return meter("Storage", text: text, value: value)
    }

    private func meter(_ title: String, text: String, value: Double?) -> some View {
        VStack(spacing: 6) {
            LabeledContent(title, value: text)
            ProgressView(value: min(max(value ?? 0, 0), 1))
        }
    }

    private func percent(_ value: Double) -> String {
        value.formatted(.percent.precision(.fractionLength(0)))
    }

    private func memory(_ bytes: UInt64) -> String {
        Int64(bytes).formatted(.byteCount(style: .memory))
    }
}
