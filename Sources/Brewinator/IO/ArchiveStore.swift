import Foundation

protocol ArchiveStore: Sendable {
    func existingFile(for package: OutdatedPackageInfo) -> Bool
    func write(_ notes: ReleaseNotes, for package: OutdatedPackageInfo) throws
    func prune(keeping outdatedIdentities: Set<ArchivePackageIdentity>, skippedBy skipped: SkipMatcher) throws -> [URL]
    /// As above, but a source whose outdated list could not be read keeps every
    /// one of its notes: "unknown" must never be treated as "upgraded away".
    func prune(
        keeping outdatedIdentities: Set<ArchivePackageIdentity>, skippedBy skipped: SkipMatcher, preservingSources: Set<PackageSource>
    ) throws -> [URL]
    /// Writes the no-notes summary, or removes it when `markdown` is nil.
    func writeSummary(_ markdown: String?) throws
}

extension ArchiveStore {
    func prune(
        keeping outdatedIdentities: Set<ArchivePackageIdentity>, skippedBy skipped: SkipMatcher, preservingSources: Set<PackageSource>
    ) throws -> [URL] {
        try prune(keeping: outdatedIdentities, skippedBy: skipped)
    }
}

final class FileArchiveStore: ArchiveStore {
    let directory: URL

    init(directory: URL) {
        self.directory = directory
    }

    func existingFile(for package: OutdatedPackageInfo) -> Bool {
        FileManager.default.fileExists(atPath: targetURL(for: package).path)
            || FileManager.default.fileExists(atPath: legacyURL(for: package).path)
    }

    /// Atomic: content lands in a temp file and is only moved into place once
    /// confirmed non-empty, so a transient failure can never cache a blank.
    /// Callers are expected to have checked `existingFile(for:)` first.
    func write(_ notes: ReleaseNotes, for package: OutdatedPackageInfo) throws {
        guard !notes.markdown.isEmpty else { return }

        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let target = targetURL(for: package)
        let tmp = directory.appendingPathComponent(".\(target.lastPathComponent).tmp.\(ProcessInfo.processInfo.processIdentifier)")
        // The temp file's extension is the PID, so `prune`'s ".md" filter can
        // never collect an orphan left by a failed write. No-op once moved.
        defer { try? FileManager.default.removeItem(at: tmp) }

        try notes.markdown.write(to: tmp, atomically: false, encoding: .utf8)
        try FileManager.default.moveItem(at: tmp, to: target)
    }

    /// Trashes any archived file whose package is no longer outdated or is now
    /// skip-listed. Returns the archived paths it moved, which `main.swift`
    /// prints - a run that empties the archive must not do so silently.
    /// Keyed by `(name, kind)` so a same-named formula and cask aren't
    /// conflated. `FileManager.trashItem` handles Trash-name collisions itself.
    func prune(keeping outdatedIdentities: Set<ArchivePackageIdentity>, skippedBy skipped: SkipMatcher) throws -> [URL] {
        try prune(keeping: outdatedIdentities, skippedBy: skipped, preservingSources: [])
    }

    func prune(
        keeping outdatedIdentities: Set<ArchivePackageIdentity>, skippedBy skipped: SkipMatcher, preservingSources: Set<PackageSource>
    ) throws -> [URL] {
        guard FileManager.default.fileExists(atPath: directory.path) else { return [] }

        let files = try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
            .filter { $0.pathExtension == "md" }

        var trashed: [URL] = []
        for file in files {
            guard let identity = Self.packageIdentity(fromArchiveFilename: file.deletingPathExtension().lastPathComponent) else {
                continue
            }
            guard !preservingSources.contains(identity.kind.source) else { continue }
            guard skipped.matches(identity.name) || !outdatedIdentities.contains(identity) else { continue }

            try FileManager.default.trashItem(at: file, resultingItemURL: nil)
            // The archived path, not `trashItem`'s resulting URL - the latter is
            // the name inside Trash, which macOS renames on collision.
            trashed.append(file)
        }
        return trashed
    }

    /// Unchanged content is left alone, so an idle run does not touch the file's
    /// modification time. Removal goes to the Trash like every other deletion.
    func writeSummary(_ markdown: String?) throws {
        let target = directory.appendingPathComponent(NoNotesSummary.filename)
        let exists = FileManager.default.fileExists(atPath: target.path)

        guard let markdown else {
            if exists { try FileManager.default.trashItem(at: target, resultingItemURL: nil) }
            return
        }
        if exists, (try? String(contentsOf: target, encoding: .utf8)) == markdown { return }

        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try markdown.write(to: target, atomically: true, encoding: .utf8)
    }

    private func targetURL(for package: OutdatedPackageInfo) -> URL {
        directory.appendingPathComponent("\(package.kind.source.filenamePrefix)\(Self.unprefixedBase(of: package)).md")
    }

    /// The name notes were archived under before the source prefix existed.
    /// Only brew notes can have one; counting it as the existing note keeps the
    /// first run after the change from fetching a still-outdated package again
    /// and leaving two copies side by side.
    private func legacyURL(for package: OutdatedPackageInfo) -> URL {
        directory.appendingPathComponent("\(Self.unprefixedBase(of: package)).md")
    }

    private static func unprefixedBase(of package: OutdatedPackageInfo) -> String {
        "\(package.name) (\(package.kind.rawValue)) - \(package.cleanCurrentVersion)"
    }

    /// Strips the source prefix and the " (<kind>) - <version>" suffix off an
    /// archive filename's base, e.g. "[brew] node (formula) - 23.0.0" -> "node".
    static func packageName(fromArchiveFilename base: String) -> String? {
        packageIdentity(fromArchiveFilename: base)?.name
    }

    /// "[brew] node (formula) - 23.0.0" -> ("node", .formula). The source prefix
    /// is optional (older archives have none) but, when present, has to agree
    /// with the kind. Nil if the shape doesn't parse, the kind isn't
    /// recognised or the prefix contradicts it: an unparseable file is never
    /// pruned, which is the safe way to fail.
    private static func packageIdentity(fromArchiveFilename base: String) -> ArchivePackageIdentity? {
        var rest = Substring(base)
        var prefixSource: PackageSource?
        if rest.hasPrefix("[") {
            guard let close = rest.range(of: "] ") else { return nil }
            let label = rest[rest.index(after: rest.startIndex)..<close.lowerBound]
            guard let source = PackageSource(rawValue: String(label)) else { return nil }
            prefixSource = source
            rest = rest[close.upperBound...]
        }

        guard let openRange = rest.range(of: " (") else { return nil }
        let name = String(rest[rest.startIndex..<openRange.lowerBound])
        let afterOpen = rest[openRange.upperBound...]
        guard let closeIndex = afterOpen.firstIndex(of: ")") else { return nil }
        guard let kind = PackageKind(rawValue: String(afterOpen[afterOpen.startIndex..<closeIndex])) else { return nil }
        if let prefixSource, prefixSource != kind.source { return nil }
        return ArchivePackageIdentity(name: name, kind: kind)
    }
}
