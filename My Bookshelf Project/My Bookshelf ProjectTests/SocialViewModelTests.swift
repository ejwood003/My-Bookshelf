import Foundation
import Testing
#if canImport(My_Bookshelf_Project)
@testable import My_Bookshelf_Project
#else
@testable import App
#endif

/// The Friends tab: buttons show their result at once, and go back if the server refuses.
@MainActor
struct SocialViewModelTests {
    private let ann = makeReader("ann")
    private let ben = makeReader("ben")
    private let cy = makeReader("cy", isPublic: true)

    /// A signed-in "me" whose friends and requests have been loaded.
    private func makeSocial(
        friends: [Reader] = [], incoming: [Reader] = [], outgoing: [Reader] = [],
        searchable: [Reader] = []
    ) async -> (social: SocialViewModel, service: FakeSocial) {
        let service = FakeSocial()
        service.current = Connections(friends: friends, incoming: incoming, outgoing: outgoing)
        service.searchable = searchable
        let social = SocialViewModel(service: service)
        social.reset(for: "me")
        await settle()
        return (social, service)
    }

    @Test func signingInLoadsFriendsAndRequestsSortedByName() async {
        let (social, _) = await makeSocial(friends: [ben, ann], incoming: [cy])
        #expect(social.friends.map(\.username) == ["ann", "ben"])
        #expect(social.incomingRequests.map(\.username) == ["cy"])
        #expect(social.outgoingRequests.isEmpty)
        #expect(social.connectionsError == nil)
    }

    @Test func aFailedRefreshKeepsWhatWasThereAndSaysWhy() async {
        let (social, service) = await makeSocial(friends: [ann])
        service.failingConnections = true
        await social.refresh()
        #expect(social.friends.map(\.username) == ["ann"])
        #expect(social.connectionsError != nil)
    }

    @Test func relationshipsAreWorkedOutFromTheLists() async {
        let (social, _) = await makeSocial(friends: [ann], incoming: [ben], outgoing: [cy])
        #expect(social.relationship(with: ann) == .friend)
        #expect(social.relationship(with: ben) == .incomingRequest)
        #expect(social.relationship(with: cy) == .outgoingRequest)
        #expect(social.relationship(with: makeReader("zed")) == .none)
    }

    @Test func privateShelvesAreOnlyOpenToFriends() async {
        let (social, _) = await makeSocial(friends: [ann])
        #expect(social.canViewShelves(of: ann))                        // friend, private
        #expect(social.canViewShelves(of: cy))                         // stranger, public
        #expect(!social.canViewShelves(of: ben))                       // stranger, private
    }

    // MARK: Searching

    @Test func searchWaitsForTwoLettersAndIgnoresCase() async {
        let (social, service) = await makeSocial(searchable: [ann, ben])
        social.query = "a"
        await social.search()
        #expect(service.searches.isEmpty)
        #expect(social.results.isEmpty)

        social.query = "  AN "
        await social.search()
        #expect(service.searches == ["an"])
        #expect(social.results.map(\.username) == ["ann"])
        #expect(social.hasSearchAnswer)
    }

    @Test func searchShowsAtMostTwentyPeople() async {
        let many = (0..<30).map { makeReader(String(format: "user%02d", $0)) }
        let (social, _) = await makeSocial(searchable: many)
        social.query = "user"
        await social.search()
        #expect(social.results.count == SocialViewModel.maximumResults)
    }

    @Test func clearingTheBoxClearsTheResults() async {
        let (social, _) = await makeSocial(searchable: [ann])
        social.query = "an"
        await social.search()
        social.query = ""
        await social.search()
        #expect(social.results.isEmpty)
        #expect(!social.hasSearchAnswer)
    }

    @Test func aFailedSearchSaysSo() async {
        let (social, service) = await makeSocial(searchable: [ann])
        service.failingSearch = true
        social.query = "an"
        await social.search()
        #expect(social.results.isEmpty)
        #expect(social.searchError != nil)
    }

    // MARK: Buttons

    @Test func sendingARequestShowsAtOnceAndIsSent() async {
        let (social, service) = await makeSocial()
        social.sendRequest(to: ann)
        #expect(social.relationship(with: ann) == .outgoingRequest)
        #expect(social.toast?.text.contains("@ann") == true)
        await settle()
        #expect(service.calls.contains("send:ann"))
    }

    @Test func youCannotAskYourselfOrSomeoneTwice() async {
        let (social, service) = await makeSocial(outgoing: [ann])
        social.sendRequest(to: ann)                          // already asked
        social.sendRequest(to: makeReader("me"))             // yourself
        await settle()
        #expect(!service.calls.contains { $0.hasPrefix("send:") })
    }

    @Test func aRefusedRequestIsTakenBackAndExplained() async {
        let (social, service) = await makeSocial()
        service.failing = ["send"]
        social.sendRequest(to: ann)
        await settle()

        #expect(social.relationship(with: ann) == .none)
        #expect(social.toast?.text.contains("Couldn't send") == true)
    }

    @Test func cancellingARequestRemovesIt() async {
        let (social, service) = await makeSocial(outgoing: [ann])
        social.cancelRequest(to: ann)
        #expect(social.outgoingRequests.isEmpty)
        await settle()
        #expect(service.calls.contains("cancel:ann"))
    }

    @Test func acceptingMakesAFriend() async {
        let (social, service) = await makeSocial(incoming: [ann])
        social.accept(ann)
        #expect(social.relationship(with: ann) == .friend)
        #expect(social.incomingRequests.isEmpty)
        await settle()
        #expect(service.calls.contains("accept:ann"))
    }

    @Test func aRefusedAcceptPutsTheRequestBack() async {
        let (social, service) = await makeSocial(incoming: [ann])
        service.failing = ["accept"]
        social.accept(ann)
        await settle()
        #expect(social.toast?.text.contains("Couldn't accept") == true)
        #expect(social.friends.isEmpty)
        #expect(social.incomingRequests.map(\.username) == ["ann"])
    }

    @Test func acceptingSomeoneWhoNeverAskedDoesNothing() async {
        let (social, service) = await makeSocial()
        social.accept(ann)
        await settle()
        #expect(!service.calls.contains("accept:ann"))
        #expect(social.friends.isEmpty)
    }

    @Test func decliningJustRemovesTheRequestQuietly() async {
        let (social, service) = await makeSocial(incoming: [ann])
        social.decline(ann)
        #expect(social.incomingRequests.isEmpty)
        #expect(social.toast == nil)
        await settle()
        #expect(service.calls.contains("decline:ann"))
    }

    @Test func unfriendingRemovesTheFriend() async {
        let (social, service) = await makeSocial(friends: [ann])
        social.unfriend(ann)
        #expect(social.friends.isEmpty)
        await settle()
        #expect(service.calls.contains("unfriend:ann"))
        #expect(!social.canViewShelves(of: ann))
    }

    @Test func aPersonStaysOpenOnScreenAfterTheirListChanges() async {
        let (social, _) = await makeSocial(friends: [ann])
        social.unfriend(ann)
        #expect(social.reader(withID: ann.id)?.username == "ann")
    }

    // MARK: Accounts

    @Test func signingOutForgetsEveryone() async {
        let (social, _) = await makeSocial(friends: [ann], incoming: [ben])
        social.query = "an"
        social.reset(for: nil)
        #expect(social.friends.isEmpty)
        #expect(social.incomingRequests.isEmpty)
        #expect(social.query.isEmpty)
        #expect(social.reader(withID: ann.id) == nil)
    }

    @Test func theNextAccountNeverSeesAnAnswerMeantForTheLastOne() async {
        let service = FakeSocial()
        service.current = Connections(friends: [ann], incoming: [], outgoing: [])
        let social = SocialViewModel(service: service)
        social.reset(for: "first")
        social.reset(for: nil)          // signed out before the answer came back
        await settle()
        #expect(social.friends.isEmpty)
    }

    @Test func openingAnotherReadersShelvesAsksTheService() async throws {
        let (social, service) = await makeSocial(friends: [ann])
        service.shelvesByUser[ann.userID] = ReaderShelves(books: [makeBook("x", status: .finished)], collections: [])
        let shelves = try await social.shelves(of: ann)
        #expect(shelves.books.map(\.id) == ["x"])
    }
}
