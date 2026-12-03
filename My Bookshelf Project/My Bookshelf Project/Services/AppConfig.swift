import Foundation

/// Where the hosted backend lives. The values come from `Secrets.plist`, which is not kept in
/// git. If the file is missing or still has the placeholders, `AppConfig.current` is nil and
/// the app shows a "Backend not configured" screen instead of crashing.
struct AppConfig {
    let supabaseURL: URL
    let publishableKey: String

    /// The publishable key is safe inside an app because row-level security protects the data.
    /// The secret (service_role) key must never be here.
    static let current: AppConfig? = load()

    static func load(from bundle: Bundle = .main) -> AppConfig? {
        guard let url = bundle.url(forResource: "Secrets", withExtension: "plist"),
              let values = NSDictionary(contentsOf: url) as? [String: String] else { return nil }
        return AppConfig(values: values)
    }

    init?(values: [String: String]) {
        guard let rawURL = values["SUPABASE_URL"]?.trimmingCharacters(in: .whitespacesAndNewlines),
              let key = values["SUPABASE_PUBLISHABLE_KEY"]?.trimmingCharacters(in: .whitespacesAndNewlines),
              !rawURL.contains("YOUR-PROJECT-REF"), !key.contains("YOUR_KEY_HERE"),
              key.hasPrefix("sb_publishable_"),
              let url = URL(string: rawURL), url.scheme == "https", url.host() != nil else { return nil }

        supabaseURL = url
        publishableKey = key
    }
}
