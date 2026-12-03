import SwiftUI

/// The shelves inside one wooden bookcase, so the collection reads as a single object.
/// Books can be dragged from one Queue shelf to another, and into a new order on any shelf,
/// Queue or Collection.
struct BookcaseView: View {
    let sections: [ShelfSection]
    let viewModel: MyBooksViewModel

    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var targetedShelf: ShelfSection.Kind?
    @State private var moveCount = 0

    var body: some View {
        VStack(spacing: 18) {
            ForEach(Array(sections.enumerated()), id: \.element.id) { index, section in
                ShelfSectionView(
                    section: section,
                    viewModel: viewModel,
                    coverWidth: sizeClass == .regular ? 140 : 118,
                    woodSeed: UInt64(index + 1) * 7,
                    isDropTarget: targetedShelf == section.kind,
                    onReorderQueue: { id, target, status in
                        let placed = withAnimation(.spring(duration: 0.4)) {
                            viewModel.reorder(id, before: target, inQueue: status)
                        }
                        if placed { moveCount += 1 }
                        return placed
                    },
                    onReorder: { id, target, shelfID in
                        withAnimation(.spring(duration: 0.35)) {
                            viewModel.reorder(id, before: target, in: shelfID)
                        }
                        moveCount += 1
                    },
                    onTargetChange: { isTargeted in
                        if isTargeted {
                            targetedShelf = section.kind
                        } else if targetedShelf == section.kind {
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
    let viewModel: MyBooksViewModel
    let coverWidth: CGFloat
    let woodSeed: UInt64
    let isDropTarget: Bool
    /// Puts a dragged book before another on a Queue shelf, or last when the target is nil. A book
    /// from another shelf is moved here first. Returns whether it was placed.
    let onReorderQueue: (Book.ID, Book.ID?, ReadingStatus) -> Bool
    /// Puts a dragged book before another on a Collection shelf, or last when the target is nil.
    let onReorder: (Book.ID, Book.ID?, CollectionShelf.ID) -> Void
    let onTargetChange: (Bool) -> Void

    /// The book a drag is currently hovering over, so a gold bar can show where it will land.
    @State private var reorderTarget: Book.ID?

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
            if let status = section.status {
                StatusDot(status: status)
                    .overlay(Circle().strokeBorder(Theme.inkInverse.opacity(0.6), lineWidth: 1))
            } else {
                Image(systemName: "bookmark.fill")
                    .font(.subheadline)
                    .foregroundStyle(Theme.gold)
            }
            Text(section.title)
                .font(.headline)
                .lineLimit(1)
                .foregroundStyle(Theme.inkInverse)
                .shadow(color: .black.opacity(0.35), radius: 0, y: 1)
            Text("\(section.books.count)")
                .font(.subheadline.monospacedDigit())
                .foregroundStyle(Theme.inkInverse.opacity(0.7))
            if viewModel.sortOrder(for: section.kind) != .relevance {
                Text("by \(viewModel.sortOrder(for: section.kind).label)")
                    .font(.caption)
                    .lineLimit(1)
                    .foregroundStyle(Theme.inkInverse.opacity(0.7))
            }
            Spacer(minLength: 0)

            if let status = section.status {
                Menu {
                    ShelfSortMenu(viewModel: viewModel, kind: section.kind)
                    Button("Reorder books…", systemImage: "arrow.up.arrow.down") {
                        viewModel.beginArranging(section.kind)
                    }
                    .disabled(section.books.count < 2)
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.subheadline.weight(.bold))
                }
                .buttonStyle(WoodenButtonStyle())
                .accessibilityLabel("Options for \(section.title)")

                Button { viewModel.addingTo = status } label: {
                    Image(systemName: "plus")
                        .font(.subheadline.weight(.bold))
                }
                .buttonStyle(WoodenButtonStyle())
                .accessibilityLabel("Add a book to \(section.title)")
            } else if let shelfID = section.collectionID {
                Menu {
                    ShelfMenuItems(viewModel: viewModel, shelfID: shelfID)
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.subheadline.weight(.bold))
                }
                .buttonStyle(WoodenButtonStyle())
                .accessibilityLabel("Options for \(section.title)")

                Button { viewModel.beginAddingBooks(to: shelfID) } label: {
                    Image(systemName: "plus")
                        .font(.subheadline.weight(.bold))
                }
                .buttonStyle(WoodenButtonStyle())
                .accessibilityLabel("Add books to \(section.title)")
            }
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
            if let status = section.status {
                return onReorderQueue(id, nil, status)
            }
            if let shelfID = section.collectionID {
                onReorder(id, nil, shelfID)
                return true
            }
            return false
        } isTargeted: { isTargeted in
            onTargetChange(isTargeted)
        }
    }

    private func shelfBook(_ book: Book) -> some View {
        Button {
            if viewModel.isSelecting {
                viewModel.toggleSelection(of: book, in: section.kind)
            } else {
                viewModel.openDeck(at: book, in: section)
            }
        } label: {
            ShelfBook(
                book: book,
                width: coverWidth,
                isSelecting: viewModel.isSelecting,
                isSelected: viewModel.isSelected(book, in: section.kind)
            )
        }
        .buttonStyle(LiftOnPressStyle())
        .overlay(alignment: .leading) {
            if reorderTarget == book.id {
                Capsule()
                    .fill(Theme.gold)
                    .frame(width: 4)
                    .padding(.vertical, 4)
                    .offset(x: -9)
                    .allowsHitTesting(false)
            }
        }
        .contextMenu {
            BookActionItems(book: book, kind: section.kind, viewModel: viewModel)
        }
        .draggable(book.id) {
            BookCoverView(book: book, width: coverWidth * 0.8)
        }
        .dropDestination(for: String.self) { ids, _ in
            guard let id = ids.first else { return false }
            if let shelfID = section.collectionID {
                onReorder(id, book.id, shelfID)
                return true
            }
            if let status = section.status {
                return onReorderQueue(id, book.id, status)
            }
            return false
        } isTargeted: { isTargeted in
            if isTargeted {
                reorderTarget = book.id
            } else if reorderTarget == book.id {
                reorderTarget = nil
            }
        }
        .accessibilityLabel("\(book.title) by \(book.author)")
        .accessibilityValue(accessibilityValue(for: book))
        .accessibilityHint(viewModel.isSelecting
            ? "Double tap to select or deselect."
            : "Opens the book card. Press and hold for more options.")
        .accessibilityActions {
            BookActionItems(book: book, kind: section.kind, viewModel: viewModel)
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

    @ViewBuilder
    private var emptyShelf: some View {
        if let status = section.status {
            Button { viewModel.addingTo = status } label: {
                emptyShelfLabel(systemImage: "plus.circle")
            }
            .buttonStyle(.plain)
        } else if let shelfID = section.collectionID {
            Button { viewModel.beginAddingBooks(to: shelfID) } label: {
                emptyShelfLabel(systemImage: "plus.circle")
            }
            .buttonStyle(.plain)
        } else {
            emptyShelfLabel(systemImage: "books.vertical")
        }
    }

    private func emptyShelfLabel(systemImage: String) -> some View {
        VStack(spacing: 8) {
            Image(systemName: systemImage)
                .font(.title2)
            Text(section.emptyMessage)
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

    private func accessibilityValue(for book: Book) -> String {
        let selected = viewModel.isSelecting && viewModel.isSelected(book, in: section.kind) ? "Selected. " : ""
        switch book.status {
        case .currentlyReading: return selected + "\(book.progressPercent) percent read"
        case .finished: return selected + (book.rating.map { "Finished, rated \($0) out of 5" } ?? "Finished")
        case .wantToRead: return selected + "\(book.pageCount) pages, waiting to be read"
        }
    }
}

/// A cover on the shelf, with a badge in the colour of the shelf it sits on.
private struct ShelfBook: View {
    let book: Book
    let width: CGFloat
    let isSelecting: Bool
    let isSelected: Bool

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
            .overlay {
                if isSelected {
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .strokeBorder(Theme.gold, lineWidth: 3)
                }
            }
            .overlay(alignment: .bottomTrailing) {
                if isSelecting {
                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                        .font(.title2)
                        .foregroundStyle(isSelected ? Theme.gold : Theme.inkInverse)
                        .background(Circle().fill(.black.opacity(0.35)))
                        .padding(6)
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
