import SwiftUI
import UIKit

/// Soft, slowly rotating glow around the edges of the screen.
struct GlowBorder: View {
    private let colors: [Color] = [.blue, .purple, .pink, .orange, .yellow, .cyan, .blue]

    var body: some View {
        TimelineView(.animation) { context in
            let seconds = context.date.timeIntervalSinceReferenceDate
            let turn = seconds.truncatingRemainder(dividingBy: 6) / 6
            let gradient = AngularGradient(colors: colors,
                                           center: .center,
                                           angle: .degrees(turn * 360))
            ZStack {
                shape.strokeBorder(gradient, lineWidth: 18).blur(radius: 14).opacity(0.7)
                shape.strokeBorder(gradient, lineWidth: 7).blur(radius: 4)
                shape.strokeBorder(gradient, lineWidth: 2)
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
    }

    // iOS has no public corner radius. Phones with a home indicator have round corners.
    private var cornerRadius: CGFloat {
        let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene
        let bottomInset = scene?.windows.first?.safeAreaInsets.bottom ?? 0
        return bottomInset > 0 ? 55 : 0
    }
}
