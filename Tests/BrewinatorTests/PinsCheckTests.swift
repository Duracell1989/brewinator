import Foundation
import Testing

@testable import Brewinator

private struct FakeScanner: RepoManifestScanning {
    var scan: ManifestScan

    func scan(roots: [URL]) -> ManifestScan { scan }
}

private struct FakeLookup: LatestVersionLooking {
    var versions: [String: String]
    var failing: Set<String> = []

    func latestStableVersion(of id: String) async throws -> String? {
        if failing.contains(id) { throw DotnetToolError.lookupFailed(id: id) }
        return versions[id]
    }
}

@Suite("PinsCheck")
struct PinsCheckTests {
    private let scan = ManifestScan(
        manifests: [
            RepoManifest(repo: "a", tools: [PinnedTool(id: "csharpier", version: "1.4.0"), PinnedTool(id: "jb", version: "1")]),
            RepoManifest(repo: "b", tools: [PinnedTool(id: "csharpier", version: "1.3.0")]),
        ],
        unreadable: ["c"]
    )

    @Test("each distinct tool is looked up once and the report carries the scan's unreadable repos")
    func buildsReport() async {
        let check = PinsCheck(
            scanner: FakeScanner(scan: scan),
            lookup: FakeLookup(versions: ["csharpier": "1.4.2", "jb": "2"])
        )

        let report = await check.run(roots: [URL(fileURLWithPath: "/repos")])

        #expect(report.tools.map(\.id) == ["csharpier", "jb"])
        #expect(report.tools.first?.latest == "1.4.2")
        #expect(report.tools.first?.pins.filter(\.isBehind).count == 2)
        #expect(report.unreadable == ["c"])
    }

    @Test("a failed lookup leaves that tool's newest version unknown without losing the others")
    func lookupFailureIsContained() async {
        let check = PinsCheck(
            scanner: FakeScanner(scan: scan),
            lookup: FakeLookup(versions: ["jb": "2"], failing: ["csharpier"])
        )

        let report = await check.run(roots: [URL(fileURLWithPath: "/repos")])

        #expect(report.tools.first { $0.id == "csharpier" }?.latest == nil)
        #expect(report.tools.first { $0.id == "jb" }?.latest == "2")
    }
}
