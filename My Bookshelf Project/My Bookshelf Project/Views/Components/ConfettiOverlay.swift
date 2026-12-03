import SwiftUI

/// A burst of confetti in the shelf's colours, fired whenever `trigger` changes.
struct ConfettiOverlay: View {
    let trigger: Int
    @State private var burst: ConfettiBurst?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(paused: burst == nil)) { timeline in
            Canvas { context, size in
                guard let burst else { return }
                burst.draw(in: &context, size: size, elapsed: timeline.date.timeIntervalSince(burst.start))
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onChange(of: trigger) {
            guard !reduceMotion else { return }
            let newBurst = ConfettiBurst()
            burst = newBurst
            Task {
                try? await Task.sleep(for: .seconds(ConfettiBurst.duration))
                if burst?.id == newBurst.id {
                    burst = nil
                }
            }
        }
    }
}

private struct ConfettiBurst {
    static let duration: TimeInterval = 2.6
    private static let gravity = 980.0
    private static let colors: [Color] = [
        Theme.accent, Theme.gold, Theme.olive,
        CoverPalette.teal.lightTone, CoverPalette.plum.lightTone, CoverPalette.indigo.lightTone,
    ]

    private struct Piece {
        let startX: Double
        let velocity: CGVector
        let spin: Double
        let size: CGSize
        let color: Color
    }

    let id = UUID()
    let start = Date.now
    private let pieces: [Piece] = (0..<90).map { _ in
        Piece(
            startX: .random(in: 0.25...0.75),
            velocity: CGVector(dx: .random(in: -260...260), dy: .random(in: -900 ... -450)),
            spin: .random(in: -9...9),
            size: CGSize(width: .random(in: 6...10), height: .random(in: 10...16)),
            color: colors.randomElement() ?? Theme.accent
        )
    }

    func draw(in context: inout GraphicsContext, size: CGSize, elapsed: TimeInterval) {
        guard elapsed < Self.duration else { return }
        let fade = 1 - max(elapsed - Self.duration * 0.6, 0) / (Self.duration * 0.4)

        for piece in pieces {
            let x = piece.startX * size.width + piece.velocity.dx * elapsed
            let y = size.height * 0.62 + piece.velocity.dy * elapsed + 0.5 * Self.gravity * elapsed * elapsed

            var pieceContext = context
            pieceContext.opacity = fade
            pieceContext.translateBy(x: x, y: y)
            pieceContext.rotate(by: .radians(piece.spin * elapsed))
            // Squashing one axis over time makes each piece look like it's tumbling.
            pieceContext.scaleBy(x: cos(piece.spin * elapsed * 1.7), y: 1)
            let rect = CGRect(
                x: -piece.size.width / 2,
                y: -piece.size.height / 2,
                width: piece.size.width,
                height: piece.size.height
            )
            pieceContext.fill(Path(roundedRect: rect, cornerRadius: 2), with: .color(piece.color))
        }
    }
}
