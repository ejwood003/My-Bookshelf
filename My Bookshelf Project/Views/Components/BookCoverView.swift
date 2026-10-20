import SwiftUI

/// A book cover. The starting collection uses real covers bundled with the app; books found
/// on Open Library load theirs over the network. Anything else gets a cover drawn from its
/// palette, which also sits underneath while a remote cover loads, so a book never shows a
/// broken placeholder.
struct BookCoverView: View {
    let book: Book
    var width: CGFloat = 96
    /// Draws a progress band across the bottom of the cover.
    var showsProgress = false

    private var height: CGFloat { width * 1.5 }
    private var shape: UnevenRoundedRectangle {
        UnevenRoundedRectangle(topLeadingRadius: 3, bottomLeadingRadius: 3, bottomTrailingRadius: 6, topTrailingRadius: 6)
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            drawnCover

            if let name = book.bundledCoverName {
                Image(name)
                    .resizable()
                    .scaledToFill()
                    .frame(width: width, height: height)
                    .clipped()
            } else if let url = book.coverImageURL {
                AsyncImage(url: url) { phase in
                    if let image = phase.image {
                        image.resizable().scaledToFill()
                    }
                }
                .frame(width: width, height: height)
                .clipped()
            }

            spineAndGlare

            if showsProgress && book.progressPercent > 0 {
                progressBand
            }
        }
        .frame(width: width, height: height)
        .clipShape(shape)
        .shadow(color: Color(hex: 0x28190C).opacity(0.35), radius: width / 14, y: width / 12)
        .accessibilityHidden(true)
    }

    private var drawnCover: some View {
        let fontSize = width / 9.5
        let longTitle = book.title.count > 30

        return LinearGradient(
            colors: [book.coverPalette.lightTone, book.coverPalette.darkTone],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        .overlay {
            VStack(spacing: fontSize * 0.45) {
                Rectangle()
                    .fill(.white.opacity(0.5))
                    .frame(width: width * 0.42, height: 1)
                Text(book.title)
                    .font(.system(size: fontSize * (longTitle ? 0.88 : 1), weight: .semibold, design: .serif))
                    .multilineTextAlignment(.center)
                    .lineLimit(5)
                    .minimumScaleFactor(0.6)
                    .shadow(color: .black.opacity(0.25), radius: 1, y: 1)
                Rectangle()
                    .fill(.white.opacity(0.35))
                    .frame(width: width * 0.22, height: 1)
                Text(book.author.uppercased())
                    .font(.system(size: fontSize * 0.6, weight: .medium))
                    .tracking(fontSize * 0.05)
                    .foregroundStyle(.white.opacity(0.82))
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.7)
            }
            .foregroundStyle(.white)
            .padding(.vertical, fontSize * 1.1)
            .padding(.leading, fontSize * 1.25)
            .padding(.trailing, fontSize * 0.85)
        }
    }

    /// The darker strip down the left edge reads as the spine; the sheen makes it an object.
    private var spineAndGlare: some View {
        ZStack(alignment: .leading) {
            LinearGradient(
                stops: [
                    .init(color: .white.opacity(0.16), location: 0),
                    .init(color: .clear, location: 0.42),
                    .init(color: .black.opacity(0.14), location: 1),
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            LinearGradient(
                colors: [.black.opacity(0.35), .black.opacity(0.08), .clear],
                startPoint: .leading,
                endPoint: .trailing
            )
            .frame(width: width * 0.09)
        }
        .allowsHitTesting(false)
    }

    private var progressBand: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Rectangle().fill(.black.opacity(0.4))
                Rectangle()
                    .fill(ReadingStatus.currentlyReading.tone)
                    .frame(width: geometry.size.width * book.progress)
            }
        }
        .frame(height: max(width / 22, 4))
    }
}

#Preview {
    let shelf = BookshelfViewModel.preview()
    HStack(alignment: .bottom, spacing: 16) {
        ForEach(shelf.books.prefix(3)) { book in
            BookCoverView(book: book, showsProgress: true)
        }
    }
    .padding()
}
