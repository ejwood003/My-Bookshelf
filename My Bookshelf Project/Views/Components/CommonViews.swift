import SwiftUI

/// The same three dots appear wherever a reading status is named, so the colour becomes
/// readable on its own.
struct StatusDot: View {
    let status: ReadingStatus
    var size: CGFloat = 9

    var body: some View {
        Circle()
            .fill(status.tone)
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

struct Pill: View {
    enum Style {
        case plain, genre, accent, gold
    }

    let text: String
    var style: Style = .plain
    var status: ReadingStatus?

    var body: some View {
        HStack(spacing: 5) {
            if let status {
                StatusDot(status: status, size: 7)
            }
            Text(text)
        }
        .font(.caption.weight(.medium))
        .foregroundStyle(foreground)
        .padding(.horizontal, 10)
        .padding(.vertical, 4)
        .background(Capsule().fill(background))
        .lineLimit(1)
    }

    private var foreground: Color {
        switch style {
        case .plain: Theme.inkSoft
        case .genre: Color(hex: 0x445039)
        case .accent: Theme.accent
        case .gold: Color(hex: 0x8A6220)
        }
    }

    private var background: Color {
        switch style {
        case .plain: Theme.surfaceSunk
        case .genre: Theme.oliveSoft
        case .accent: Theme.accentSoft
        case .gold: Theme.goldSoft
        }
    }
}

/// Lays its children out left to right, wrapping onto a new line when a row is full.
struct FlowLayout: Layout {
    var spacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = arrange(subviews, maxWidth: proposal.width ?? .infinity)
        let width = rows.map(\.width).max() ?? 0
        let height = rows.reduce(0) { $0 + $1.height } + spacing * CGFloat(max(rows.count - 1, 0))
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in arrange(subviews, maxWidth: bounds.width) {
            var x = bounds.minX
            for index in row.indices {
                let size = subviews[index].sizeThatFits(.unspecified)
                subviews[index].place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
                x += size.width + spacing
            }
            y += row.height + spacing
        }
    }

    private struct Row {
        var indices: [Int] = []
        var width: CGFloat = 0
        var height: CGFloat = 0
    }

    private func arrange(_ subviews: Subviews, maxWidth: CGFloat) -> [Row] {
        var rows: [Row] = []
        var current = Row()

        for index in subviews.indices {
            let size = subviews[index].sizeThatFits(.unspecified)
            let proposedWidth = current.indices.isEmpty ? size.width : current.width + spacing + size.width
            if proposedWidth > maxWidth && !current.indices.isEmpty {
                rows.append(current)
                current = Row()
            }
            current.width = current.indices.isEmpty ? size.width : current.width + spacing + size.width
            current.height = max(current.height, size.height)
            current.indices.append(index)
        }
        if !current.indices.isEmpty {
            rows.append(current)
        }
        return rows
    }
}

/// A rounded progress bar. Kept visually distinct from sliders: it is a readout, not a control.
struct ProgressBar: View {
    let value: Double
    var tint: Color = Theme.accent
    var height: CGFloat = 10

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.surfaceSunk)
                Capsule()
                    .fill(tint)
                    .frame(width: max(geometry.size.width * min(max(value, 0), 1), value > 0 ? height : 0))
            }
        }
        .frame(height: height)
        .animation(.spring(duration: 0.5), value: value)
        .accessibilityElement()
        .accessibilityValue("\(Int((value * 100).rounded())) percent")
    }
}

/// The yearly goal as a ring that fills as books are finished.
struct GoalRing: View {
    let progress: GoalProgress
    var lineWidth: CGFloat = 12

    var body: some View {
        ZStack {
            Circle()
                .stroke(Theme.surfaceSunk, lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: progress.fraction)
                .stroke(ReadingStatus.finished.tone, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.spring(duration: 0.8), value: progress.fraction)
            VStack(spacing: 0) {
                Text("\(progress.booksFinished)")
                    .font(.system(size: 38, weight: .semibold, design: .serif))
                    .foregroundStyle(Theme.ink)
                    .contentTransition(.numericText())
                Text("of \(progress.targetBooks)")
                    .font(.subheadline)
                    .foregroundStyle(Theme.inkFaint)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(progress.booksFinished) of \(progress.targetBooks) books, \(progress.percentComplete)% of your goal")
    }
}

/// Shows a rating, and lets the reader change it when `onRate` is supplied.
struct StarRatingView: View {
    let rating: Int
    var size: CGFloat = 16
    var onRate: ((Int) -> Void)?

    var body: some View {
        HStack(spacing: size * 0.2) {
            ForEach(1...5, id: \.self) { value in
                let star = Image(systemName: value <= rating ? "star.fill" : "star")
                    .font(.system(size: size))
                    .foregroundStyle(value <= rating ? Theme.gold : Theme.lineStrong)

                if let onRate {
                    Button {
                        onRate(value)
                    } label: {
                        star.padding(4).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(value) star\(value == 1 ? "" : "s")")
                    .accessibilityAddTraits(value == rating ? .isSelected : [])
                } else {
                    star
                }
            }
        }
        .accessibilityElement(children: onRate == nil ? .ignore : .contain)
        .accessibilityLabel(onRate == nil ? "Rated \(rating) of 5" : "Rating")
        .sensoryFeedback(.selection, trigger: rating)
    }
}

/// The wooden plank books stand on.
struct ShelfPlank: View {
    var seed: UInt64 = 1

    var body: some View {
        VStack(spacing: 0) {
            WoodGrain(base: Theme.shelfTop, grain: Theme.shelfEdge, seed: seed &+ 100, spacing: 2)
                .frame(height: 4)
            WoodGrain(base: Theme.shelfFace, grain: Theme.shelfEdge, seed: seed, spacing: 2.5)
                .frame(height: 12)
            Theme.shelfEdge.frame(height: 3)
        }
        .clipShape(RoundedRectangle(cornerRadius: 1.5))
        .shadow(color: .black.opacity(0.3), radius: 2, y: 2)
        .accessibilityHidden(true)
    }
}

/// A progress bar the reader can drag: it fills like `ProgressBar`, with a thumb to grab.
struct ProgressSlider: View {
    @Binding var value: Int
    let total: Int
    var tint: Color = Theme.accent

    @State private var isDragging = false

    private let thumbSize: CGFloat = 28
    private let trackHeight: CGFloat = 12

    private var fraction: CGFloat {
        total > 0 ? CGFloat(min(max(value, 0), total)) / CGFloat(total) : 0
    }

    var body: some View {
        GeometryReader { geometry in
            let travel = max(geometry.size.width - thumbSize, 1)
            let thumbCenter = thumbSize / 2 + travel * fraction

            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Theme.surfaceSunk)
                    .frame(height: trackHeight)
                Capsule()
                    .fill(tint)
                    .frame(width: value > 0 ? max(thumbCenter, trackHeight) : 0, height: trackHeight)
                Circle()
                    .fill(Theme.surface)
                    .overlay(Circle().strokeBorder(tint, lineWidth: 3))
                    .shadow(color: Theme.ink.opacity(0.25), radius: 3, y: 2)
                    .frame(width: thumbSize, height: thumbSize)
                    .scaleEffect(isDragging ? 1.15 : 1)
                    .offset(x: thumbCenter - thumbSize / 2)
            }
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { drag in
                        isDragging = true
                        let position = min(max((drag.location.x - thumbSize / 2) / travel, 0), 1)
                        value = Int((position * CGFloat(total)).rounded())
                    }
                    .onEnded { _ in isDragging = false }
            )
        }
        .frame(height: thumbSize + 8)
        .animation(isDragging ? nil : .spring(duration: 0.4), value: value)
        .animation(.spring(duration: 0.2), value: isDragging)
        .accessibilityElement()
        .accessibilityValue("Page \(value) of \(total)")
        .accessibilityAdjustableAction { direction in
            let step = max(total / 100, 1)
            switch direction {
            case .increment: value = min(value + step, total)
            case .decrement: value = max(value - step, 0)
            @unknown default: break
            }
        }
    }
}
