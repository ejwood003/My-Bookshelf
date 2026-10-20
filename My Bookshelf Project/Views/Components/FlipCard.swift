import SwiftUI

/// Two faces on one card that turns over in 3D, like flipping a book to read its back cover.
struct FlipCard<Front: View, Back: View>: View {
    let isFlipped: Bool
    @ViewBuilder var front: () -> Front
    @ViewBuilder var back: () -> Back

    private let duration = 0.55

    var body: some View {
        ZStack {
            front()
                // Each face swaps visibility exactly at the halfway point, when the card is edge-on.
                .opacity(isFlipped ? 0 : 1)
                .animation(.linear(duration: 0.01).delay(duration / 2), value: isFlipped)
                .rotation3DEffect(.degrees(isFlipped ? 180 : 0), axis: (x: 0, y: 1, z: 0), perspective: 0.4)
                .allowsHitTesting(!isFlipped)
                .accessibilityHidden(isFlipped)

            back()
                .opacity(isFlipped ? 1 : 0)
                .animation(.linear(duration: 0.01).delay(duration / 2), value: isFlipped)
                .rotation3DEffect(.degrees(isFlipped ? 0 : -180), axis: (x: 0, y: 1, z: 0), perspective: 0.4)
                .allowsHitTesting(isFlipped)
                .accessibilityHidden(!isFlipped)
        }
        .animation(.easeInOut(duration: duration), value: isFlipped)
    }
}

#Preview {
    @Previewable @State var isFlipped = false

    FlipCard(isFlipped: isFlipped) {
        RoundedRectangle(cornerRadius: 20).fill(Theme.accent).overlay(Text("Front").foregroundStyle(.white))
    } back: {
        RoundedRectangle(cornerRadius: 20).fill(Theme.olive).overlay(Text("Back").foregroundStyle(.white))
    }
    .frame(width: 220, height: 320)
    .onTapGesture { isFlipped.toggle() }
}
