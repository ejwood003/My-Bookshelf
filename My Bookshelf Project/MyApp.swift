import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

@main
struct MyApp: App {
    @State private var shelf = BookshelfViewModel()

    init() {
        Self.styleNavigationTitles()
    }

    var body: some Scene {
        WindowGroup {
            RootView(shelf: shelf)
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
