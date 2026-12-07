import Foundation

/// The signed-in reader, as the app needs to know them. Rows from the `profiles` table.
struct AccountProfile: Equatable {
    let userID: String
    let username: String
    /// Shown to the reader only. Other people never see an email address.
    let email: String?
    var isPublic: Bool
    /// False until a new account has picked "sample shelf" or "empty".
    var firstRunDone: Bool
}

/// Why sign-up, sign-in or an account change failed, in words the reader sees.
enum AuthFailure: LocalizedError {
    case usernameTaken
    case emailTaken
    case invalidCredentials
    case weakPassword
    case samePassword
    case offline
    case rateLimited
    case confirmationRequired
    case notSignedIn
    case server(String)

    var errorDescription: String? {
        switch self {
        case .usernameTaken: "That username is already taken."
        case .emailTaken: "An account with that email already exists. Try signing in instead."
        case .invalidCredentials: "That email and password don't match."
        case .weakPassword: "Passwords must be at least \(SignUpRules.minimumPasswordLength) characters."
        case .samePassword: "Your new password must be different from your current one."
        case .offline: "Can't reach the server. Check your connection and try again."
        case .rateLimited: "Too many attempts. Wait a minute and try again."
        case .confirmationRequired: "Check your email to confirm your account, then sign in."
        case .notSignedIn: "You're not signed in. Please sign in again."
        case .server(let message): message
        }
    }
}

/// The rules the sign-up form checks before asking the server. The database enforces the same
/// username format, so these are for fast, friendly messages, not for security.
enum SignUpRules {
    static let minimumPasswordLength = 8
    static let usernameLengths = 3...20

    /// Usernames are lowercase and compared without regard to case.
    static func normalizedUsername(_ raw: String) -> String {
        raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    /// What's wrong with a username, or nil when it's fine.
    static func usernameProblem(_ raw: String) -> String? {
        let name = normalizedUsername(raw)
        if name.count < usernameLengths.lowerBound {
            return "Use at least \(usernameLengths.lowerBound) characters."
        }
        if name.count > usernameLengths.upperBound {
            return "Use at most \(usernameLengths.upperBound) characters."
        }
        let allowed = Set("abcdefghijklmnopqrstuvwxyz0123456789_")
        if name.contains(where: { !allowed.contains($0) }) {
            return "Use only letters, numbers and underscores."
        }
        return nil
    }

    static func isPlausibleEmail(_ raw: String) -> Bool {
        let email = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !email.contains(" "), let at = email.firstIndex(of: "@") else { return false }
        let domain = email[email.index(after: at)...]
        return at != email.startIndex && domain.contains(".") && !domain.hasSuffix(".") && !domain.hasPrefix(".")
    }
}

/// Everything about accounts, behind one protocol so the screens can be built and previewed
/// without a server.
protocol AuthService {
    /// The account from a saved session, or nil when nobody is signed in.
    func restoreSession() async -> AccountProfile?
    func usernameAvailable(_ username: String) async throws(AuthFailure) -> Bool
    func signUp(username: String, email: String, password: String) async throws(AuthFailure) -> AccountProfile
    func signIn(email: String, password: String) async throws(AuthFailure) -> AccountProfile
    func signOut() async
    func setPublic(_ isPublic: Bool) async throws(AuthFailure)
    func markFirstRunDone() async throws(AuthFailure)
    /// Changes the signed-in reader's password. The current password is checked first, so a
    /// phone left unlocked can't be used to lock the owner out.
    func changePassword(current: String, new: String) async throws(AuthFailure)
    /// Permanently deletes the signed-in account and everything stored under it. The password
    /// is checked first, so a phone left unlocked can't be used to erase someone's shelves.
    func deleteAccount(password: String) async throws(AuthFailure)
}

/// Pretends to be a server: it accepts any email and password and remembers nothing. Used by
/// SwiftUI previews and tests, and when the app has no backend configured.
final class PreviewAuthService: AuthService {
    private static let takenUsernames: Set<String> = ["taken", "admin", "maria", "alex_reads", "priya", "jules"]
    private var profile: AccountProfile?

    func restoreSession() async -> AccountProfile? { nil }

    func usernameAvailable(_ username: String) async throws(AuthFailure) -> Bool {
        SignUpRules.usernameProblem(username) == nil
            && !Self.takenUsernames.contains(SignUpRules.normalizedUsername(username))
    }

    func signUp(username: String, email: String, password: String) async throws(AuthFailure) -> AccountProfile {
        guard try await usernameAvailable(username) else { throw .usernameTaken }
        let created = AccountProfile(
            userID: UUID().uuidString,
            username: SignUpRules.normalizedUsername(username),
            email: email,
            isPublic: false,
            firstRunDone: false
        )
        profile = created
        return created
    }

    func signIn(email: String, password: String) async throws(AuthFailure) -> AccountProfile {
        let local = email.split(separator: "@").first.map(String.init) ?? "reader"
        let name = String(local.lowercased().filter { $0.isLetter || $0.isNumber || $0 == "_" }.prefix(20))
        let signedIn = AccountProfile(
            userID: UUID().uuidString,
            username: name.count >= 3 ? name : "reader",
            email: email,
            isPublic: false,
            firstRunDone: true
        )
        profile = signedIn
        return signedIn
    }

    func signOut() async {
        profile = nil
    }

    func setPublic(_ isPublic: Bool) async throws(AuthFailure) {
        profile?.isPublic = isPublic
    }

    func markFirstRunDone() async throws(AuthFailure) {
        profile?.firstRunDone = true
    }

    func changePassword(current: String, new: String) async throws(AuthFailure) {}

    func deleteAccount(password: String) async throws(AuthFailure) {
        profile = nil
    }
}
