import SwiftUI

/// The three screens as tabs, plus the celebration that plays whenever a book is finished.
struct RootView: View {
    let shelf: BookshelfViewModel
    @State private var router = AppRouter()

    var body: some View {
        TabView(selection: $router.selectedTab) {
            Tab("My Books", systemImage: "books.vertical", value: AppTab.myBooks) {
                MyBooksView(shelf: shelf, router: router)
            }
            Tab("What to Read", systemImage: "sparkles", value: AppTab.choose) {
                ChooseView(shelf: shelf, router: router)
            }
            Tab("Progress", systemImage: "chart.bar.fill", value: AppTab.progress) {
                ReadingProgressView(shelf: shelf, router: router)
            }
        }
        .tint(Theme.accent)
        .overlay {
            ConfettiOverlay(trigger: shelf.celebrationCount)
        }
        .overlay(alignment: .top) {
            if let error = shelf.saveError {
                Label(error, systemImage: "exclamationmark.triangle")
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(Theme.accent)
                    .padding(12)
                    .background(Theme.accentSoft, in: RoundedRectangle(cornerRadius: 12))
                    .padding()
            }
        }
        .onChange(of: shelf.celebrationCount) {
            // Finishing on the Progress screen pops confetti; everywhere else rings the chime.
            SoundEffects.shared.play(router.selectedTab == .progress ? .confetti : .celebration)
        }
        .sensoryFeedback(.success, trigger: shelf.celebrationCount)
        // The warm paper palette is the app's identity, so it stays light.
        .preferredColorScheme(.light)
        .task { SoundEffects.shared.activate() }
    }
}

#Preview {
    RootView(shelf: .preview())
}
