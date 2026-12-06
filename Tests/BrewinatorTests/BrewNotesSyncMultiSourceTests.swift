import Foundation
import Testing

@testable import Brewinator

private struct FakeProvider: OutdatedProvider {
    struct Failure: Error {}

    let source: PackageSource
    var packages: [OutdatedPackageInfo] = []
    var fails = false

    func outdated() async throws -> [OutdatedPackageInfo] {
        if fails { throw Failure() }
        return packages
    }
}

private func package(_ name: String, kind: PackageKind, current: String = "2.0.0") -> OutdatedPackageInfo {
    OutdatedPackageInfo(name: name, installedVersion: "1.0.0", currentVersion: current, kind: kind)
}

@Suite("BrewNotesSync across sources")
struct BrewNotesSyncMultiSourceTests {
    private func tempDirectory() -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    }

    private func seed(_ directory: URL, filename: String) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try Data("pre-existing".utf8).write(to: directory.appendingPathComponent(filename))
    }

    private func sync(_ directory: URL, providers: [OutdatedProvider], logger: SyncLogger = RecordingLogger()) -> BrewNotesSync {
        BrewNotesSync(
            providers: providers,
            archiveStore: FileArchiveStore(directory: directory),
            resolver: Resolver(sources: [EchoingNoteSource()]),
            config: UserConfig(archiveDirectory: directory.path, skipList: [], notify: false),
            logger: logger
        )
    }

    private func names(in directory: URL) throws -> Set<String> {
        Set(try FileManager.default.contentsOfDirectory(atPath: directory.path).filter { $0.hasSuffix(".md") && !$0.hasPrefix("_") })
    }

    @Test("every provider's packages are listed and archived under their own source prefix")
    func mergesProviders() async throws {
        let directory = tempDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let sync = sync(
            directory,
            providers: [
                FakeProvider(source: .brew, packages: [package("node", kind: .formula)]),
                FakeProvider(source: .dotnet, packages: [package("csharpier", kind: .dotnetTool)]),
            ])

        let result = try await sync.run()

        #expect(Set(result.outdated.map(\.name)) == ["node", "csharpier"])
        #expect(try names(in: directory) == ["[brew] node (formula) - 2.0.0.md", "[dotnet] csharpier (dotnetTool) - 2.0.0.md"])
    }

    // A transient NuGet failure must not read as "every dotnet tool is up to
    // date", which would trash their notes until the next successful run.
    @Test("a provider that fails keeps its source's notes, and the other source still runs")
    func failedProviderKeepsItsNotes() async throws {
        let directory = tempDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        try seed(directory, filename: "[dotnet] ilspycmd (dotnetTool) - 11.2.0.md")
        try seed(directory, filename: "[brew] old-tool (formula) - 0.5.0.md")
        let logger = RecordingLogger()
        let sync = sync(
            directory,
            providers: [
                FakeProvider(source: .brew, packages: [package("node", kind: .formula)]),
                FakeProvider(source: .dotnet, fails: true),
            ], logger: logger)

        let result = try await sync.run()

        #expect(try names(in: directory) == ["[dotnet] ilspycmd (dotnetTool) - 11.2.0.md", "[brew] node (formula) - 2.0.0.md"])
        #expect(result.trashedFiles.map(\.lastPathComponent) == ["[brew] old-tool (formula) - 0.5.0.md"])
        #expect(logger.messages.contains { $0.contains("dotnet") })
    }

    @Test("when every provider fails the run throws, and nothing is pruned")
    func allProvidersFailing() async throws {
        let directory = tempDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        try seed(directory, filename: "[brew] node (formula) - 2.0.0.md")
        let sync = sync(directory, providers: [FakeProvider(source: .brew, fails: true), FakeProvider(source: .dotnet, fails: true)])

        await #expect(throws: FakeProvider.Failure.self) { try await sync.run() }

        #expect(try names(in: directory) == ["[brew] node (formula) - 2.0.0.md"])
    }

    @Test("a failing brew-only run still throws, as before the sources existed")
    func singleFailingProviderThrows() async throws {
        let directory = tempDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let sync = sync(directory, providers: [FakeProvider(source: .brew, fails: true)])

        await #expect(throws: FakeProvider.Failure.self) { try await sync.run() }
    }
}
