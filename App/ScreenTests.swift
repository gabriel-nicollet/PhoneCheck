import SwiftUI
import UIKit

/// Runs one full-screen test, then asks for a pass or fail verdict.
struct TestRunner: View {
    let test: ScreenTest
    let onResult: (String?) -> Void
    @State private var judging = false

    var body: some View {
        if judging {
            verdict
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .overlay { GlowBorder() }
        } else {
            running
                .statusBarHidden()
                .persistentSystemOverlays(.hidden)
                .defersSystemGestures(on: .all)
        }
    }

    private var verdict: some View {
            VStack(spacing: 16) {
                Text(test.title).font(.title.bold())
                Text("Did it work properly?")
                Button("Pass") { onResult("pass") }
                    .buttonStyle(.borderedProminent)
                    .tint(.green)
                Button("Fail") { onResult("fail") }
                    .buttonStyle(.borderedProminent)
                    .tint(.red)
                Button("Skip") { onResult(nil) }
            }
            .controlSize(.large)
    }

    @ViewBuilder private var running: some View {
        switch test {
        case .deadPixels: DeadPixelTest { judging = true }
        case .touchGrid: TouchGridTest { judging = true }
        case .multitouch: MultitouchTest { judging = true }
        }
    }
}

struct DeadPixelTest: View {
    let done: () -> Void
    @State private var index = 0

    private let colors: [Color] = [
        Color(.sRGB, red: 1, green: 0, blue: 0),
        Color(.sRGB, red: 0, green: 1, blue: 0),
        Color(.sRGB, red: 0, green: 0, blue: 1),
        Color(.sRGB, red: 1, green: 1, blue: 1),
        Color(.sRGB, red: 0, green: 0, blue: 0),
    ]

    var body: some View {
        colors[index]
            .ignoresSafeArea()
            .contentShape(Rectangle())
            .onTapGesture {
                if index < colors.count - 1 {
                    index += 1
                } else {
                    done()
                }
            }
    }
}

struct TouchGridTest: View {
    let done: () -> Void
    @State private var touched: Set<Int> = []
    @State private var lastTouch = Date.now
    @State private var showFinish = false

    var body: some View {
        GeometryReader { proxy in
            let columns = max(1, Int(proxy.size.width / 44))
            let rows = max(1, Int(proxy.size.height / 44))
            let width = proxy.size.width / CGFloat(columns)
            let height = proxy.size.height / CGFloat(rows)
            let filled = touched

            Canvas { context, _ in
                for row in 0..<rows {
                    for column in 0..<columns {
                        let rect = CGRect(x: CGFloat(column) * width,
                                          y: CGFloat(row) * height,
                                          width: width,
                                          height: height).insetBy(dx: 1, dy: 1)
                        let isFilled = filled.contains(row * columns + column)
                        context.fill(Path(rect),
                                     with: .color(isFilled ? .green : Color(white: 0.2)))
                    }
                }
            }
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onChanged { value in
                lastTouch = .now
                showFinish = false
                let column = Int(value.location.x / width)
                let row = Int(value.location.y / height)
                guard (0..<columns).contains(column), (0..<rows).contains(row) else { return }
                touched.insert(row * columns + column)
                if touched.count == columns * rows { done() }
            })
        }
        .ignoresSafeArea()
        .background(Color.black.ignoresSafeArea())
        .overlay {
            // Appears after 3 seconds without touching, for squares that stay grey.
            if showFinish {
                Button("Finish", action: done)
                    .buttonStyle(.borderedProminent)
            }
        }
        .task(id: lastTouch) {
            try? await Task.sleep(for: .seconds(3))
            if !Task.isCancelled { showFinish = true }
        }
    }
}

struct MultitouchTest: View {
    let done: () -> Void
    @State private var points: [CGPoint] = []
    @State private var best = 0

    var body: some View {
        ZStack {
            TouchSurface { newPoints in
                points = newPoints
                best = max(best, newPoints.count)
            }

            ForEach(points.indices, id: \.self) { index in
                Circle()
                    .stroke(.tint, lineWidth: 4)
                    .frame(width: 90, height: 90)
                    .position(points[index])
                    .allowsHitTesting(false)
            }

            Text("Now: \(points.count)   Best: \(best)")
                .font(.title2.monospacedDigit())
                .allowsHitTesting(false)
        }
        .ignoresSafeArea()
        .overlay(alignment: .bottom) {
            Button("Finish", action: done)
                .buttonStyle(.borderedProminent)
                .padding(.bottom, 40)
        }
    }
}

private struct TouchSurface: UIViewRepresentable {
    let onChange: ([CGPoint]) -> Void

    func makeUIView(context: Context) -> TouchCountingView {
        let view = TouchCountingView()
        view.isMultipleTouchEnabled = true
        view.onChange = onChange
        return view
    }

    func updateUIView(_ view: TouchCountingView, context: Context) {
        view.onChange = onChange
    }
}

private final class TouchCountingView: UIView {
    var onChange: ([CGPoint]) -> Void = { _ in }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) { report(event) }
    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) { report(event) }
    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) { report(event) }
    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) { report(event) }

    private func report(_ event: UIEvent?) {
        let active = (event?.touches(for: self) ?? [])
            .filter { $0.phase != .ended && $0.phase != .cancelled }
        onChange(active.map { $0.location(in: self) })
    }
}
