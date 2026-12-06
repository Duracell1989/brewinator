import Foundation

struct SyncResult: Sendable, Equatable {
    struct NewItem: Sendable, Equatable {
        let name: String
        let version: String
    }

    /// The *unfiltered* outdated set, skip-listed packages included - it stands
    /// in for `brew outdated --verbose`, which ignored the skip list too.
    let outdated: [OutdatedPackageInfo]
    let newItems: [NewItem]
    let trashedFiles: [URL]
}

/// Ties the outdated providers + ArchiveStore + Resolver + UserConfig together.
/// A provider whose answer cannot be trusted (a garbled `brew outdated`, an
/// unreachable NuGet) never reads as "nothing outdated": its source's archived
/// notes are kept, and when every provider fails the run throws before prune or
/// fetch, so the archive is never wiped by a broken snapshot.
struct BrewNotesSync: Sendable {
    let providers: [OutdatedProvider]
    let archiveStore: ArchiveStore
    let resolver: Resolver
    let config: UserConfig
    // `var`, not `let`: a `let` with a default value is dropped from the
    // synthesized memberwise initializer, so tests could never inject a fake.
    var logger: SyncLogger = StderrLogger()

    /// `onOutdated` fires before prune and before the first fetch, so the CLI's
    /// listing appears immediately rather than after every network round trip.
    func run(onOutdated: ([OutdatedPackageInfo]) -> Void = { _ in }) async throws -> SyncResult {
        var allPackages: [OutdatedPackageInfo] = []
        var failedSources: Set<PackageSource> = []
        var firstError: Error?
        for provider in providers {
            do {
                allPackages += try await provider.outdated()
            } catch {
                failedSources.insert(provider.source)
                firstError = firstError ?? error
                logger.warn("\(provider.source.rawValue): could not list what is outdated - \(error)")
            }
        }
        if let firstError, failedSources.count == providers.count {
            throw firstError
        }

        onOutdated(allPackages)

        // Computed before skip filtering, so a still-outdated but newly
        // skip-listed package is trashed rather than kept.
        let outdatedIdentities = Set(allPackages.map(\.archiveIdentity))
        let trashed = try archiveStore.prune(keeping: outdatedIdentities, skippedBy: config.skipMatcher, preservingSources: failedSources)

        // A failed summary write must not cost the notes themselves.
        do {
            try archiveStore.writeSummary(NoNotesSummary.markdown(for: allPackages, config: config))
        } catch {
            logger.warn("no-notes summary: failed to update - \(error)")
        }

        var newItems: [SyncResult.NewItem] = []
        for package in allPackages {
            guard !config.isSkipped(package.name) else { continue }
            guard !archiveStore.existingFile(for: package) else { continue }

            switch await resolver.resolve(package) {
            case .success(let notes):
                let markdown = Self.markdown(for: package, body: notes.markdown)
                do {
                    try archiveStore.write(ReleaseNotes(markdown: markdown), for: package)
                    newItems.append(SyncResult.NewItem(name: package.name, version: package.cleanCurrentVersion))
                } catch {
                    // A write failure must cost this package only; the rest of
                    // the batch still has to reach the caller.
                    logger.warn("\(package.name): failed to write release notes - \(error)")
                }
            case .failure(let error):
                // Nothing else surfaces a fetch failure, so without this the run
                // completes looking clean with no trace of what's missing.
                logger.warn("\(package.name): \(error)")
            }
        }

        return SyncResult(outdated: allPackages, newItems: newItems, trashedFiles: trashed)
    }

    /// Every `NoteSource` returns body content only, so the header is the
    /// orchestrator's job. Uses the **raw** versions, not the cleaned ones.
    private static func markdown(for package: OutdatedPackageInfo, body: String) -> String {
        "## \(package.name) (\(package.installedVersion) → \(package.currentVersion))\n\n" + body
    }
}

extension BrewNotesSync {
    /// Brew only - what the sync was before it knew other ecosystems.
    init(brewClient: BrewClient, archiveStore: ArchiveStore, resolver: Resolver, config: UserConfig, logger: SyncLogger = StderrLogger()) {
        self.init(
            providers: [BrewOutdatedProvider(client: brewClient)],
            archiveStore: archiveStore,
            resolver: resolver,
            config: config,
            logger: logger
        )
    }
}
