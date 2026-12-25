import SwiftUI
import UIKit

struct RegexView: View {
    @State private var pattern = "[0-9]+"
    @State private var sample = "Order 42 shipped on day 7."

    var body: some View {
        let outcome = evaluate()
        Form {
            Section("Pattern") {
                TextField("Regular expression", text: $pattern)
                    .font(.body.monospaced())
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
            }
            Section("Text") {
                TextEditor(text: $sample)
                    .frame(minHeight: 100)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
            }
            Section(outcome.summary) {
                Text(outcome.text)
            }
        }
    }

    private func evaluate() -> (text: AttributedString, summary: String) {
        var styled = AttributedString(sample)
        guard !pattern.isEmpty else { return (styled, "No pattern") }
        guard let regex = try? NSRegularExpression(pattern: pattern) else {
            return (styled, "Invalid pattern")
        }
        let matches = regex.matches(in: sample, range: NSRange(sample.startIndex..., in: sample))
        for match in matches {
            if let range = Range<AttributedString.Index>(match.range, in: styled) {
                styled[range].backgroundColor = Color.yellow.opacity(0.5)
            }
        }
        return (styled, "Matches: \(matches.count)")
    }
}

struct RulerView: View {
    // Default fits most iPhones (about 153 points per inch); calibrate for accuracy.
    @AppStorage("ruler.pointsPerMM") private var pointsPerMM = 6.04
    @State private var calibrating = false

    var body: some View {
        VStack {
            Picker("Mode", selection: $calibrating) {
                Text("Measure").tag(false)
                Text("Calibrate").tag(true)
            }
            .pickerStyle(.segmented)
            .padding(.horizontal)

            if calibrating {
                calibration
            } else {
                scale
            }
        }
        .toolbar(.hidden, for: .tabBar)
    }

    private var calibration: some View {
        VStack(spacing: 24) {
            Spacer()
            RoundedRectangle(cornerRadius: 3 * pointsPerMM)
                .stroke(.tint, lineWidth: 2)
                .frame(width: 53.98 * pointsPerMM, height: 160)
            Text("Put a bank card upright on the screen and move the slider until the box is exactly as wide as the card.")
                .multilineTextAlignment(.center)
            Slider(value: $pointsPerMM, in: 5.4...7.0)
            Spacer()
        }
        .padding()
    }

    private var scale: some View {
        let spacing = CGFloat(pointsPerMM)
        return Canvas { context, size in
            var millimeter = 0
            while CGFloat(millimeter) * spacing < size.height {
                let y = CGFloat(millimeter) * spacing + 1
                let length: CGFloat = millimeter % 10 == 0 ? 44 : (millimeter % 5 == 0 ? 30 : 18)
                var line = Path()
                line.move(to: CGPoint(x: 0, y: y))
                line.addLine(to: CGPoint(x: length, y: y))
                context.stroke(line, with: .color(.primary), lineWidth: 1)
                if millimeter % 10 == 0 {
                    context.draw(Text("\(millimeter / 10) cm").font(.footnote),
                                 at: CGPoint(x: 52, y: y + 6),
                                 anchor: .leading)
                }
                millimeter += 1
            }
        }
    }
}

struct PasteboardView: View {
    @State private var pasted = ""
    @State private var draft = ""

    var body: some View {
        Form {
            Section("Read") {
                PasteButton(payloadType: String.self) { strings in
                    pasted = strings.first ?? ""
                }
                if !pasted.isEmpty {
                    Text(pasted).textSelection(.enabled)
                    LabeledContent("Characters", value: "\(pasted.count)")
                }
            }
            Section("Write") {
                TextField("Text to copy", text: $draft)
                Button("Copy") { UIPasteboard.general.string = draft }
                    .disabled(draft.isEmpty)
                Button("Clear clipboard", role: .destructive) {
                    UIPasteboard.general.items = []
                    pasted = ""
                }
            }
        }
    }
}

struct FontsView: View {
    @State private var search = ""
    private let families = UIFont.familyNames.sorted()

    var body: some View {
        List(visible, id: \.self) { family in
            NavigationLink {
                FontFamilyView(family: family)
            } label: {
                Text(family).font(.custom(family, size: 18))
            }
        }
        .searchable(text: $search)
    }

    private var visible: [String] {
        search.isEmpty ? families : families.filter { $0.localizedCaseInsensitiveContains(search) }
    }
}

private struct FontFamilyView: View {
    let family: String
    @State private var sample = "The quick brown fox 0123456789"

    var body: some View {
        List {
            TextField("Preview text", text: $sample)
            ForEach(UIFont.fontNames(forFamilyName: family), id: \.self) { name in
                VStack(alignment: .leading, spacing: 6) {
                    Text(sample).font(.custom(name, size: 22))
                    Text(name)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                }
            }
        }
        .navigationTitle(family)
    }
}
