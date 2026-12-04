import Foundation
import Testing

@testable import Brewinator

private let testDatabase = ResolutionDatabase.testDefaults
private let pageURL = URL(string: "https://example.test/logi/releasenotes")!

private func package(version: String = "3.0.1033034", kind: PackageKind = .cask) -> OutdatedPackageInfo {
    OutdatedPackageInfo(name: "logi-options+", installedVersion: "2.9.1013853", currentVersion: version, kind: kind)
}

@Suite("LogiOptionsPlusReleaseNotes")
struct LogiOptionsPlusReleaseNotesTests {
    @Test("canHandle matches only the logi-options+ cask")
    func canHandle() {
        let source = LogiOptionsPlusReleaseNotes(httpFetcher: FakeHTTPFetcher(), database: testDatabase)
        #expect(source.canHandle(package()))
        #expect(!source.canHandle(package(kind: .formula)))
        #expect(!source.canHandle(OutdatedPackageInfo(name: "logitech-options", installedVersion: "1", currentVersion: "2", kind: .cask)))
    }

    @Test("real fixture: sections of the matching release are rendered under a heading with its date")
    func realFixtureSucceeds() async throws {
        var fetcher = FakeHTTPFetcher()
        fetcher.respond(to: pageURL, data: try Fixture.data("logi-options-plus-release-notes-sample", extension: "html"), statusCode: 200)
        let source = LogiOptionsPlusReleaseNotes(httpFetcher: fetcher, database: testDatabase)

        let result = await source.fetch(package())
        guard case .success(let notes) = result else {
            Issue.record("expected success, got \(result)")
            return
        }
        #expect(notes.markdown.contains("### Options+ 3.0.1033034 & 3.0.1033036 (November 17, 2026)"))
        #expect(notes.markdown.contains("#### New features"))
        #expect(notes.markdown.contains("Action Picker (Beta)"))
        #expect(notes.markdown.contains("Dropped support for macOS Sonoma"))
        #expect(!notes.markdown.contains("General app maintenance update"))
        #expect(notes.markdown.contains("[Full release notes](\(pageURL.absoluteString))"))
    }

    @Test("the second build of a combined release matches the same entry")
    func secondBuildMatches() async throws {
        var fetcher = FakeHTTPFetcher()
        fetcher.respond(to: pageURL, data: try Fixture.data("logi-options-plus-release-notes-sample", extension: "html"), statusCode: 200)
        let source = LogiOptionsPlusReleaseNotes(httpFetcher: fetcher, database: testDatabase)

        let result = await source.fetch(package(version: "3.0.1033036"))
        guard case .success(let notes) = result else {
            Issue.record("expected success, got \(result)")
            return
        }
        #expect(notes.markdown.contains("Action Picker (Beta)"))
    }

    @Test("a platform note after the build number is ignored when matching")
    func platformNoteIgnored() async throws {
        var fetcher = FakeHTTPFetcher()
        fetcher.respond(to: pageURL, data: try Fixture.data("logi-options-plus-release-notes-sample", extension: "html"), statusCode: 200)
        let source = LogiOptionsPlusReleaseNotes(httpFetcher: fetcher, database: testDatabase)

        let result = await source.fetch(package(version: "2.7.970334"))
        guard case .success(let notes) = result else {
            Issue.record("expected success, got \(result)")
            return
        }
        #expect(notes.markdown.contains("### Options+ 2.7.970334 (macOS only)"))
        #expect(notes.markdown.contains("Switch between desktops not working on thumbwheel"))
    }

    @Test("a version with no entry is a cacheable stub naming the page")
    func missingEntryIsStub() async throws {
        var fetcher = FakeHTTPFetcher()
        fetcher.respond(to: pageURL, data: try Fixture.data("logi-options-plus-release-notes-sample", extension: "html"), statusCode: 200)
        let source = LogiOptionsPlusReleaseNotes(httpFetcher: fetcher, database: testDatabase)

        let result = await source.fetch(package(version: "9.9.1"))
        guard case .success(let notes) = result else {
            Issue.record("expected success, got \(result)")
            return
        }
        #expect(notes.markdown.contains("No release notes found for 9.9.1"))
        #expect(notes.markdown.contains(pageURL.absoluteString))
    }

    @Test("a page without the embedded data is transient, not an archived stub")
    func reshapedPageIsTransient() async {
        var fetcher = FakeHTTPFetcher()
        fetcher.respond(to: pageURL, string: "<html><body><p>Redesigned.</p></body></html>", statusCode: 200)
        let source = LogiOptionsPlusReleaseNotes(httpFetcher: fetcher, database: testDatabase)

        let result = await source.fetch(package())
        guard case .failure = result else {
            Issue.record("expected failure, got \(result)")
            return
        }
    }

    @Test("a non-200 status is transient")
    func serverErrorIsTransient() async {
        var fetcher = FakeHTTPFetcher()
        fetcher.respond(to: pageURL, data: Data(), statusCode: 503)
        let source = LogiOptionsPlusReleaseNotes(httpFetcher: fetcher, database: testDatabase)

        let result = await source.fetch(package())
        guard case .failure = result else {
            Issue.record("expected failure, got \(result)")
            return
        }
    }
}
