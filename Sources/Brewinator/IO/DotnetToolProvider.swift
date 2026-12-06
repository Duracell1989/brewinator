import Foundation

struct InstalledDotnetTool: Sendable, Equatable {
    let id: String
    let version: String
}

enum DotnetToolError: Error, Sendable, Equatable {
    case processFailed(exitCode: Int32)
    case lookupFailed(id: String)
}

protocol DotnetToolLister: Sendable {
    func installedGlobalTools() async throws -> [InstalledDotnetTool]
}

/// Runs `dotnet tool list -g`. From the home directory, because a stale
/// `global.json` in the working directory makes `dotnet` refuse to start - and
/// the daily launchd run starts in `/`.
struct ProcessDotnetToolLister: DotnetToolLister {
    private let dotnetPath: String

    /// Absolute path, never a PATH lookup, for the same reason `ProcessBrewClient`
    /// uses one: launchd's PATH has no dotnet in it.
    init(dotnetPath: String = "/usr/local/share/dotnet/dotnet") {
        self.dotnetPath = dotnetPath
    }

    func installedGlobalTools() async throws -> [InstalledDotnetTool] {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: dotnetPath)
        process.arguments = ["tool", "list", "-g"]
        process.currentDirectoryURL = FileManager.default.homeDirectoryForCurrentUser

        let stdout = Pipe()
        let stderr = Pipe()
        process.standardOutput = stdout
        process.standardError = stderr
        try process.run()

        // Drained concurrently: a child writing past the ~64KB pipe buffer
        // blocks, and so would this thread.
        DispatchQueue(label: "brewinator.dotnet.stderr").async {
            _ = stderr.fileHandleForReading.readDataToEndOfFile()
        }
        let data = stdout.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()

        guard process.terminationStatus == 0 else {
            throw DotnetToolError.processFailed(exitCode: process.terminationStatus)
        }
        return Self.parseToolList((String(bytes: data, encoding: .utf8) ?? ""))
    }

    /// Two header lines, then one row per tool: id, version, commands.
    static func parseToolList(_ output: String) -> [InstalledDotnetTool] {
        output.split(separator: "\n").dropFirst(2).compactMap { line in
            let columns = line.split(separator: " ", omittingEmptySubsequences: true)
            guard columns.count >= 2 else { return nil }
            return InstalledDotnetTool(id: String(columns[0]), version: String(columns[1]))
        }
    }
}

/// Global .NET tools, checked against NuGet. `dotnet tool update` has no dry
/// run, so the comparison is ours (stable versions only).
struct DotnetToolProvider: OutdatedProvider {
    let lister: DotnetToolLister
    let httpFetcher: HTTPFetching

    var source: PackageSource { .dotnet }

    private static let flatContainer = "https://api.nuget.org/v3-flatcontainer"

    func outdated() async throws -> [OutdatedPackageInfo] {
        var outdated: [OutdatedPackageInfo] = []
        for tool in try await lister.installedGlobalTools() {
            let lowerID = tool.id.lowercased()
            // A failed lookup throws rather than skipping the tool: skipping
            // would read as "up to date" and prune the tool's note.
            guard let latest = try await latestStableVersion(of: lowerID, id: tool.id),
                VersionOrdering.isNewer(latest, than: tool.version)
            else { continue }

            var package = OutdatedPackageInfo(name: tool.id, installedVersion: tool.version, currentVersion: latest, kind: .dotnetTool)
            // Costs the forge link only, never the tool: notes are a bonus
            // on top of knowing it is outdated.
            if let urls = await nuspecURLs(lowerID: lowerID, version: latest) {
                package.stableURL = urls.repository
                package.homepage = urls.project
            }
            outdated.append(package)
        }
        return outdated
    }

    private func latestStableVersion(of lowerID: String, id: String) async throws -> String? {
        guard let url = URL(string: "\(Self.flatContainer)/\(lowerID)/index.json") else { throw DotnetToolError.lookupFailed(id: id) }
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

    private func nuspecURLs(lowerID: String, version: String) async -> (repository: String?, project: String?)? {
        guard let url = URL(string: "\(Self.flatContainer)/\(lowerID)/\(version.lowercased())/\(lowerID).nuspec"),
            let (data, status) = try? await httpFetcher.fetch(url), status == 200
        else { return nil }
        return Self.nuspecURLs((String(bytes: data, encoding: .utf8) ?? ""))
    }

    /// The repository url is the better forge signal: `projectUrl` is often a
    /// marketing or redirect page. Both are handed on, as the resolver tries each.
    static func nuspecURLs(_ nuspec: String) -> (repository: String?, project: String?) {
        (
            repository: firstMatch(#"<repository\b[^>]*\burl="([^"]+)""#, in: nuspec),
            project: firstMatch(#"<projectUrl>\s*([^<\s]+)\s*</projectUrl>"#, in: nuspec)
        )
    }

    private static func firstMatch(_ pattern: String, in text: String) -> String? {
        guard let regex = try? NSRegularExpression(pattern: pattern),
            let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
            let range = Range(match.range(at: 1), in: text)
        else { return nil }
        return String(text[range])
    }
}

private struct NuGetVersionIndex: Decodable {
    let versions: [String]
}
