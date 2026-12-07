import Foundation

protocol LatestVersionLooking: Sendable {
    /// The newest stable version of a NuGet package, nil when it has none.
    /// Throws when the answer cannot be trusted (network, non-200, bad JSON).
    func latestStableVersion(of id: String) async throws -> String?
}

/// NuGet's flat container: one `index.json` per package id. Shared by the global
/// tool check and the `pins` report so both mean the same by "newest".
struct NuGetVersionLookup: LatestVersionLooking {
    let httpFetcher: HTTPFetching

    static let flatContainer = "https://api.nuget.org/v3-flatcontainer"

    func latestStableVersion(of id: String) async throws -> String? {
        guard let url = URL(string: "\(Self.flatContainer)/\(id.lowercased())/index.json") else {
            throw DotnetToolError.lookupFailed(id: id)
        }
        let (data, status) = try await httpFetcher.fetch(url)
        guard status == 200, let index = try? JSONDecoder().decode(NuGetVersionIndex.self, from: data) else {
            throw DotnetToolError.lookupFailed(id: id)
        }
        return index.versions
            .filter { !VersionOrdering.isPrerelease($0) }
            .reduce(nil as String?) { newest, version in
                guard let newest else { return version }
                return VersionOrdering.isNewer(version, than: newest) ? version : newest
            }
    }
}

private struct NuGetVersionIndex: Decodable {
    let versions: [String]
}
