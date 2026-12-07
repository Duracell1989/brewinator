import Foundation
import Testing

@testable import Brewinator

@Suite("FileRepoManifestScanner")
struct RepoManifestScannerTests {
    private func makeRoot() throws -> URL {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("brewinator-pins-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        return root
    }

    private func write(_ json: String, to relativePath: String, in root: URL) throws {
        let file = root.appendingPathComponent(relativePath)
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(json.utf8).write(to: file)
    }

    private func manifest(_ id: String, _ version: String) -> String {
        #"{"version": 1, "isRoot": true, "tools": {"\#(id)": {"version": "\#(version)", "commands": ["x"]}}}"#
    }

    @Test("finds manifests at the repo root and in .config, two levels below the root, and names each by its repo folder")
    func findsBothLocations() throws {
        let root = try makeRoot()
        defer { try? FileManager.default.removeItem(at: root) }
        try write(manifest("csharpier", "1.4.0"), to: "Duracell1989/keypressmeter/dotnet-tools.json", in: root)
        try write(manifest("jb", "2026.2.1"), to: "Dura-IT/questmark/.config/dotnet-tools.json", in: root)

        let scan = FileRepoManifestScanner().scan(roots: [root])

        #expect(scan.manifests.map(\.repo) == ["keypressmeter", "questmark"])
        #expect(scan.manifests.first?.tools == [PinnedTool(id: "csharpier", version: "1.4.0")])
        #expect(scan.unreadable.isEmpty)
    }

    @Test("a repo with both locations is reported once")
    func bothLocationsOnce() throws {
        let root = try makeRoot()
        defer { try? FileManager.default.removeItem(at: root) }
        try write(manifest("csharpier", "1.4.0"), to: "org/repo/dotnet-tools.json", in: root)
        try write(manifest("csharpier", "1.3.0"), to: "org/repo/.config/dotnet-tools.json", in: root)

        let scan = FileRepoManifestScanner().scan(roots: [root])

        #expect(scan.manifests.count == 1)
    }

    @Test("a manifest deeper than two levels is not found, so a build folder inside a repo cannot add noise")
    func depthLimit() throws {
        let root = try makeRoot()
        defer { try? FileManager.default.removeItem(at: root) }
        try write(manifest("csharpier", "1.4.0"), to: "org/repo/artifacts/restore/dotnet-tools.json", in: root)

        #expect(FileRepoManifestScanner().scan(roots: [root]).manifests.isEmpty)
    }

    @Test("a manifest that is not valid JSON is listed as unreadable rather than dropped or reported as empty")
    func unreadableManifest() throws {
        let root = try makeRoot()
        defer { try? FileManager.default.removeItem(at: root) }
        try write("not json", to: "org/broken/dotnet-tools.json", in: root)

        let scan = FileRepoManifestScanner().scan(roots: [root])

        #expect(scan.manifests.isEmpty)
        #expect(scan.unreadable == ["broken"])
    }

    @Test("a root that does not exist yields nothing and does not throw")
    func missingRoot() {
        let scan = FileRepoManifestScanner().scan(roots: [URL(fileURLWithPath: "/nonexistent/brewinator-pins")])

        #expect(scan.manifests.isEmpty)
        #expect(scan.unreadable.isEmpty)
    }
}
