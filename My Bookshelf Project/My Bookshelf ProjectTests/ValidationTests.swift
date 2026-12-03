import Foundation
import Testing
#if canImport(My_Bookshelf_Project)
@testable import My_Bookshelf_Project
#else
@testable import App
#endif

/// What a reader types into the Add Book and sign-up forms, and the backend settings file.
@MainActor
struct ValidationTests {
    // MARK: Add Book

    private func problem(with draft: NewBookDraft) -> String? {
        do {
            _ = try draft.validated()
            return nil
        } catch {
            return String(describing: error)
        }
    }

    private func draft(title: String = "Dune", author: String = "Frank Herbert", pages: Int? = 300) -> NewBookDraft {
        var draft = NewBookDraft()
        draft.title = title
        draft.author = author
        draft.pageCount = pages
        return draft
    }

    @Test func aGoodDraftPasses() {
        #expect(problem(with: draft()) == nil)
    }

    @Test func aBookNeedsATitleAndAnAuthor() {
        #expect(problem(with: draft(title: "   ")) == "missingTitle")
        #expect(problem(with: draft(author: "")) == "missingAuthor")
    }

    @Test func overlongNamesAreRefused() {
        #expect(problem(with: draft(title: String(repeating: "a", count: 201))) == "titleTooLong")
        #expect(problem(with: draft(author: String(repeating: "a", count: 121))) == "authorTooLong")
    }

    @Test func pageCountsOutsideTheLimitsAreRefused() {
        #expect(problem(with: draft(pages: 0)) == "invalidPageCount")
        #expect(problem(with: draft(pages: 10_001)) == "invalidPageCount")
        #expect(problem(with: draft(pages: 1)) == nil)
        #expect(problem(with: draft(pages: 10_000)) == nil)
    }

    @Test func aBlankPageCountMeansTheDefault() throws {
        let clean = try draft(pages: nil).validated()
        #expect(clean.pageCount == Book.defaultPageCount)
    }

    @Test func textIsTrimmedAndCapped() throws {
        var messy = draft(title: "  Dune \n", author: " Frank Herbert ")
        messy.genre = "   "
        messy.blurb = String(repeating: "x", count: 600)
        let clean = try messy.validated()

        #expect(clean.title == "Dune")
        #expect(clean.author == "Frank Herbert")
        #expect(clean.genre == "Unsorted")
        #expect(clean.blurb.count == 500)

        messy.genre = String(repeating: "g", count: 80)
        #expect(try messy.validated().genre.count == 60)
    }

    // MARK: Sign-up

    @Test func usernamesAreLowercasedAndTrimmed() {
        #expect(SignUpRules.normalizedUsername("  MaRia_92 ") == "maria_92")
    }

    @Test func usernameProblems() {
        #expect(SignUpRules.usernameProblem("ab") != nil)
        #expect(SignUpRules.usernameProblem(String(repeating: "a", count: 21)) != nil)
        #expect(SignUpRules.usernameProblem("has space") != nil)
        #expect(SignUpRules.usernameProblem("dash-ed") != nil)
        #expect(SignUpRules.usernameProblem("émile") != nil)
        #expect(SignUpRules.usernameProblem("abc") == nil)
        #expect(SignUpRules.usernameProblem("Maria_92") == nil)
        #expect(SignUpRules.usernameProblem(String(repeating: "a", count: 20)) == nil)
    }

    @Test func emailsAreCheckedForTheBasics() {
        #expect(SignUpRules.isPlausibleEmail("ethan@example.com"))
        #expect(SignUpRules.isPlausibleEmail("  ethan@example.com  "))
        #expect(!SignUpRules.isPlausibleEmail("ethan"))
        #expect(!SignUpRules.isPlausibleEmail("@example.com"))
        #expect(!SignUpRules.isPlausibleEmail("ethan@example"))
        #expect(!SignUpRules.isPlausibleEmail("ethan@example."))
        #expect(!SignUpRules.isPlausibleEmail("et han@example.com"))
    }

    @Test func passwordsNeedEightCharacters() {
        #expect(SignUpRules.minimumPasswordLength == 8)
    }

    // MARK: Backend settings

    private let goodValues = [
        "SUPABASE_URL": "https://abcdefgh.supabase.co",
        "SUPABASE_PUBLISHABLE_KEY": "sb_publishable_abc123",
    ]

    @Test func realSettingsLoad() throws {
        let config = try #require(AppConfig(values: goodValues))
        #expect(config.supabaseURL.host() == "abcdefgh.supabase.co")
        #expect(config.publishableKey == "sb_publishable_abc123")
    }

    @Test func theExampleFileCountsAsNotConfigured() {
        let example = [
            "SUPABASE_URL": "https://YOUR-PROJECT-REF.supabase.co",
            "SUPABASE_PUBLISHABLE_KEY": "sb_publishable_YOUR_KEY_HERE",
        ]
        #expect(AppConfig(values: example) == nil)
    }

    @Test func aSecretKeyIsNeverAccepted() {
        var values = goodValues
        values["SUPABASE_PUBLISHABLE_KEY"] = "sb_secret_abc123"
        #expect(AppConfig(values: values) == nil)
        values["SUPABASE_PUBLISHABLE_KEY"] = "eyJhbGciOiJIUzI1NiJ9.legacy.service-role"
        #expect(AppConfig(values: values) == nil)
    }

    @Test func onlyHTTPSAddressesAreAccepted() {
        var values = goodValues
        values["SUPABASE_URL"] = "http://abcdefgh.supabase.co"
        #expect(AppConfig(values: values) == nil)
        values["SUPABASE_URL"] = "not a url"
        #expect(AppConfig(values: values) == nil)
    }

    @Test func missingSettingsAreRefused() {
        #expect(AppConfig(values: [:]) == nil)
        #expect(AppConfig(values: ["SUPABASE_URL": "https://abcdefgh.supabase.co"]) == nil)
    }
}
