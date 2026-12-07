import Foundation

/// One tool pinned in a repo's `dotnet-tools.json`.
struct PinnedTool: Sendable, Equatable {
    /// Lowercased: NuGet ids are case-insensitive and the manifest keys are
    /// written in whatever case the author typed.
    let id: String
    let version: String
}

/// Everything one repo pins, named by its folder.
struct RepoManifest: Sendable, Equatable {
    let repo: String
    let tools: [PinnedTool]
}

enum ToolManifestParser {
    private struct ManifestFile: Decodable {
        let tools: [String: ManifestEntry]?
    }

    private struct ManifestEntry: Decodable {
        let version: String
    }

    /// Nil when the file is not a tool manifest, which is not the same as a
    /// manifest that pins nothing: the report names the first, not the second.
    static func parse(_ data: Data) -> [PinnedTool]? {
        guard let file = try? JSONDecoder().decode(ManifestFile.self, from: data) else { return nil }
        return (file.tools ?? [:])
            .map { PinnedTool(id: $0.key.lowercased(), version: $0.value.version) }
            .sorted { $0.id < $1.id }
    }
}
