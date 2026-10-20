import SwiftUI

/// The three shelves inside one wooden bookcase, so the collection reads as a single object.
/// Books can be dragged from one shelf to another.
struct BookcaseView: View {
    let sections: [ShelfSection]
    let onSelect: (Book, ShelfSection) -> Void
    let onAdd: (ReadingStatus) -> Void
    /// Moves a book to another shelf, returning whether it moved.
    let onMove: (Book.ID, ReadingStatus) -> Bool

    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var targetedShelf: ReadingStatus?
    @State private var moveCount = 0

    var body: some View {
        VStack(spacing: 18) {
            ForEach(Array(sections.enumerated()), id: \.element.id) { index, section in
                ShelfSectionView(
                    section: section,
                    coverWidth: sizeClass == .regular ? 140 : 118,
                    woodSeed: UInt64(index + 1) * 7,
                    isDropTarget: targetedShelf == section.status,
                    onSelect: { onSelect($0, section) },
                    onAdd: { onAdd(section.status) },
                    onMove: { id, status in
                        let moved = onMove(id, status)
                        if moved { moveCount += 1 }
                        return moved
                    },
                    onTargetChange: { isTargeted in
                        if isTargeted {
                            targetedShelf = section.status
                        } else if targetedShelf == section.status {
                            targetedShelf = nil
                        }
                    }
                )
            }
        }
        .padding(.horizontal, 12)
        .padding(.top, 12)
        .padding(.bottom, 14)
        .background(frame)
        .sensoryFeedback(.impact(weight: .medium), trigger: moveCount)
    }

    /// The case itself: plain, unvarnished wood with a darker edge.
    private var frame: some View {
        let shape = RoundedRectangle(cornerRadius: 6, style: .continuous)
        return WoodGrain(base: Theme.shelfFace, grain: Theme.shelfEdge, highlight: Theme.shelfTop, seed: 42, spacing: 3.5)
            .clipShape(shape)
            .overlay(shape.strokeBorder(Theme.shelfEdge, lineWidth: 3))
            .overlay(shape.inset(by: 3).strokeBorder(Theme.shelfTop.opacity(0.35), lineWidth: 1))
            .shadow(color: .black.opacity(0.22), radius: 6, y: 4)
    }
}

/// One shelf in the bookcase: a label on the frame, then covers standing on a plank in front
/// of the dark back boards.
struct ShelfSectionView: View {
    let section: ShelfSection
    let coverWidth: CGFloat
    let woodSeed: UInt64
    let isDropTarget: Bool
    let onSelect: (Book) -> Void
    let onAdd: () -> Void
    let onMove: (Book.ID, ReadingStatus) -> Bool
    let onTargetChange: (Bool) -> Void

    private var compartmentHeight: CGFloat { coverWidth * 1.5 + 30 }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            header

            VStack(spacing: 0) {
                compartment
                ShelfPlank(seed: woodSeed)
                    .padding(.horizontal, -4)
            }
        }
    }

    private var header: some View {
        HStack(spacing: 8) {
            StatusDot(status: section.status)
                .overlay(Circle().strokeBorder(Theme.inkInverse.opacity(0.6), lineWidth: 1))
            Text(section.status.label)
                .font(.headline)
                .foregroundStyle(Theme.inkInverse)
                .shadow(color: .black.opacity(0.35), radius: 0, y: 1)
            Text("\(section.books.count)")
                .font(.subheadline.monospacedDigit())
                .foregroundStyle(Theme.inkInverse.opacity(0.7))
            Spacer(minLength: 0)
            Button(action: onAdd) {
                Image(systemName: "plus")
                    .font(.subheadline.weight(.bold))
            }
            .buttonStyle(WoodenButtonStyle())
            .accessibilityLabel("Add a book to \(section.status.label)")
        }
        .padding(.horizontal, 4)
    }

    /// The recess the books stand in. Books scroll sideways and disappear behind the frame.
    private var compartment: some View {
        ZStack(alignment: .bottom) {
            backPanel

            if section.books.isEmpty {
                emptyShelf
            } else {
                ScrollView(.horizontal) {
                    HStack(alignment: .bottom, spacing: 14) {
                        ForEach(section.books) { book in
                            shelfBook(book)
                        }
                    }
                    .padding(.top, 18)
                }
                .contentMargins(.horizontal, 14, for: .scrollContent)
                .scrollIndicators(.hidden)
            }
        }
        .frame(height: compartmentHeight)
        .clipShape(UnevenRoundedRectangle(topLeadingRadius: 4, topTrailingRadius: 4))
        .overlay {
            if isDropTarget {
                UnevenRoundedRectangle(topLeadingRadius: 4, topTrailingRadius: 4)
                    .strokeBorder(Theme.gold, lineWidth: 3)
                    .background(Theme.gold.opacity(0.12))
                    .allowsHitTesting(false)
            }
        }
        .animation(.easeOut(duration: 0.15), value: isDropTarget)
        .dropDestination(for: String.self) { ids, _ in
            guard let id = ids.first else { return false }
            return onMove(id, section.status)
        } isTargeted: { isTargeted in
            onTargetChange(isTargeted)
        }
    }

    private func shelfBook(_ book: Book) -> some View {
        Button {
            onSelect(book)
        } label: {
            ShelfBook(book: book, width: coverWidth)
        }
        .buttonStyle(LiftOnPressStyle())
        .draggable(book.id) {
            BookCoverView(book: book, width: coverWidth * 0.8)
        }
        .accessibilityLabel("\(book.title) by \(book.author)")
        .accessibilityValue(accessibilityStatus(for: book))
        .accessibilityHint("Opens the book card. Press and hold, then drag to move it to another shelf.")
        .accessibilityActions {
            ForEach(ReadingStatus.allCases.filter { $0 != book.status }) { status in
                Button("Move to \(status.label)") { _ = onMove(book.id, status) }
            }
        }
    }

    /// Vertical boards in shadow, the way the back of a real bookcase is built.
    private var backPanel: some View {
        WoodGrain(base: Theme.bookcaseBack, grain: .black, highlight: Theme.shelfTop, axis: .vertical, seed: woodSeed &+ 3, spacing: 5, boardWidth: 74)
            .overlay(alignment: .top) {
                // The shelf above casts a shadow into the recess.
                LinearGradient(colors: [.black.opacity(0.5), .clear], startPoint: .top, endPoint: .bottom)
                    .frame(height: 24)
            }
            .overlay {
                // Shade the sides so the recess has depth.
                LinearGradient(
                    stops: [
                        .init(color: .black.opacity(0.4), location: 0),
                        .init(color: .clear, location: 0.06),
                        .init(color: .clear, location: 0.94),
                        .init(color: .black.opacity(0.4), location: 1),
                    ],
                    startPoint: .leading,
                    endPoint: .trailing
                )
            }
    }

    private var emptyShelf: some View {
        Button(action: onAdd) {
            VStack(spacing: 8) {
                Image(systemName: "plus.circle")
                    .font(.title2)
                Text(section.status.emptyMessage)
                    .font(.subheadline)
                    .multilineTextAlignment(.center)
            }
            .foregroundStyle(Theme.inkInverse.opacity(0.8))
            .padding(16)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(Theme.inkInverse.opacity(0.35), style: StrokeStyle(lineWidth: 1.5, dash: [6, 5]))
            )
            .padding(14)
        }
        .buttonStyle(.plain)
    }

    private func accessibilityStatus(for book: Book) -> String {
        switch book.status {
        case .currentlyReading: "\(book.progressPercent) percent read"
        case .finished: book.rating.map { "Finished, rated \($0) out of 5" } ?? "Finished"
        case .wantToRead: "\(book.pageCount) pages, waiting to be read"
        }
    }
}

/// A cover on the shelf, with a badge in the colour of the shelf it sits on.
private struct ShelfBook: View {
    let book: Book
    let width: CGFloat

    var body: some View {
        BookCoverView(book: book, width: width, showsProgress: book.status == .currentlyReading)
            .overlay(alignment: .topTrailing) {
                if let badge {
                    Text(badge)
                        .font(.caption.weight(.bold).monospacedDigit())
                        .foregroundStyle(Theme.ink)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(Theme.surface))
                        .overlay(Capsule().strokeBorder(book.status.tone, lineWidth: 1.5))
                        .offset(x: 6, y: -10)
                }
            }
    }

    private var badge: String? {
        switch book.status {
        case .currentlyReading: "\(book.progressPercent)%"
        case .finished: book.rating.map { "★ \($0)" }
        case .wantToRead: nil
        }
    }
}

/// A flat, dark-wood button that suits the bookcase better than glass.
private struct WoodenButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(Theme.inkInverse)
            .frame(width: 32, height: 32)
            .background(Circle().fill(Theme.shelfEdge.opacity(configuration.isPressed ? 1 : 0.8)))
            .overlay(Circle().strokeBorder(.black.opacity(0.25), lineWidth: 1))
            .frame(width: 44, height: 44)
            .contentShape(Circle())
    }
}

/// Books rise off the shelf a little when pressed, as if being pulled out.
private struct LiftOnPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .offset(y: configuration.isPressed ? -8 : 0)
            .animation(.spring(duration: 0.25), value: configuration.isPressed)
    }
}
