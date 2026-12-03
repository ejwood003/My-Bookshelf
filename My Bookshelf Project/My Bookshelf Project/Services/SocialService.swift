import Foundation

/// Everyone the signed-in reader is connected to.
struct Connections {
    var friends: [Reader] = []
    /// People who asked to be friends and are waiting for an answer.
    var incoming: [Reader] = []
    /// People the reader asked and is waiting on.
    var outgoing: [Reader] = []
}

/// Friends, friend requests, finding people and reading their shelves, wherever they are kept.
/// Every method throws `RemoteFailure` with a message the reader can act on.
protocol SocialService {
    func connections() async throws -> Connections
    /// Usernames that start with `prefix`, up to 20, never including the signed-in reader.
    func search(prefix: String) async throws -> [Reader]

    func sendRequest(to reader: Reader) async throws
    /// Takes back a request the reader sent.
    func cancelRequest(to reader: Reader) async throws
    func accept(_ reader: Reader) async throws
    /// Turns down a request. The other person isn't told and can ask again.
    func decline(_ reader: Reader) async throws
    /// Ends the friendship for both people.
    func unfriend(_ reader: Reader) async throws

    /// Their books and Collection shelves. The server only answers for friends and public
    /// accounts; for anyone else the result is empty.
    func shelves(of reader: Reader) async throws -> ReaderShelves
}

/// Made-up readers (`FakeReaders`), for previews and the app when no backend is configured.
/// Nothing is stored: the changes last only as long as the app is open.
final class PreviewSocialService: SocialService {
    private var friendIDs = FakeReaders.initialFriends
    private var incomingIDs = FakeReaders.initialIncoming
    private var outgoingIDs = FakeReaders.initialOutgoing

    func connections() async throws -> Connections {
        func readers(_ ids: Set<Reader.ID>) -> [Reader] {
            FakeReaders.directory.filter { ids.contains($0.id) }
        }
        return Connections(
            friends: readers(friendIDs),
            incoming: readers(incomingIDs),
            outgoing: readers(outgoingIDs)
        )
    }

    func search(prefix: String) async throws -> [Reader] {
        FakeReaders.directory.filter { $0.username.hasPrefix(prefix) }.prefix(20).map { $0 }
    }

    func sendRequest(to reader: Reader) async throws { outgoingIDs.insert(reader.id) }
    func cancelRequest(to reader: Reader) async throws { outgoingIDs.remove(reader.id) }

    func accept(_ reader: Reader) async throws {
        incomingIDs.remove(reader.id)
        friendIDs.insert(reader.id)
    }

    func decline(_ reader: Reader) async throws { incomingIDs.remove(reader.id) }
    func unfriend(_ reader: Reader) async throws { friendIDs.remove(reader.id) }

    func shelves(of reader: Reader) async throws -> ReaderShelves {
        FakeReaders.shelves(of: reader.username)
    }
}
