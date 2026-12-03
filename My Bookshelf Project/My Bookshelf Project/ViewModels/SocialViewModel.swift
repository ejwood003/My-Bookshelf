import Foundation
import Observation

/// The Friends tab: finding people, answering requests, and who can see whose shelves.
///
/// Friendships live on the server. A button shows its result straight away and is sent in the
/// background; if the server refuses it, the lists go back and a message says why.
@Observable
final class SocialViewModel {
    static let minimumSearchLength = 2
    static let maximumResults = 20

    var query = ""
    var toast: ToastMessage?

    private(set) var friends: [Reader] = []
    private(set) var incomingRequests: [Reader] = []
    private(set) var outgoingRequests: [Reader] = []

    /// People matching what was typed in the search field.
    private(set) var results: [Reader] = []
    private(set) var isSearchLoading = false
    private(set) var searchError: String?
    /// The text `results` answers, so "no readers found" is never shown for text still being searched.
    private(set) var searchedQuery = ""

    /// True while the friends and requests are being fetched.
    private(set) var isRefreshing = false
    /// Why the friends and requests couldn't be fetched.
    private(set) var connectionsError: String?

    @ObservationIgnored private let service: SocialService
    /// Everyone seen so far, so a person stays open on screen after the list they came from changes.
    @ObservationIgnored private var known: [Reader.ID: Reader] = [:]
    /// The signed-in reader, who never shows up in their own lists.
    @ObservationIgnored private var currentUsername: String?
    /// Bumps when the account changes, so answers to old requests are ignored.
    @ObservationIgnored private var generation = 0
    /// Changes sent to the server and not yet answered. Refreshing waits for them, so a refresh
    /// can't undo a button that was just pressed.
    @ObservationIgnored private var changesInFlight = 0

    init(service: SocialService = PreviewSocialService()) {
        self.service = service
    }

    // MARK: Reading

    var trimmedQuery: String {
        query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    var isSearching: Bool { trimmedQuery.count >= Self.minimumSearchLength }

    /// True once the search for exactly what is typed has finished.
    var hasSearchAnswer: Bool { isSearching && !isSearchLoading && searchedQuery == trimmedQuery }

    func reader(withID id: Reader.ID) -> Reader? {
        known[id]
    }

    func relationship(with reader: Reader) -> Relationship {
        if friends.contains(where: { $0.id == reader.id }) { return .friend }
        if incomingRequests.contains(where: { $0.id == reader.id }) { return .incomingRequest }
        if outgoingRequests.contains(where: { $0.id == reader.id }) { return .outgoingRequest }
        return .none
    }

    /// Friends can always see each other's shelves. Anyone else only sees a public account's.
    func canViewShelves(of reader: Reader) -> Bool {
        reader.isPublic || relationship(with: reader) == .friend
    }

    /// Their books and Collection shelves, fetched when the reader opens them.
    func shelves(of reader: Reader) async throws -> ReaderShelves {
        try await service.shelves(of: reader)
    }

    // MARK: Loading

    /// Fetches the reader's friends and requests. Called on sign-in, when the tab opens, when the
    /// app comes back to the front and on pull-to-refresh.
    func refresh() async {
        guard changesInFlight == 0, !isRefreshing else { return }
        let startedFor = generation
        isRefreshing = true
        defer { if startedFor == generation { isRefreshing = false } }

        do {
            let connections = try await service.connections()
            guard startedFor == generation, changesInFlight == 0 else { return }
            friends = connections.friends.sorted { $0.username < $1.username }
            incomingRequests = connections.incoming.sorted { $0.username < $1.username }
            outgoingRequests = connections.outgoing.sorted { $0.username < $1.username }
            remember(friends + incomingRequests + outgoingRequests)
            connectionsError = nil
        } catch {
            guard startedFor == generation else { return }
            connectionsError = error.localizedDescription
        }
    }

    /// Searches for what is typed. The Friends tab calls this after a short pause in typing.
    func search() async {
        let text = trimmedQuery
        guard isSearching else {
            results = []
            searchError = nil
            isSearchLoading = false
            return
        }

        let startedFor = generation
        isSearchLoading = true
        defer { if text == trimmedQuery, startedFor == generation { isSearchLoading = false } }

        do {
            let found = try await service.search(prefix: text)
            guard startedFor == generation, text == trimmedQuery else { return }
            results = found.prefix(Self.maximumResults).map { $0 }
            remember(results)
            searchedQuery = text
            searchError = nil
        } catch is CancellationError {
            return
        } catch {
            guard startedFor == generation, text == trimmedQuery else { return }
            results = []
            searchedQuery = text
            searchError = error.localizedDescription
        }
    }

    // MARK: Actions

    func sendRequest(to reader: Reader) {
        guard reader.username != currentUsername, relationship(with: reader) == .none else { return }
        change(
            ToastMessage(text: "Friend request sent to @\(reader.username)", systemImage: "paperplane.fill"),
            failure: "Couldn't send the request to @\(reader.username).",
            apply: { outgoingRequests = insert(reader, into: outgoingRequests) },
            send: { [service] in try await service.sendRequest(to: reader) }
        )
    }

    func cancelRequest(to reader: Reader) {
        change(
            ToastMessage(text: "Request to @\(reader.username) cancelled", systemImage: "xmark.circle.fill"),
            failure: "Couldn't cancel the request.",
            apply: { outgoingRequests.removeAll { $0.id == reader.id } },
            send: { [service] in try await service.cancelRequest(to: reader) }
        )
    }

    func accept(_ reader: Reader) {
        guard incomingRequests.contains(where: { $0.id == reader.id }) else { return }
        change(
            ToastMessage(text: "You and @\(reader.username) are now friends", systemImage: "person.2.fill"),
            failure: "Couldn't accept the request.",
            apply: {
                incomingRequests.removeAll { $0.id == reader.id }
                friends = insert(reader, into: friends)
            },
            send: { [service] in try await service.accept(reader) }
        )
    }

    /// A declined request just disappears. The other person isn't told and can ask again.
    func decline(_ reader: Reader) {
        change(
            nil,
            failure: "Couldn't decline the request.",
            apply: { incomingRequests.removeAll { $0.id == reader.id } },
            send: { [service] in try await service.decline(reader) }
        )
    }

    /// Ends the friendship for both people straight away.
    func unfriend(_ reader: Reader) {
        change(
            ToastMessage(text: "You're no longer friends with @\(reader.username)", systemImage: "person.fill.xmark"),
            failure: "Couldn't unfriend @\(reader.username).",
            apply: { friends.removeAll { $0.id == reader.id } },
            send: { [service] in try await service.unfriend(reader) }
        )
    }

    // MARK: Signing in and out

    /// Clears everything belonging to the last reader, then (if someone signed in) loads theirs.
    func reset(for username: String?) {
        generation += 1
        currentUsername = username
        friends = []
        incomingRequests = []
        outgoingRequests = []
        results = []
        known = [:]
        query = ""
        searchedQuery = ""
        searchError = nil
        connectionsError = nil
        isSearchLoading = false
        isRefreshing = false
        changesInFlight = 0
        toast = nil

        if username != nil {
            // If the reader signs out before this starts, there is nothing to load.
            let startedFor = generation
            Task { [self] in
                guard startedFor == generation else { return }
                await refresh()
            }
        }
    }

    // MARK: Helpers

    /// Shows `apply` on screen now, sends `send` to the server, and puts the lists back if it fails.
    private func change(
        _ message: ToastMessage?,
        failure: String,
        apply: () -> Void,
        send: @escaping () async throws -> Void
    ) {
        let startedFor = generation
        let before = (friends, incomingRequests, outgoingRequests)
        apply()
        remember(friends + incomingRequests + outgoingRequests)
        if let message { toast = message }

        changesInFlight += 1
        Task { [self] in
            do {
                try await send()
                guard startedFor == generation else { return }
                changesInFlight -= 1
            } catch {
                guard startedFor == generation else { return }
                changesInFlight -= 1
                (friends, incomingRequests, outgoingRequests) = before
                toast = ToastMessage(text: "\(failure) \(error.localizedDescription)", systemImage: "exclamationmark.triangle.fill")
                // Something may have changed on the other side (a request taken back, say).
                await refresh()
            }
        }
    }

    private func insert(_ reader: Reader, into list: [Reader]) -> [Reader] {
        (list.filter { $0.id != reader.id } + [reader]).sorted { $0.username < $1.username }
    }

    private func remember(_ readers: [Reader]) {
        for reader in readers { known[reader.id] = reader }
    }
}
