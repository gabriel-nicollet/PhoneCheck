import SwiftUI
import WidgetKit

struct ThermalEntry: TimelineEntry {
    let date: Date
    let state: ProcessInfo.ThermalState
}

struct ThermalProvider: TimelineProvider {
    private var current: ThermalEntry {
        ThermalEntry(date: .now, state: ProcessInfo.processInfo.thermalState)
    }

    func placeholder(in context: Context) -> ThermalEntry {
        ThermalEntry(date: .now, state: .nominal)
    }

    func getSnapshot(in context: Context, completion: @escaping (ThermalEntry) -> Void) {
        completion(current)
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<ThermalEntry>) -> Void) {
        // A request only: iOS decides when the widget really refreshes.
        let next = Date.now.addingTimeInterval(15 * 60)
        completion(Timeline(entries: [current], policy: .after(next)))
    }
}

struct ThermalWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: ThermalEntry

    var body: some View {
        content
            .containerBackground(.fill.tertiary, for: .widget)
    }

    @ViewBuilder private var content: some View {
        switch family {
        case .accessoryCircular:
            VStack {
                Image(systemName: entry.state.symbol)
                Text(entry.state.label)
                    .font(.caption2)
                    .minimumScaleFactor(0.6)
            }
        case .accessoryRectangular:
            VStack(alignment: .leading) {
                Label(entry.state.label, systemImage: entry.state.symbol)
                    .font(.headline)
                Text("Updated \(entry.date, style: .time)")
                    .font(.caption)
            }
        default:
            VStack(spacing: 6) {
                Image(systemName: entry.state.symbol)
                    .font(.largeTitle)
                    .foregroundStyle(entry.state.color)
                Text(entry.state.label)
                    .font(.title2.bold())
                Text("Updated \(entry.date, style: .time)")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

@main
struct ThermalWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "ThermalWidget", provider: ThermalProvider()) { entry in
            ThermalWidgetView(entry: entry)
        }
        .configurationDisplayName("Thermal state")
        .description("Shows how hot your iPhone is running.")
        .supportedFamilies([.systemSmall, .accessoryCircular, .accessoryRectangular])
    }
}
