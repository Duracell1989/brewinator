import Foundation
import Testing

@testable import Brewinator

private let testDatabase = ResolutionDatabase.testDefaults
private let newsURL = URL(string: "https://example.test/mpg123/news")!

private func package(version: String = "1.34.0", kind: PackageKind = .formula) -> OutdatedPackageInfo {
    OutdatedPackageInfo(name: "mpg123", installedVersion: "1.33.7", currentVersion: version, kind: kind)
}

@Suite("MPG123News")
struct MPG123NewsTests {
    @Test("canHandle matches only the mpg123 formula")
    func canHandle() {
        let source = MPG123News(httpFetcher: FakeHTTPFetcher(), database: testDatabase)
        #expect(source.canHandle(package()))
        #expect(!source.canHandle(package(kind: .cask)))
        #expect(!source.canHandle(OutdatedPackageInfo(name: "mpg123-plugins", installedVersion: "1", currentVersion: "2", kind: .formula)))
    }

    @Test("real fixture: the entry for the target version is extracted with its date, the neighbours and the download footer are not")
    func realFixtureSucceeds() async throws {
        var fetcher = FakeHTTPFetcher()
        fetcher.respond(to: newsURL, data: try Fixture.data("mpg123-news-sample", extension: "html"), statusCode: 200)
        let source = MPG123News(httpFetcher: fetcher, database: testDatabase)

        let result = await source.fetch(package())
        guard case .success(let notes) = result else {
            Issue.record("expected success, got \(result)")
            return
        }
        #expect(notes.markdown.contains("### mpg123 1.34.0 (2026-12-04)"))
        #expect(notes.markdown.contains("Parse ID3v2 URL frames"))
        #expect(!notes.markdown.contains("avoid possibly dangerous runtime NEON check"))
        #expect(!notes.markdown.contains("Head over to"))
        #expect(notes.markdown.contains("[Full news archive](\(newsURL.absoluteString)#2026-12-04)"))
    }

    @Test("each bullet carries its own text, with no bare dash line above it")
    func bulletsAreNotSplit() async throws {
        var fetcher = FakeHTTPFetcher()
        fetcher.respond(to: newsURL, data: try Fixture.data("mpg123-news-sample", extension: "html"), statusCode: 200)
        let source = MPG123News(httpFetcher: fetcher, database: testDatabase)

        let result = await source.fetch(package())
        guard case .success(let notes) = result else {
            Issue.record("expected success, got \(result)")
            return
        }
        let lines = notes.markdown.components(separatedBy: "\n")
        #expect(!lines.contains { $0.trimmingCharacters(in: .whitespaces) == "-" })
        #expect(lines.contains { $0.contains("out123: Report filter setup for --verbose.") && $0.hasPrefix("-") })
    }

    @Test("a version that is a prefix of another entry's does not match it")
    func exactVersionOnly() async throws {
        var fetcher = FakeHTTPFetcher()
        fetcher.respond(to: newsURL, data: try Fixture.data("mpg123-news-sample", extension: "html"), statusCode: 200)
        let source = MPG123News(httpFetcher: fetcher, database: testDatabase)

        let result = await source.fetch(package(version: "1.33"))
        guard case .success(let notes) = result else {
            Issue.record("expected success, got \(result)")
            return
        }
        #expect(notes.markdown.contains("No news entry found for 1.33"))
    }

    @Test("a version with no entry is a cacheable stub naming the archive")
    func missingEntryIsStub() async throws {
        var fetcher = FakeHTTPFetcher()
        fetcher.respond(to: newsURL, data: try Fixture.data("mpg123-news-sample", extension: "html"), statusCode: 200)
        let source = MPG123News(httpFetcher: fetcher, database: testDatabase)

        let result = await source.fetch(package(version: "9.9.9"))
        guard case .success(let notes) = result else {
            Issue.record("expected success, got \(result)")
            return
        }
        #expect(notes.markdown.contains("No news entry found for 9.9.9"))
        #expect(notes.markdown.contains(newsURL.absoluteString))
    }

    @Test("a non-200 status is transient")
    func serverErrorIsTransient() async {
        var fetcher = FakeHTTPFetcher()
        fetcher.respond(to: newsURL, data: Data(), statusCode: 503)
        let source = MPG123News(httpFetcher: fetcher, database: testDatabase)

        let result = await source.fetch(package())
        guard case .failure = result else {
            Issue.record("expected failure, got \(result)")
            return
        }
    }
}
