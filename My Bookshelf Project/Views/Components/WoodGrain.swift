import SwiftUI

/// Matte, unvarnished wood drawn in code: a flat base, grain lines that drift together the way
/// real grain does, and a few wider growth bands. Seeded, so a surface keeps its grain on
/// every redraw.
struct WoodGrain: View {
    var base: Color
    var grain: Color
    var highlight: Color = .white
    var axis: Axis = .horizontal
    var seed: UInt64 = 1
    /// Average gap between grain lines, in points.
    var spacing: CGFloat = 4
    /// Draws seams between boards of this width, for panels built from several planks.
    var boardWidth: CGFloat?

    var body: some View {
        Canvas { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(base))
            Self.drawGrain(in: &context, size: size, style: self)
            if let boardWidth {
                Self.drawSeams(in: &context, size: size, axis: axis, boardWidth: boardWidth)
            }
        }
        .accessibilityHidden(true)
    }

    private static func drawGrain(in context: inout GraphicsContext, size: CGSize, style: WoodGrain) {
        var random = SeededRandom(seed: style.seed)
        let length = style.axis == .horizontal ? size.width : size.height
        let breadth = style.axis == .horizontal ? size.height : size.width

        func point(along: CGFloat, across: CGFloat) -> CGPoint {
            style.axis == .horizontal ? CGPoint(x: along, y: across) : CGPoint(x: across, y: along)
        }

        // One slow wave shared by every line keeps the grain flowing as a whole.
        let flowAmplitude = CGFloat.random(in: 1.5...4, using: &random)
        let flowWavelength = CGFloat.random(in: 220...420, using: &random)
        let flowPhase = CGFloat.random(in: 0...(2 * .pi), using: &random)

        func grainLine(at across: CGFloat, wobble: CGFloat, wavelength: CGFloat, phase: CGFloat) -> Path {
            var path = Path()
            var along: CGFloat = -4
            while along <= length + 4 {
                let flow = flowAmplitude * sin(along / flowWavelength * 2 * .pi + flowPhase)
                let own = wobble * sin(along / wavelength * 2 * .pi + phase)
                let target = point(along: along, across: across + flow + own)
                if along < -3 { path.move(to: target) } else { path.addLine(to: target) }
                along += 5
            }
            return path
        }

        // Growth bands: wide, faint stripes underneath the fine grain.
        for _ in 0..<max(Int(breadth / 26), 2) {
            let across = CGFloat.random(in: 0...breadth, using: &random)
            let band = grainLine(
                at: across,
                wobble: CGFloat.random(in: 0.5...2, using: &random),
                wavelength: CGFloat.random(in: 120...260, using: &random),
                phase: CGFloat.random(in: 0...(2 * .pi), using: &random)
            )
            let darker = Bool.random(using: &random)
            context.stroke(
                band,
                with: .color((darker ? style.grain : style.highlight).opacity(darker ? 0.14 : 0.05)),
                lineWidth: CGFloat.random(in: 5...14, using: &random)
            )
        }

        // Fine grain.
        var across = CGFloat.random(in: 0...style.spacing, using: &random)
        while across < breadth {
            let line = grainLine(
                at: across,
                wobble: CGFloat.random(in: 0.2...1.6, using: &random),
                wavelength: CGFloat.random(in: 50...160, using: &random),
                phase: CGFloat.random(in: 0...(2 * .pi), using: &random)
            )
            let isLight = Double.random(in: 0...1, using: &random) < 0.18
            context.stroke(
                line,
                with: .color(isLight
                    ? style.highlight.opacity(Double.random(in: 0.04...0.09, using: &random))
                    : style.grain.opacity(Double.random(in: 0.12...0.38, using: &random))),
                lineWidth: CGFloat.random(in: 0.4...1.3, using: &random)
            )
            across += CGFloat.random(in: (style.spacing * 0.4)...(style.spacing * 1.7), using: &random)
        }
    }

    private static func drawSeams(in context: inout GraphicsContext, size: CGSize, axis: Axis, boardWidth: CGFloat) {
        let breadth = axis == .horizontal ? size.height : size.width
        var across = boardWidth
        while across < breadth {
            var seam = Path()
            var lip = Path()
            if axis == .horizontal {
                seam.addRect(CGRect(x: 0, y: across - 1, width: size.width, height: 1.5))
                lip.addRect(CGRect(x: 0, y: across + 0.5, width: size.width, height: 1))
            } else {
                seam.addRect(CGRect(x: across - 1, y: 0, width: 1.5, height: size.height))
                lip.addRect(CGRect(x: across + 0.5, y: 0, width: 1, height: size.height))
            }
            context.fill(seam, with: .color(.black.opacity(0.45)))
            context.fill(lip, with: .color(.white.opacity(0.04)))
            across += boardWidth
        }
    }
}

#Preview {
    VStack(spacing: 0) {
        WoodGrain(base: Theme.shelfFace, grain: Theme.shelfEdge, seed: 3)
        WoodGrain(base: Theme.bookcaseBack, grain: .black, axis: .vertical, seed: 9, spacing: 6, boardWidth: 70)
    }
}
