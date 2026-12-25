import SwiftUI
import UIKit

struct FloatingBubble: View {
    @State private var stats = SystemStats()
    @State private var position = CGSize.zero
    @GestureState private var drag = CGSize.zero

    var body: some View {
        VStack(spacing: 2) {
            Text("CPU \(percent(stats.cpuUsage))")
            Text("Bat \(percent(stats.batteryLevel < 0 ? nil : Double(stats.batteryLevel)))")
        }
        .font(.caption2.bold().monospacedDigit())
        .frame(width: 76, height: 76)
        .background(.ultraThinMaterial, in: Circle())
        .overlay { Circle().stroke(stats.thermal.color, lineWidth: 3) }
        .contentShape(Circle())
        .offset(x: position.width + drag.width, y: position.height + drag.height)
        .gesture(
            DragGesture(coordinateSpace: .global)
                .updating($drag) { value, state, _ in state = value.translation }
                .onEnded { value in
                    position.width += value.translation.width
                    position.height += value.translation.height
                }
        )
        .padding(.trailing, 12)
        .padding(.top, 60)
        .task {
            while !Task.isCancelled {
                stats.refresh()
                try? await Task.sleep(for: .seconds(1))
            }
        }
    }

    private func percent(_ value: Double?) -> String {
        value.map { "\(Int($0 * 100))%" } ?? "–"
    }
}

struct BubbleSettingsView: View {
    @AppStorage("bubble.enabled") private var showBubble = false

    var body: some View {
        List {
            Section {
                Toggle("Show floating bubble", isOn: $showBubble)
            } footer: {
                Text("Shows CPU and battery, with a ring in the thermal color. Drag it around. iOS only allows it inside this app.")
            }
        }
    }
}

struct MarqueeView: View {
    @AppStorage("marquee.text") private var text = "Hello!"
    @State private var color = Color.green
    @State private var speed = 200.0
    @State private var showing = false

    var body: some View {
        Form {
            TextField("Message", text: $text)
            ColorPicker("Color", selection: $color, supportsOpacity: false)
            VStack(alignment: .leading) {
                Text("Speed")
                Slider(value: $speed, in: 60...500)
            }
            Button("Start") { showing = true }
                .disabled(text.isEmpty)
        }
        .fullScreenCover(isPresented: $showing) {
            MarqueeScreen(text: text, color: color, speed: speed)
        }
    }
}

/// Scrolls text sideways: hold the phone in landscape. Tap to close.
private struct MarqueeScreen: View {
    let text: String
    let color: Color
    let speed: Double

    @Environment(\.dismiss) private var dismiss
    @State private var textWidth: CGFloat = 0
    @State private var start = Date.now

    var body: some View {
        GeometryReader { proxy in
            let long = proxy.size.height
            let short = proxy.size.width

            TimelineView(.animation) { context in
                let distance = long + textWidth
                let travelled = CGFloat(context.date.timeIntervalSince(start) * speed)
                let x = distance / 2 - travelled.truncatingRemainder(dividingBy: max(distance, 1))

                label(size: short * 0.6)
                    .offset(x: x)
                    .frame(width: long, height: short)
                    .rotationEffect(.degrees(90))
                    .frame(width: short, height: long)
            }
        }
        .background(Color.black)
        .ignoresSafeArea()
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)
        .contentShape(Rectangle())
        .onTapGesture { dismiss() }
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
    }

    private func label(size: CGFloat) -> some View {
        Text(text)
            .font(.system(size: size, weight: .black))
            .foregroundStyle(color)
            .lineLimit(1)
            .fixedSize()
            .background {
                GeometryReader { geometry in
                    Color.clear.onAppear { textWidth = geometry.size.width }
                }
            }
    }
}

struct BlueGreenView: View {
    @State private var showing = false

    var body: some View {
        List {
            Section {
                Button("Start") { showing = true }
            } footer: {
                Text("A smooth blue to green gradient, then the same in 32 steps. Look for uneven colors, stripes in the smooth one or steps that blend together. Tap to continue.")
            }
        }
        .fullScreenCover(isPresented: $showing) { BlueGreenScreen() }
    }
}

private struct BlueGreenScreen: View {
    @Environment(\.dismiss) private var dismiss
    @State private var stepped = false

    private let steps = 32

    var body: some View {
        content
            .ignoresSafeArea()
            .statusBarHidden()
            .persistentSystemOverlays(.hidden)
            .contentShape(Rectangle())
            .onTapGesture {
                if stepped { dismiss() } else { stepped = true }
            }
    }

    @ViewBuilder private var content: some View {
        if stepped {
            VStack(spacing: 0) {
                ForEach(0..<steps, id: \.self) { index in
                    color(Double(index) / Double(steps - 1))
                }
            }
        } else {
            LinearGradient(colors: [color(0), color(1)], startPoint: .top, endPoint: .bottom)
        }
    }

    private func color(_ mix: Double) -> Color {
        Color(.sRGB, red: 0, green: mix, blue: 1 - mix)
    }
}
