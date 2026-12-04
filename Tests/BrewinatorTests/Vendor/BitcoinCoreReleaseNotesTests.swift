import Foundation
import Testing

@testable import Brewinator

private let testDatabase = ResolutionDatabase.testDefaults.with(
    bitcoinCoreNotesURLTemplate: "https://example.test/bitcoin/%s/"
)

private func package(version: String = "32.1", kind: PackageKind = .cask) -> OutdatedPackageInfo {
    OutdatedPackageInfo(name: "bitcoin-core", installedVersion: "31.0", currentVersion: version, kind: kind)
}

private let notesURL = URL(string: "https://example.test/bitcoin/32.1/")!

@Suite("BitcoinCoreReleaseNotes")
struct BitcoinCoreReleaseNotesTests {
    @Test("canHandle matches only the bitcoin-core cask")
    func canHandle() {
        let source = BitcoinCoreReleaseNotes(httpFetcher: FakeHTTPFetcher(), database: testDatabase)
        #expect(source.canHandle(package()))
        #expect(!source.canHandle(package(kind: .formula)))
        #expect(!source.canHandle(OutdatedPackageInfo(name: "bitcoin", installedVersion: "1", currentVersion: "2", kind: .cask)))
    }

    @Test("real fixture: notes start at Notable changes, skip the upgrade boilerplate and stop before the credits")
    func realFixtureSucceeds() async throws {
        var fetcher = FakeHTTPFetcher()
        fetcher.respond(to: notesURL, data: try Fixture.data("bitcoin-core-release-notes-sample", extension: "html"), statusCode: 200)
        let source = BitcoinCoreReleaseNotes(httpFetcher: fetcher, database: testDatabase)

        let result = await source.fetch(package())
        guard case .success(let notes) = result else {
            Issue.record("expected success, got \(result)")
            return
        }
        #expect(notes.markdown.contains("### Bitcoin Core 32.1"))
        #expect(notes.markdown.contains("Notable changes"))
        #expect(notes.markdown.contains("P2P and network changes"))
        #expect(notes.markdown.contains("PoW defenses"))
        #expect(!notes.markdown.contains("How to Upgrade"))
        #expect(!notes.markdown.contains("Credits"))
        #expect(!notes.markdown.contains("Transifex"))
        #expect(notes.markdown.contains("[Full release notes](\(notesURL.absoluteString))"))
    }

    @Test("a 404 is a cacheable stub - a version with no page never gets one")
    func notFoundIsCacheableStub() async {
        var fetcher = FakeHTTPFetcher()
        fetcher.respond(to: notesURL, data: Data(), statusCode: 404)
        let source = BitcoinCoreReleaseNotes(httpFetcher: fetcher, database: testDatabase)

        let result = await source.fetch(package())
        guard case .success(let notes) = result else {
            Issue.record("expected success, got \(result)")
            return
        }
        #expect(notes.markdown.contains("published no release page"))
        #expect(notes.markdown.contains(notesURL.absoluteString))
    }

    @Test("a 200 page with no article is a cacheable stub")
    func noArticleIsStub() async {
        var fetcher = FakeHTTPFetcher()
        fetcher.respond(to: notesURL, string: "<html><body><p>Nothing here.</p></body></html>", statusCode: 200)
        let source = BitcoinCoreReleaseNotes(httpFetcher: fetcher, database: testDatabase)

        let result = await source.fetch(package())
        guard case .success(let notes) = result else {
            Issue.record("expected success, got \(result)")
            return
        }
        #expect(notes.markdown.contains("No release notes found"))
    }

    @Test("a server error is transient")
    func serverErrorIsTransient() async {
        var fetcher = FakeHTTPFetcher()
        fetcher.respond(to: notesURL, data: Data(), statusCode: 503)
        let source = BitcoinCoreReleaseNotes(httpFetcher: fetcher, database: testDatabase)

        let result = await source.fetch(package())
        guard case .failure = result else {
            Issue.record("expected failure, got \(result)")
            return
        }
    }
}
