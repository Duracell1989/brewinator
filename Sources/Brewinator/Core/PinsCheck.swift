import Foundation

/// Scans the repo roots, asks NuGet for each distinct tool's newest version
/// once, and builds the report. Unlike the daily sync, a failed lookup is not
/// fatal: nothing is pruned from a report, so the tool is shown as unknown.
struct PinsCheck: Sendable {
    let scanner: RepoManifestScanning
    let lookup: LatestVersionLooking

    func run(roots: [URL]) async -> PinsReport {
        let scan = scanner.scan(roots: roots)
        var latest: [String: String] = [:]
        for id in Set(scan.manifests.flatMap(\.tools).map(\.id)).sorted() {
            if let version = try? await lookup.latestStableVersion(of: id) { latest[id] = version }
        }
        return PinsReport.build(manifests: scan.manifests, latest: latest, unreadable: scan.unreadable)
    }
}
