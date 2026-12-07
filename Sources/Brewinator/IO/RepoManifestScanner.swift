import Foundation

struct ManifestScan: Sendable, Equatable {
    var manifests: [RepoManifest] = []
    /// Repo folders whose manifest file exists but is not a valid tool manifest.
    var unreadable: [String] = []
}

protocol RepoManifestScanning: Sendable {
    func scan(roots: [URL]) -> ManifestScan
}

/// Looks for `dotnet-tools.json` (repo root or `.config/`) in each root's
/// children and grandchildren, which fits `Repos/<owner>/<repo>`. Deeper would
/// start reading build output and vendored checkouts.
struct FileRepoManifestScanner: RepoManifestScanning {
    private static let manifestPaths = ["dotnet-tools.json", ".config/dotnet-tools.json"]

    func scan(roots: [URL]) -> ManifestScan {
        var scan = ManifestScan()
        var seen: Set<String> = []
        for root in roots {
            for directory in Self.candidateDirectories(under: root) where seen.insert(directory.path).inserted {
                guard let data = Self.manifestData(in: directory) else { continue }
                let repo = directory.lastPathComponent
                if let tools = ToolManifestParser.parse(data) {
                    scan.manifests.append(RepoManifest(repo: repo, tools: tools))
                } else {
                    scan.unreadable.append(repo)
                }
            }
        }
        scan.manifests.sort { $0.repo < $1.repo }
        scan.unreadable.sort()
        return scan
    }

    /// Hidden folders are skipped (`.git`, `.build`); `.config` is reached by
    /// name, from inside a repo.
    private static func candidateDirectories(under root: URL) -> [URL] {
        let children = subdirectories(of: root)
        return children + children.flatMap(subdirectories(of:))
    }

    private static func subdirectories(of directory: URL) -> [URL] {
        let entries = try? FileManager.default.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        )
        return (entries ?? []).filter { (try? $0.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true }
    }

    private static func manifestData(in directory: URL) -> Data? {
        for path in manifestPaths {
            if let data = try? Data(contentsOf: directory.appendingPathComponent(path)) { return data }
        }
        return nil
    }
}
