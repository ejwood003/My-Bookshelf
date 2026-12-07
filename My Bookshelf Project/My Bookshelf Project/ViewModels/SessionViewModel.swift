import Foundation
import Observation

/// What the sign-up form knows about the username being typed.
enum UsernameStatus: Equatable {
    case idle
    case checking
    case available
    case taken
    case invalid(String)
    /// The server couldn't be asked. Sign-up will check again when the form is sent.
    case unchecked
}

/// Who is signed in, and what a brand-new account sees first.
///
/// Accounts live on the server. This holds the signed-in reader's profile and turns the
/// service's failures into short messages for the forms.
@Observable
final class SessionViewModel {
    enum Phase {
        /// Looking for a saved session when the app opens.
        case restoring
        case signedOut
        case signedIn
    }

    private(set) var phase: Phase = .restoring
    private(set) var profile: AccountProfile?
    /// True while a request is in flight, so buttons can't be pressed twice.
    private(set) var isWorking = false
    /// The last problem saving the privacy setting, shown on the Profile screen.
    private(set) var settingsError: String?

    @ObservationIgnored private let service: AuthService
    @ObservationIgnored private let shelf: BookshelfViewModel
    @ObservationIgnored private let social: SocialViewModel
    /// Previews and the unconfigured app fill the shelf with made-up books after sign-in.
    @ObservationIgnored private let seedsDemoData: Bool

    init(service: AuthService, shelf: BookshelfViewModel, social: SocialViewModel, seedsDemoData: Bool = false) {
        self.service = service
        self.shelf = shelf
        self.social = social
        self.seedsDemoData = seedsDemoData
    }

    var isSignedIn: Bool { phase == .signedIn }
    var username: String? { profile?.username }
    var email: String? { profile?.email }
    /// Public accounts can be read by any signed-in reader; private ones only by friends.
    var isPublic: Bool { profile?.isPublic ?? false }
    /// False for a brand-new account that hasn't picked how to start.
    var hasChosenStart: Bool { profile?.firstRunDone ?? false }

    // MARK: Opening the app

    /// Picks up a saved session so the reader doesn't sign in every launch.
    func restore() async {
        guard phase == .restoring else { return }
        if let profile = await service.restoreSession() {
            await begin(profile)
        } else {
            phase = .signedOut
        }
    }

    // MARK: Signing in and up

    /// Signs in. Returns the message to show, or nil when it worked.
    func signIn(email: String, password: String) async -> String? {
        guard !isWorking else { return nil }
        guard SignUpRules.isPlausibleEmail(email) else { return "Enter the email you signed up with." }
        guard !password.isEmpty else { return "Enter your password." }

        isWorking = true
        defer { isWorking = false }
        do {
            await begin(try await service.signIn(email: email, password: password))
            return nil
        } catch {
            return error.localizedDescription
        }
    }

    /// Creates an account. Returns the message to show, or nil when it worked.
    func register(username: String, email: String, password: String) async -> String? {
        guard !isWorking else { return nil }
        if let problem = SignUpRules.usernameProblem(username) { return "Username: \(problem)" }
        guard SignUpRules.isPlausibleEmail(email) else { return "Enter a valid email address." }
        guard password.count >= SignUpRules.minimumPasswordLength else {
            return AuthFailure.weakPassword.localizedDescription
        }

        isWorking = true
        defer { isWorking = false }
        do {
            // Ask first, so a taken name is reported before anything is created.
            guard try await service.usernameAvailable(username) else {
                return AuthFailure.usernameTaken.localizedDescription
            }
            await begin(try await service.signUp(username: username, email: email, password: password))
            return nil
        } catch {
            return error.localizedDescription
        }
    }

    /// Live feedback under the username field while the reader types.
    func usernameStatus(for raw: String) async -> UsernameStatus {
        if raw.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return .idle }
        if let problem = SignUpRules.usernameProblem(raw) { return .invalid(problem) }
        do {
            return try await service.usernameAvailable(raw) ? .available : .taken
        } catch {
            return .unchecked
        }
    }

    // MARK: First run

    /// "Start with a sample shelf". Returns a message if it couldn't be saved.
    func chooseSampleShelf() async -> String? {
        await finishFirstRun {
            // Books first: if this fails nothing has been marked done, so the choice stays open.
            do {
                try await shelf.startWithSampleShelf()
            } catch {
                throw AuthFailure.server("Couldn't save the sample books. \(error.localizedDescription)")
            }
        }
    }

    /// "Start empty". Returns a message if it couldn't be saved.
    func chooseEmptyShelf() async -> String? {
        await finishFirstRun {}
    }

    private func finishFirstRun(applyChoice: () async throws -> Void) async -> String? {
        guard !isWorking else { return nil }
        isWorking = true
        defer { isWorking = false }
        do {
            try await applyChoice()
            try await service.markFirstRunDone()
            profile?.firstRunDone = true
            return nil
        } catch {
            return error.localizedDescription
        }
    }

    // MARK: Settings

    /// Saves the privacy setting. It changes on screen straight away and goes back if the
    /// server refuses.
    func setPublic(_ isPublic: Bool) async {
        guard var current = profile, current.isPublic != isPublic else { return }
        let previous = current.isPublic
        settingsError = nil

        current.isPublic = isPublic
        profile = current
        do {
            try await service.setPublic(isPublic)
        } catch {
            profile?.isPublic = previous
            settingsError = "Couldn't change your privacy setting. \(error.localizedDescription)"
        }
    }

    /// Signing out clears this device's copy of the shelves.
    func signOut() async {
        // A change made a moment ago should reach the server before the session goes.
        await shelf.waitForPendingWrites()
        await service.signOut()
        profile = nil
        settingsError = nil
        phase = .signedOut
        shelf.clearLocalShelf()
        social.reset(for: nil)
    }

    /// Changes the password. Returns the message to show, or nil when it worked.
    func changePassword(current: String, new: String, confirm: String) async -> String? {
        guard !isWorking else { return nil }
        guard !current.isEmpty else { return "Enter your current password." }
        guard new.count >= SignUpRules.minimumPasswordLength else {
            return AuthFailure.weakPassword.localizedDescription
        }
        guard new != current else { return AuthFailure.samePassword.localizedDescription }
        guard new == confirm else { return "The new passwords don't match." }

        isWorking = true
        defer { isWorking = false }
        do {
            try await service.changePassword(current: current, new: new)
            return nil
        } catch {
            return error.localizedDescription
        }
    }

    /// True once the server has erased the account but the screen hasn't moved on yet. It lets
    /// the delete sheet close first, then `finishAccountDeletion()` shows the sign-in screen.
    private(set) var isAccountDeleted = false

    /// Permanently deletes the account and everything in it on the server. Returns the message
    /// to show, or nil when it worked, after which the caller must close its screen and call
    /// `finishAccountDeletion()` to go back to sign-in.
    func deleteAccount(password: String) async -> String? {
        guard !isWorking else { return nil }
        guard !password.isEmpty else { return "Enter your password to confirm." }

        isWorking = true
        defer { isWorking = false }
        do {
            try await service.deleteAccount(password: password)
        } catch {
            return error.localizedDescription
        }
        isAccountDeleted = true
        return nil
    }

    /// After a successful delete: forgets everything on this device and shows the sign-in
    /// screen. Safe to call more than once.
    func finishAccountDeletion() {
        guard isAccountDeleted else { return }
        isAccountDeleted = false
        // Nothing is sent first: the account is gone, so a queued change has nowhere to go.
        profile = nil
        settingsError = nil
        phase = .signedOut
        shelf.clearLocalShelf()
        social.reset(for: nil)
    }

    // MARK: Helpers

    /// Loads the reader's shelf, then shows the app, so it never opens on an empty shelf that is
    /// only empty because it hasn't arrived yet.
    private func begin(_ profile: AccountProfile) async {
        self.profile = profile
        settingsError = nil
        social.reset(for: profile.username)

        if seedsDemoData {
            if profile.firstRunDone {
                shelf.loadDemoAccount()
            } else {
                shelf.clearLocalShelf()
            }
        } else {
            await shelf.load(for: profile.userID)
        }
        phase = .signedIn
    }
}
