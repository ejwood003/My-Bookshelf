import Foundation
import Testing
#if canImport(My_Bookshelf_Project)
@testable import My_Bookshelf_Project
#else
@testable import App
#endif

/// Signing in and out, creating an account, and a new account's first choice.
@MainActor
struct SessionViewModelTests {
    private func makeSession(
        auth: FakeAuth? = nil,
        remote: FakeRemote? = nil
    ) -> (session: SessionViewModel, auth: FakeAuth, remote: FakeRemote, shelf: BookshelfViewModel) {
        let auth = auth ?? FakeAuth()
        let remote = remote ?? FakeRemote()
        let shelf = BookshelfViewModel(remote: remote, cache: { _ in InMemoryBookshelfRepository() })
        let social = SocialViewModel(service: FakeSocial())
        let session = SessionViewModel(service: auth, shelf: shelf, social: social)
        return (session, auth, remote, shelf)
    }

    @Test func openingTheAppWithNoSavedSessionShowsSignIn() async {
        let (session, _, _, _) = makeSession()
        await session.restore()
        #expect(session.phase == .signedOut)
    }

    @Test func openingTheAppWithASavedSessionSkipsSignIn() async {
        let auth = FakeAuth()
        auth.restored = auth.profile
        var stored = Bookshelf.empty()
        stored.books = [makeBook("a")]
        let remote = FakeRemote()
        remote.stored = stored

        let (session, _, _, shelf) = makeSession(auth: auth, remote: remote)
        await session.restore()

        #expect(session.isSignedIn)
        #expect(session.username == "reader")
        #expect(shelf.books.count == 1)   // the shelf is there before the app appears
    }

    @Test func signInChecksTheFormBeforeAskingTheServer() async {
        let (session, auth, _, _) = makeSession()
        #expect(await session.signIn(email: "nope", password: "x") != nil)
        #expect(await session.signIn(email: "a@b.co", password: "") != nil)
        #expect(auth.calls.isEmpty)
        #expect(!session.isSignedIn)
    }

    @Test func aGoodSignInShowsTheApp() async {
        let (session, _, _, _) = makeSession()
        #expect(await session.signIn(email: "reader@example.com", password: "password1") == nil)
        #expect(session.isSignedIn)
        #expect(session.email == "reader@example.com")
    }

    @Test func aBadSignInReportsTheReason() async {
        let auth = FakeAuth()
        auth.signInFailure = .invalidCredentials
        let (session, _, _, _) = makeSession(auth: auth)
        let message = await session.signIn(email: "reader@example.com", password: "wrong-pass")
        #expect(message == AuthFailure.invalidCredentials.localizedDescription)
        #expect(!session.isSignedIn)
        #expect(!session.isWorking)
    }

    @Test func registeringChecksEveryFieldFirst() async {
        let (session, auth, _, _) = makeSession()
        #expect(await session.register(username: "ab", email: "a@b.co", password: "password1") != nil)
        #expect(await session.register(username: "good_name", email: "nope", password: "password1") != nil)
        #expect(await session.register(username: "good_name", email: "a@b.co", password: "short") != nil)
        #expect(auth.calls.isEmpty)
    }

    @Test func aTakenUsernameIsReportedBeforeAnythingIsCreated() async {
        let (session, auth, _, _) = makeSession()
        let message = await session.register(username: "Taken", email: "a@b.co", password: "password1")
        #expect(message == AuthFailure.usernameTaken.localizedDescription)
        #expect(!auth.calls.contains("signUp"))
    }

    @Test func registeringCreatesTheAccountAndLeavesTheFirstChoiceOpen() async {
        let (session, auth, _, _) = makeSession()
        #expect(await session.register(username: "Fresh_Name", email: "a@b.co", password: "password1") == nil)
        #expect(auth.calls == ["signUp"])
        #expect(session.isSignedIn)
        #expect(session.username == "fresh_name")
        #expect(!session.hasChosenStart)
    }

    @Test func liveUsernameFeedback() async {
        let (session, _, _, _) = makeSession()
        #expect(await session.usernameStatus(for: "   ") == .idle)
        #expect(await session.usernameStatus(for: "a") == .invalid(SignUpRules.usernameProblem("a")!))
        #expect(await session.usernameStatus(for: "taken") == .taken)
        #expect(await session.usernameStatus(for: "free_name") == .available)
    }

    // MARK: First run

    private func newAccount() -> FakeAuth {
        let auth = FakeAuth()
        auth.profile.firstRunDone = false
        return auth
    }

    @Test func startingWithTheSampleShelfSavesTheBooksThenMarksTheChoiceDone() async {
        let (session, auth, remote, shelf) = makeSession(auth: newAccount())
        _ = await session.signIn(email: "reader@example.com", password: "password1")
        #expect(!session.hasChosenStart)

        #expect(await session.chooseSampleShelf() == nil)
        #expect(session.hasChosenStart)
        #expect(shelf.books.count == 21)
        #expect(remote.inserted.first?.count == 21)
        #expect(auth.calls.last == "markFirstRunDone")
    }

    @Test func ifTheSampleBooksCannotBeSavedTheChoiceStaysOpen() async {
        let remote = FakeRemote()
        remote.failing = ["insert"]
        let (session, auth, _, shelf) = makeSession(auth: newAccount(), remote: remote)
        _ = await session.signIn(email: "reader@example.com", password: "password1")

        let message = await session.chooseSampleShelf()
        #expect(message?.contains("Couldn't save the sample books") == true)
        #expect(!session.hasChosenStart)
        #expect(!auth.calls.contains("markFirstRunDone"))
        #expect(shelf.books.isEmpty)
    }

    @Test func startingEmptyJustMarksTheChoiceDone() async {
        let (session, auth, remote, shelf) = makeSession(auth: newAccount())
        _ = await session.signIn(email: "reader@example.com", password: "password1")

        #expect(await session.chooseEmptyShelf() == nil)
        #expect(session.hasChosenStart)
        #expect(shelf.books.isEmpty)
        #expect(remote.inserted.isEmpty)
        #expect(auth.calls.last == "markFirstRunDone")
    }

    @Test func ifTheChoiceCannotBeSavedItIsReportedAndStaysOpen() async {
        let auth = newAccount()
        auth.markDoneFailure = .offline
        let (session, _, _, _) = makeSession(auth: auth)
        _ = await session.signIn(email: "reader@example.com", password: "password1")
        #expect(await session.chooseEmptyShelf() != nil)
        #expect(!session.hasChosenStart)
    }

    // MARK: Privacy

    @Test func thePrivacySettingChangesAtOnce() async {
        let (session, _, _, _) = makeSession()
        _ = await session.signIn(email: "reader@example.com", password: "password1")
        #expect(!session.isPublic)
        await session.setPublic(true)
        #expect(session.isPublic)
        #expect(session.settingsError == nil)
    }

    @Test func aRefusedPrivacyChangeGoesBack() async {
        let auth = FakeAuth()
        auth.publicFailure = .offline
        let (session, _, _, _) = makeSession(auth: auth)
        _ = await session.signIn(email: "reader@example.com", password: "password1")
        await session.setPublic(true)
        #expect(!session.isPublic)
        #expect(session.settingsError != nil)
    }

    // MARK: Signing out

    @Test func signingOutSendsPendingChangesFirstThenClearsEverything() async {
        let auth = FakeAuth()
        var stored = Bookshelf.empty()
        stored.books = [makeBook("r1", status: .currentlyReading, pages: 200, page: 10)]
        let remote = FakeRemote()
        remote.stored = stored

        let (session, _, _, shelf) = makeSession(auth: auth, remote: remote)
        _ = await session.signIn(email: "reader@example.com", password: "password1")
        shelf.recordPage(50, for: "r1")
        await session.signOut()

        #expect(remote.calls.contains("update:r1"))        // sent before the session ended
        #expect(auth.calls.last == "signOut")
        #expect(session.phase == .signedOut)
        #expect(session.profile == nil)
        #expect(shelf.books.isEmpty)
    }

    // MARK: Deleting the account

    @Test func deletingTheAccountErasesItAndReturnsToSignIn() async {
        let auth = FakeAuth()
        var stored = Bookshelf.empty()
        stored.books = [makeBook("a")]
        let remote = FakeRemote()
        remote.stored = stored

        let (session, _, _, shelf) = makeSession(auth: auth, remote: remote)
        _ = await session.signIn(email: "reader@example.com", password: "password1")
        #expect(shelf.books.count == 1)

        #expect(await session.deleteAccount(password: "password1") == nil)
        #expect(auth.calls.last == "deleteAccount")
        #expect(session.isSignedIn)          // the screen hasn't moved yet: the sheet closes first

        session.finishAccountDeletion()
        session.finishAccountDeletion()      // harmless the second time
        #expect(session.phase == .signedOut)
        #expect(session.profile == nil)
        #expect(shelf.books.isEmpty)      // nothing of the account stays on this device
    }

    @Test func deletingNeedsAPassword() async {
        let (session, auth, _, _) = makeSession()
        _ = await session.signIn(email: "reader@example.com", password: "password1")

        #expect(await session.deleteAccount(password: "") != nil)
        #expect(!auth.calls.contains("deleteAccount"))   // the server wasn't even asked
        #expect(session.isSignedIn)
    }

    @Test func aWrongPasswordKeepsTheAccountAndTheShelf() async {
        let auth = FakeAuth()
        auth.deleteFailure = .invalidCredentials
        var stored = Bookshelf.empty()
        stored.books = [makeBook("a")]
        let remote = FakeRemote()
        remote.stored = stored

        let (session, _, _, shelf) = makeSession(auth: auth, remote: remote)
        _ = await session.signIn(email: "reader@example.com", password: "password1")

        let message = await session.deleteAccount(password: "wrong")

        #expect(message == AuthFailure.invalidCredentials.localizedDescription)
        #expect(session.isSignedIn)
        #expect(session.profile != nil)
        #expect(shelf.books.count == 1)
    }

    @Test func aFailedDeleteCanBeTriedAgain() async {
        let auth = FakeAuth()
        auth.deleteFailure = .offline
        let (session, _, _, _) = makeSession(auth: auth)
        _ = await session.signIn(email: "reader@example.com", password: "password1")

        #expect(await session.deleteAccount(password: "password1") != nil)
        #expect(!session.isWorking)

        auth.deleteFailure = nil
        #expect(await session.deleteAccount(password: "password1") == nil)
        session.finishAccountDeletion()
        #expect(session.phase == .signedOut)
    }

    @Test func finishingWithoutADeleteDoesNothing() async {
        let (session, _, _, _) = makeSession()
        _ = await session.signIn(email: "reader@example.com", password: "password1")
        session.finishAccountDeletion()
        #expect(session.isSignedIn)
    }

    // MARK: Changing the password

    @Test func aPasswordChangeGoesToTheServer() async {
        let (session, auth, _, _) = makeSession()
        _ = await session.signIn(email: "reader@example.com", password: "oldpassword")

        let message = await session.changePassword(current: "oldpassword", new: "newpassword", confirm: "newpassword")

        #expect(message == nil)
        #expect(auth.lastPasswordChange?.current == "oldpassword")
        #expect(auth.lastPasswordChange?.new == "newpassword")
        #expect(session.isSignedIn)      // stays signed in
    }

    @Test func thePasswordFormIsCheckedBeforeAskingTheServer() async {
        let (session, auth, _, _) = makeSession()
        _ = await session.signIn(email: "reader@example.com", password: "oldpassword")

        #expect(await session.changePassword(current: "", new: "newpassword", confirm: "newpassword") != nil)
        #expect(await session.changePassword(current: "oldpassword", new: "short", confirm: "short") != nil)
        #expect(await session.changePassword(current: "oldpassword", new: "oldpassword", confirm: "oldpassword") != nil)
        #expect(await session.changePassword(current: "oldpassword", new: "newpassword", confirm: "different1") != nil)
        #expect(!auth.calls.contains("changePassword"))
    }

    @Test func aWrongCurrentPasswordIsReportedAndNothingChanges() async {
        let auth = FakeAuth()
        auth.passwordFailure = .invalidCredentials
        let (session, _, _, _) = makeSession(auth: auth)
        _ = await session.signIn(email: "reader@example.com", password: "oldpassword")

        let message = await session.changePassword(current: "nope1234", new: "newpassword", confirm: "newpassword")

        #expect(message == AuthFailure.invalidCredentials.localizedDescription)
        #expect(auth.lastPasswordChange == nil)
        #expect(session.isSignedIn)
        #expect(!session.isWorking)
    }
}
