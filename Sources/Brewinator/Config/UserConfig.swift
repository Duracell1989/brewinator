import Foundation

/// User-owned settings. The default archive is a visible folder in the user's
/// home, not a hidden support directory - it exists to be read by a human.
struct UserConfig: Codable, Sendable, Equatable {
    var archiveDirectory: String
    var skipList: [String]
    var notify: Bool

    /// Which ecosystems are checked. Brew only by default, so an upgrade never
    /// starts checking something the user has not asked for.
    var sources: [PackageSource] = [.brew]

    /// Folders searched for repo `dotnet-tools.json` manifests by `pins`. Empty
    /// by default: the scan reads the user's code folders, so it only runs where
    /// they have pointed it.
    var dotnetRepoRoots: [String] = []

    /// Written on first run when no config file exists yet.
    static var `default`: UserConfig {
        UserConfig(
            archiveDirectory: FileManager.default.homeDirectoryForCurrentUser
                .appendingPathComponent("Mac Updates")
                .path,
            skipList: [],
            notify: false
        )
    }

    /// The user's own entries plus the shipped ones. `skipList` stays purely
    /// theirs - `config skip add/remove` never touches built-ins.
    var effectiveSkipList: [String] {
        skipList + BuiltInSkipList.patterns
    }

    /// The matcher every skip decision goes through.
    var skipMatcher: SkipMatcher {
        SkipMatcher(effectiveSkipList)
    }

    func isSkipped(_ name: String) -> Bool {
        skipMatcher.matches(name)
    }
}

extension UserConfig {
    private enum CodingKeys: String, CodingKey {
        case archiveDirectory, skipList, notify, sources, dotnetRepoRoots
    }

    /// A config written before `sources` (or `dotnetRepoRoots`) existed lacks the key; reading it must
    /// not fail, since the daily run would stop over a file with nothing wrong.
    /// In an extension so the memberwise initializer survives.
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        archiveDirectory = try container.decode(String.self, forKey: .archiveDirectory)
        skipList = try container.decode([String].self, forKey: .skipList)
        notify = try container.decode(Bool.self, forKey: .notify)
        sources = try container.decodeIfPresent([PackageSource].self, forKey: .sources) ?? [.brew]
        dotnetRepoRoots = try container.decodeIfPresent([String].self, forKey: .dotnetRepoRoots) ?? []
    }
}
