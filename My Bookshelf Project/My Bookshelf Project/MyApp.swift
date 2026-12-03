import SwiftUI
import Supabase
#if canImport(UIKit)
import UIKit
#endif

@main
struct MyApp: App {
    @State private var shelf: BookshelfViewModel
    @State private var social: SocialViewModel
    @State private var session: SessionViewModel

    init() {
        Self.styleNavigationTitles()

        // Accounts, books and friends are real (Supabase).
        // Without a backend configured, the app falls back to a made-up, in-memory demo.
        let shelf: BookshelfViewModel
        let social: SocialViewModel
        let service: AuthService
        let seedsDemoData: Bool
        if let config = AppConfig.current {
            let client = SupabaseClient(supabaseURL: config.supabaseURL, supabaseKey: config.publishableKey)
            let shelfRemote = SupabaseBookshelfRemote(client: client)
            service = SupabaseAuthService(client: client)
            shelf = BookshelfViewModel(
                remote: shelfRemote,
                cache: { JSONFileBookshelfRepository(accountID: $0) }
            )
            social = SocialViewModel(service: SupabaseSocialService(client: client, shelves: shelfRemote))
            seedsDemoData = false
        } else {
            service = PreviewAuthService()
            shelf = BookshelfViewModel()
            social = SocialViewModel()
            seedsDemoData = true
        }

        _shelf = State(initialValue: shelf)
        _social = State(initialValue: social)
        _session = State(initialValue: SessionViewModel(
            service: service, shelf: shelf, social: social, seedsDemoData: seedsDemoData
        ))
    }

    var body: some Scene {
        WindowGroup {
            RootView(
                shelf: shelf,
                session: session,
                social: social,
                isBackendConfigured: AppConfig.current != nil
            )
        }
    }

    /// Navigation titles use the same serif as the book titles, so the system bar still feels bookish.
    private static func styleNavigationTitles() {
        #if canImport(UIKit)
        let ink = UIColor(red: 0x2C / 255, green: 0x24 / 255, blue: 0x1D / 255, alpha: 1)

        func serif(_ style: UIFont.TextStyle, weight: UIFont.Weight) -> UIFont {
            let base = UIFont.preferredFont(forTextStyle: style)
            let descriptor = base.fontDescriptor
                .addingAttributes([.traits: [UIFontDescriptor.TraitKey.weight: weight]])
                .withDesign(.serif) ?? base.fontDescriptor
            return UIFont(descriptor: descriptor, size: base.pointSize)
        }

        let appearance = UINavigationBar.appearance()
        appearance.largeTitleTextAttributes = [.font: serif(.largeTitle, weight: .bold), .foregroundColor: ink]
        appearance.titleTextAttributes = [.font: serif(.headline, weight: .semibold), .foregroundColor: ink]
        #endif
    }
}
