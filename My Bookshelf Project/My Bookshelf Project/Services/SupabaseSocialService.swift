import Foundation
import Supabase

// The shapes sent to and from the database. They are `nonisolated` because the project's
// default isolation is the main actor, and the Supabase client encodes and decodes off it.

nonisolated private struct FriendshipRow: Decodable, Sendable {
    let requesterID: UUID
    let addresseeID: UUID
    let status: String

    enum CodingKeys: String, CodingKey {
        case requesterID = "requester_id"
        case addresseeID = "addressee_id"
        case status
    }
}

nonisolated private struct NewFriendship: Encodable, Sendable {
    let requesterID: UUID
    let addresseeID: UUID

    enum CodingKeys: String, CodingKey {
        case requesterID = "requester_id"
        case addresseeID = "addressee_id"
    }
}

nonisolated private struct AcceptPatch: Encodable, Sendable {
    let status = "accepted"
}

/// A row of `profiles`, or of the search function's result: all anyone else ever learns about a reader.
nonisolated private struct ProfileSummaryRow: Decodable, Sendable {
    let userID: UUID
    let username: String
    let isPublic: Bool

    enum CodingKeys: String, CodingKey {
        case userID = "user_id"
        case username
        case isPublic = "is_public"
    }

    var reader: Reader {
        Reader(userID: userID.uuidString.lowercased(), username: username, isPublic: isPublic)
    }
}

nonisolated private struct SearchParams: Encodable, Sendable {
    let prefix: String
}

/// Friends on Supabase. Who can ask whom, and who can read whose shelves, is decided by the
/// database's row-level security, not by this code: a request can only be sent as yourself,
/// only the person it was sent to can accept it, and shelves are only returned for friends and
/// public accounts.
final class SupabaseSocialService: SocialService {
    private let client: SupabaseClient
    private let shelvesRemote: SupabaseBookshelfRemote

    init(client: SupabaseClient, shelves: SupabaseBookshelfRemote) {
        self.client = client
        shelvesRemote = shelves
    }

    // MARK: Reading

    func connections() async throws -> Connections {
        try await RemoteFailure.perform {
            let me = try await signedInUserID()

            // Row-level security only returns friendships the reader is part of.
            let rows: [FriendshipRow] = try await client.from("friendships").select().execute().value
            let otherIDs = Set(rows.map { $0.requesterID == me ? $0.addresseeID : $0.requesterID })
            guard !otherIDs.isEmpty else { return Connections() }

            let profiles: [ProfileSummaryRow] = try await client.from("profiles")
                .select("user_id, username, is_public")
                .in("user_id", values: otherIDs.map(\.uuidString))
                .execute()
                .value
            let byID = Dictionary(uniqueKeysWithValues: profiles.map { ($0.userID, $0.reader) })

            var connections = Connections()
            for row in rows {
                let isIncoming = row.addresseeID == me
                guard let reader = byID[isIncoming ? row.requesterID : row.addresseeID] else { continue }
                switch (row.status, isIncoming) {
                case ("accepted", _): connections.friends.append(reader)
                case ("pending", true): connections.incoming.append(reader)
                case ("pending", false): connections.outgoing.append(reader)
                default: break
                }
            }
            return connections
        }
    }

    func search(prefix: String) async throws -> [Reader] {
        try await RemoteFailure.perform {
            _ = try await signedInUserID()
            let rows: [ProfileSummaryRow] = try await client
                .rpc("search_usernames", params: SearchParams(prefix: prefix))
                .execute()
                .value
            return rows.map(\.reader)
        }
    }

    func shelves(of reader: Reader) async throws -> ReaderShelves {
        try await shelvesRemote.fetchReaderShelves(ownerID: reader.userID)
    }

    // MARK: Requests

    func sendRequest(to reader: Reader) async throws {
        try await RemoteFailure.perform {
            let me = try await signedInUserID()
            try await client.from("friendships")
                .insert(NewFriendship(requesterID: me, addresseeID: try uuid(of: reader)))
                .execute()
        }
    }

    func cancelRequest(to reader: Reader) async throws {
        try await RemoteFailure.perform {
            let me = try await signedInUserID()
            try await client.from("friendships")
                .delete()
                .eq("requester_id", value: me.uuidString)
                .eq("addressee_id", value: try uuid(of: reader).uuidString)
                .eq("status", value: "pending")
                .execute()
        }
    }

    func accept(_ reader: Reader) async throws {
        try await RemoteFailure.perform {
            let me = try await signedInUserID()
            let updated: [FriendshipRow] = try await client.from("friendships")
                .update(AcceptPatch())
                .eq("requester_id", value: try uuid(of: reader).uuidString)
                .eq("addressee_id", value: me.uuidString)
                .eq("status", value: "pending")
                .select()
                .execute()
                .value
            // Nothing changed: they took the request back, or it was already answered.
            guard !updated.isEmpty else {
                throw RemoteFailure.rejected("@\(reader.username) is no longer asking to be friends.")
            }
        }
    }

    func decline(_ reader: Reader) async throws {
        try await RemoteFailure.perform {
            let me = try await signedInUserID()
            try await client.from("friendships")
                .delete()
                .eq("requester_id", value: try uuid(of: reader).uuidString)
                .eq("addressee_id", value: me.uuidString)
                .eq("status", value: "pending")
                .execute()
        }
    }

    func unfriend(_ reader: Reader) async throws {
        try await RemoteFailure.perform {
            let me = try await signedInUserID().uuidString
            let them = try uuid(of: reader).uuidString
            // The friendship is one row, whichever of the two asked first.
            try await client.from("friendships")
                .delete()
                .or("and(requester_id.eq.\(me),addressee_id.eq.\(them)),and(requester_id.eq.\(them),addressee_id.eq.\(me))")
                .eq("status", value: "accepted")
                .execute()
        }
    }

    // MARK: Helpers

    private func signedInUserID() async throws -> UUID {
        guard client.auth.currentSession != nil else { throw RemoteFailure.notSignedIn }
        // Asking for the session (not just the cached one) renews an expired token first.
        return try await client.auth.session.user.id
    }

    private func uuid(of reader: Reader) throws -> UUID {
        guard let id = UUID(uuidString: reader.userID) else {
            throw RemoteFailure.rejected("That reader couldn't be found.")
        }
        return id
    }
}
