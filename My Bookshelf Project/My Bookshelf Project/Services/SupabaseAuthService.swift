import Foundation
import Supabase

// The shapes sent to and from the database. They are `nonisolated` because the project's
// default isolation is the main actor, and the Supabase client encodes and decodes off it.

nonisolated private struct ProfileRow: Decodable, Sendable {
    let userID: UUID
    let username: String
    let isPublic: Bool
    let firstRunDone: Bool

    enum CodingKeys: String, CodingKey {
        case userID = "user_id"
        case username
        case isPublic = "is_public"
        case firstRunDone = "first_run_done"
    }
}

nonisolated private struct UsernameParams: Encodable, Sendable {
    let candidate: String
}

nonisolated private struct PrivacyPatch: Encodable, Sendable {
    let isPublic: Bool

    enum CodingKeys: String, CodingKey {
        case isPublic = "is_public"
    }
}

nonisolated private struct FirstRunPatch: Encodable, Sendable {
    let firstRunDone: Bool

    enum CodingKeys: String, CodingKey {
        case firstRunDone = "first_run_done"
    }
}

/// Accounts on Supabase: Auth for the email and password (hashed there, never seen by the app),
/// and the `profiles` table for the username and the two settings.
final class SupabaseAuthService: AuthService {
    private let client: SupabaseClient

    init(client: SupabaseClient) {
        self.client = client
    }

    func restoreSession() async -> AccountProfile? {
        guard client.auth.currentSession != nil else { return nil }
        do {
            let session = try await client.auth.session
            return try await profile(for: session.user)
        } catch {
            return nil
        }
    }

    func usernameAvailable(_ username: String) async throws(AuthFailure) -> Bool {
        do {
            let name = SignUpRules.normalizedUsername(username)
            let available: Bool = try await client
                .rpc("username_available", params: UsernameParams(candidate: name))
                .execute()
                .value
            return available
        } catch {
            throw AuthFailure(error)
        }
    }

    func signUp(username: String, email: String, password: String) async throws(AuthFailure) -> AccountProfile {
        do {
            let name = SignUpRules.normalizedUsername(username)
            let response = try await client.auth.signUp(
                email: email.trimmingCharacters(in: .whitespacesAndNewlines),
                password: password,
                data: ["username": .string(name)]
            )
            // "Confirm email" is off, so a session comes back straight away.
            guard let session = response.session else { throw AuthFailure.confirmationRequired }
            return try await profile(for: session.user)
        } catch {
            await abandonHalfFinishedSession()
            throw AuthFailure(error)
        }
    }

    func signIn(email: String, password: String) async throws(AuthFailure) -> AccountProfile {
        do {
            let session = try await client.auth.signIn(
                email: email.trimmingCharacters(in: .whitespacesAndNewlines),
                password: password
            )
            return try await profile(for: session.user)
        } catch {
            await abandonHalfFinishedSession()
            throw AuthFailure(error)
        }
    }

    func signOut() async {
        try? await client.auth.signOut(scope: .local)
    }

    func setPublic(_ isPublic: Bool) async throws(AuthFailure) {
        do {
            let userID = try signedInUserID()
            try await client
                .from("profiles")
                .update(PrivacyPatch(isPublic: isPublic))
                .eq("user_id", value: userID.uuidString)
                .execute()
        } catch {
            throw AuthFailure(error)
        }
    }

    func markFirstRunDone() async throws(AuthFailure) {
        do {
            let userID = try signedInUserID()
            try await client
                .from("profiles")
                .update(FirstRunPatch(firstRunDone: true))
                .eq("user_id", value: userID.uuidString)
                .execute()
        } catch {
            throw AuthFailure(error)
        }
    }

    func changePassword(current: String, new: String) async throws(AuthFailure) {
        do {
            guard let email = client.auth.currentUser?.email else { throw AuthFailure.notSignedIn }
            // Prove it's the owner. A wrong current password stops here and nothing changes.
            _ = try await client.auth.signIn(email: email, password: current)
            // Auth hashes the new password; the app never stores it.
            _ = try await client.auth.update(user: UserAttributes(password: new))
        } catch {
            throw AuthFailure(error)
        }
    }

    func deleteAccount(password: String) async throws(AuthFailure) {
        do {
            guard let email = client.auth.currentUser?.email else { throw AuthFailure.notSignedIn }
            // Prove it's really the owner. A wrong password stops here and nothing is touched.
            _ = try await client.auth.signIn(email: email, password: password)
            // Deletes the login and, by cascade, every row that belongs to it. See 0005.
            try await client.rpc("delete_my_account").execute()
        } catch {
            throw AuthFailure(error)
        }
        // The server no longer knows this session, so only forget it on this device.
        try? await client.auth.signOut(scope: .local)
    }

    // MARK: Helpers

    /// If signing in worked but loading the profile didn't, a saved session without a profile
    /// would leave the app half signed in, so drop it.
    private func abandonHalfFinishedSession() async {
        if client.auth.currentSession != nil {
            try? await client.auth.signOut(scope: .local)
        }
    }

    private func signedInUserID() throws -> UUID {
        guard let id = client.auth.currentUser?.id else { throw AuthFailure.notSignedIn }
        return id
    }

    private func profile(for user: User) async throws -> AccountProfile {
        let row: ProfileRow = try await client
            .from("profiles")
            .select()
            .eq("user_id", value: user.id.uuidString)
            .single()
            .execute()
            .value

        return AccountProfile(
            userID: row.userID.uuidString,
            username: row.username,
            email: user.email,
            isPublic: row.isPublic,
            firstRunDone: row.firstRunDone
        )
    }
}

extension AuthFailure {
    /// Turns whatever the Supabase client threw into a message the reader can act on.
    init(_ error: Error) {
        if let failure = error as? AuthFailure {
            self = failure
        } else if String(describing: error).contains("profiles_username_lower_key") {
            // Two people picking the same username at the same moment: the database's unique
            // index refused the second one.
            self = .usernameTaken
        } else if let authError = error as? AuthError {
            switch authError {
            case .weakPassword:
                self = .weakPassword
            case .sessionMissing:
                self = .notSignedIn
            case .api(let message, let code, _, _):
                switch code {
                case .invalidCredentials:
                    self = .invalidCredentials
                case .emailExists, .userAlreadyExists:
                    self = .emailTaken
                case .weakPassword:
                    self = .weakPassword
                case .samePassword:
                    self = .samePassword
                case .overRequestRateLimit, .overEmailSendRateLimit:
                    self = .rateLimited
                default:
                    // The database refuses a duplicate username with a generic error. The form
                    // checks first, so this only happens when two people pick a name at once.
                    if message.localizedCaseInsensitiveContains("database error saving new user") {
                        self = .usernameTaken
                    } else {
                        self = .server(message)
                    }
                }
            default:
                self = .server(authError.localizedDescription)
            }
        } else if error is URLError {
            self = .offline
        } else if let postgrest = error as? PostgrestError {
            self = .server(postgrest.message)
        } else {
            self = .server(error.localizedDescription)
        }
    }
}
