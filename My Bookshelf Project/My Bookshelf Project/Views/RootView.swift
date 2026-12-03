import SwiftUI

/// Sign in first, then (for a new account) the one-time choice of how to start, then the five
/// tabs, plus the celebration that plays whenever a book is finished.
struct RootView: View {
    let shelf: BookshelfViewModel
    let session: SessionViewModel
    let social: SocialViewModel
    /// False when `Secrets.plist` is missing, so the app can say so instead of failing to sign in.
    var isBackendConfigured = true
    @State private var router = AppRouter()
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        Group {
            if !isBackendConfigured {
                BackendNotConfiguredView()
            } else {
                switch session.phase {
                case .restoring:
                    ProgressView()
                        .controlSize(.large)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(Theme.pageBackground.ignoresSafeArea())
                case .signedOut:
                    AuthView(session: session)
                case .signedIn:
                    if session.hasChosenStart {
                        tabs
                    } else {
                        FirstRunView(session: session)
                    }
                }
            }
        }
        .animation(.easeInOut(duration: 0.3), value: session.phase)
        .animation(.easeInOut(duration: 0.3), value: session.hasChosenStart)
        .tint(Theme.accent)
        .overlay {
            ConfettiOverlay(trigger: shelf.celebrationCount)
        }
        .overlay(alignment: .top) {
            notice
        }
        .onChange(of: shelf.celebrationCount) {
            // Finishing on the Progress screen pops confetti; everywhere else rings the chime.
            SoundEffects.shared.play(router.selectedTab == .progress ? .confetti : .celebration)
        }
        .onChange(of: session.isSignedIn) {
            router.selectedTab = .myBooks
        }
        // New friend requests arrive while the app is closed, so look again when it comes back
        // to the front and when the Friends tab is opened.
        .onChange(of: scenePhase) {
            if scenePhase == .active, session.isSignedIn { Task { await social.refresh() } }
        }
        .onChange(of: router.selectedTab) {
            if router.selectedTab == .friends { Task { await social.refresh() } }
        }
        .sensoryFeedback(.success, trigger: shelf.celebrationCount)
        // The warm paper palette is the app's identity, so it stays light.
        .preferredColorScheme(.light)
        .task { SoundEffects.shared.activate() }
        .task { await session.restore() }
    }

    /// The one message about the shelf's connection to the server, if there is one: a change that
    /// was undone, a shelf that couldn't be loaded, or a saved copy shown while offline.
    @ViewBuilder
    private var notice: some View {
        if session.isSignedIn {
            if let error = shelf.saveError {
                noticeBar(error, systemImage: "exclamationmark.triangle")
            } else if let error = shelf.loadError {
                noticeBar(error, systemImage: "wifi.slash", retry: true)
            } else if shelf.isShowingSavedCopy {
                noticeBar("You're offline. Showing the shelf last saved on this phone.", systemImage: "wifi.slash", retry: true)
            }
        }
    }

    private func noticeBar(_ text: String, systemImage: String, retry: Bool = false) -> some View {
        HStack(spacing: 10) {
            Label(text, systemImage: systemImage)
                .font(.footnote.weight(.medium))
                .foregroundStyle(Theme.accent)
                .frame(maxWidth: .infinity, alignment: .leading)
            if retry {
                Button("Try again") { Task { await shelf.retryLoad() } }
                    .font(.footnote.weight(.semibold))
                    .disabled(shelf.isLoading)
            }
        }
        .padding(12)
        .background(Theme.accentSoft, in: RoundedRectangle(cornerRadius: 12))
        .padding()
        .transition(.move(edge: .top).combined(with: .opacity))
    }

    private var tabs: some View {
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
            Tab("Friends", systemImage: "person.2.fill", value: AppTab.friends) {
                FriendsView(social: social)
            }
            .badge(social.incomingRequests.count)
            Tab("Profile", systemImage: "person.crop.circle", value: AppTab.profile) {
                ProfileView(session: session, shelf: shelf, social: social)
            }
        }
    }
}

#Preview {
    let shelf = BookshelfViewModel.preview()
    let social = SocialViewModel()
    let session = SessionViewModel(service: PreviewAuthService(), shelf: shelf, social: social, seedsDemoData: true)
    RootView(shelf: shelf, session: session, social: social)
}
