import Foundation

enum ConfigEditorError: Error, Sendable, Equatable {
    case unknownKey(String)
    case invalidValue(key: String, value: String)
    case invalidPath(String)
    case invalidRepoRoot(String)
}

/// ArgumentParser prints a thrown error straight to the terminal, so an
/// unconformed enum would surface as `Error: unknownKey("bogus")` - naming the
/// mistake but not the way out of it.
extension ConfigEditorError: CustomStringConvertible, LocalizedError {
    var description: String {
        switch self {
        case .unknownKey(let key):
            return """
                \(key) is not a setting. Valid keys: archiveDirectory, notify, sources, dotnetRepoRoots.
                The skip list has its own verbs: brewinator config skip add|remove.
                """
        case .invalidValue(let key, let value):
            if key == "sources" {
                let valid = PackageSource.allCases.map(\.rawValue).joined(separator: ", ")
                return "\(value) is not a valid value for sources. Give a comma-separated list of at least one of: \(valid)."
            }
            return "\(value) is not a valid value for \(key). Expected true or false."
        case .invalidPath(let value):
            let shown = value.isEmpty ? "an empty path" : value
            return """
                \(shown) cannot be used as archiveDirectory.
                Give an absolute path, or one starting with ~ - anything else resolves against \
                whatever directory the run happens to start in.
                """
        case .invalidRepoRoot(let value):
            return """
                \(value) cannot be used in dotnetRepoRoots.
                Give absolute paths, or ones starting with ~, separated by commas.
                """
        }
    }

    var errorDescription: String? { description }
}

/// The read/write half of `brewinator config`, kept out of the ArgumentParser
/// command types, which the parser builds and leave nowhere to inject a fake
/// store. Every method returns its message rather than printing it, so a test
/// asserts on the same string the user sees.
struct ConfigEditor {
    let store: ConfigStore

    func show() throws -> String {
        let (config, notice) = try loadConfig()
        let skipList = config.skipList.isEmpty ? "(none)" : config.skipList.joined(separator: ", ")

        return notice + """
            \(store.path)

              archiveDirectory  \(config.archiveDirectory)
              skipList          \(skipList)
              notify            \(config.notify)
              sources           \(config.sources.map(\.rawValue).joined(separator: ", "))
              dotnetRepoRoots   \(config.dotnetRepoRoots.isEmpty ? "(none)" : config.dotnetRepoRoots.joined(separator: ", "))

            Skipped by brewinator itself (no release notes published anywhere):
              \(BuiltInSkipList.patterns.joined(separator: ", "))
            If one of them does publish notes, please report it: \(BuiltInSkipList.issuesURL)
            """
    }

    /// `skipList` is deliberately not settable here - a comma-splitting
    /// setter would silently mangle patterns; `addSkip`/`removeSkip` own it.
    func set(key: String, value: String) throws -> String {
        var (config, notice) = try loadConfig()

        let stored: String
        switch key {
        case "archiveDirectory":
            stored = try Self.normalizedArchiveDirectory(value)
            config.archiveDirectory = stored
        case "notify":
            guard let flag = Bool(value) else {
                throw ConfigEditorError.invalidValue(key: key, value: value)
            }
            config.notify = flag
            stored = value
        case "sources":
            let sources = try Self.parsedSources(value)
            config.sources = sources
            stored = sources.map(\.rawValue).joined(separator: ", ")
        case "dotnetRepoRoots":
            let roots = try Self.parsedRepoRoots(value)
            config.dotnetRepoRoots = roots
            stored = roots.joined(separator: ", ")
        default:
            throw ConfigEditorError.unknownKey(key)
        }

        try store.save(config)
        return notice + "\(key) = \(stored)"
    }

    func addSkip(_ pattern: String) throws -> String {
        var (config, notice) = try loadConfig()
        guard !BuiltInSkipList.patterns.contains(pattern) else {
            return notice + "\(pattern) is already skipped by brewinator itself, so there is nothing to add."
        }
        guard !config.skipList.contains(pattern) else {
            return notice + "\(pattern) is already in the skip list"
        }

        config.skipList.append(pattern)
        try store.save(config)
        return notice + "Added \(pattern) to the skip list"
    }

    func removeSkip(_ pattern: String) throws -> String {
        var (config, notice) = try loadConfig()
        let isBuiltIn = BuiltInSkipList.patterns.contains(pattern)

        guard config.skipList.contains(pattern) else {
            guard isBuiltIn else {
                return notice + "\(pattern) is not in the skip list"
            }
            return notice + """
                \(pattern) is skipped by brewinator itself, not by your config, so there is nothing here to remove.
                If it does publish release notes, please open an issue: \(BuiltInSkipList.issuesURL)
                """
        }

        config.skipList.removeAll { $0 == pattern }
        try store.save(config)
        let stillSkipped = isBuiltIn ? " (it stays skipped: brewinator skips it by default)" : ""
        return notice + "Removed \(pattern) from the skip list\(stillSkipped)"
    }

    /// Every verb creates the config rather than dead-ending on a fresh
    /// install: `brewinator config` is a plausible first command to run, and
    /// the command's own help says the file appears by itself.
    private func loadConfig() throws -> (config: UserConfig, notice: String) {
        let loaded = try store.loadOrCreate(default: UserConfig.default)
        return (loaded.config, loaded.created ? "Created a default config at \(store.path)\n\n" : "")
    }

    /// Order kept, repeats dropped. An empty list is refused: with nothing
    /// enabled the daily run would check nothing and say nothing.
    private static func parsedSources(_ value: String) throws -> [PackageSource] {
        let names = value.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        var sources: [PackageSource] = []
        for name in names {
            guard let source = PackageSource(rawValue: name) else {
                throw ConfigEditorError.invalidValue(key: "sources", value: value)
            }
            if !sources.contains(source) { sources.append(source) }
        }
        guard !sources.isEmpty else { throw ConfigEditorError.invalidValue(key: "sources", value: value) }
        return sources
    }

    /// Same rule as the archive folder: absolute, `~` expanded. Empty clears the
    /// list - unlike `sources`, nothing breaks when no root is set.
    private static func parsedRepoRoots(_ value: String) throws -> [String] {
        let entries = value.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        var roots: [String] = []
        for entry in entries {
            let expanded = (entry as NSString).expandingTildeInPath
            guard expanded.hasPrefix("/") else { throw ConfigEditorError.invalidRepoRoot(entry) }
            if !roots.contains(expanded) { roots.append(expanded) }
        }
        return roots
    }

    /// An unexpanded `~` (quoted, or from a script or launchd plist) used to be
    /// stored literally and resolved against the process cwd, so a daily job
    /// created a directory actually named `~` and pruned inside it.
    private static func normalizedArchiveDirectory(_ value: String) throws -> String {
        let trimmed = value.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { throw ConfigEditorError.invalidPath(value) }

        let expanded = (trimmed as NSString).expandingTildeInPath
        guard expanded.hasPrefix("/") else { throw ConfigEditorError.invalidPath(value) }
        return expanded
    }
}
