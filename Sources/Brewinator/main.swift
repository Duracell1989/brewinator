import ArgumentParser
import Foundation

// Sync work runs via top-level `await` below rather than through
// AsyncParsableCommand.main(): its runtime async-bridging check is broken on
// the beta Swift 6.4/Xcode 27 toolchain, demanding an availability annotation
// it already has.
let command: BrewinatorCommand
var runPins = false
do {
    switch CommandDispatch.dispatch(for: try BrewinatorCommand.parseAsRoot()) {
    case .auxiliary(var auxiliary):
        // Running it throws the help request, which `exit(withError:)` renders
        // and exits 0 on. `validate()` first, matching the order
        // `ParsableCommand.main()` uses, since this dispatch replaces it.
        try auxiliary.validate()
        try auxiliary.run()
        BrewinatorCommand.exit()
    case .root(let root):
        command = root
    case .pins:
        command = BrewinatorCommand()
        runPins = true
    }
} catch {
    BrewinatorCommand.exit(withError: error)
}

let configStore = FileConfigStore()
let config: UserConfig
do {
    let loaded = try configStore.loadOrCreate(default: UserConfig.default)
    config = loaded.config
    if loaded.created {
        print("First run - wrote a default config to \(configStore.path)")
        print("Archiving to \(config.archiveDirectory) - change it with:")
        print("  brewinator config set archiveDirectory <path>")
        print("")
    }
} catch {
    // Only a malformed or unwritable config reaches here, and it is never
    // overwritten - the user's skip list outweighs a self-healing file.
    // Untyped catch: `save` failures arrive as raw `CocoaError`s, and an
    // unmatched error at top level traps the process instead of printing.
    print(error)
    if let configError = error as? ConfigStoreError, case .invalid = configError {
        print("")
        print("Expected JSON like:")
        print(
            """
            {
              "archiveDirectory": "/path/to/your/notes/archive",
              "skipList": [],
              "notify": false
            }
            """
        )
    }
    BrewinatorCommand.exit(withError: ExitCode.failure)
}

let brewClient = ProcessBrewClient()
let logger = StderrLogger()

// A report, not a sync: it reads the config for the roots and exits before any
// Homebrew or archive work.
if runPins {
    guard !config.dotnetRepoRoots.isEmpty else {
        print("No repo folders are set, so there is nothing to scan. Set them with:")
        print("  brewinator config set dotnetRepoRoots <path>[,<path>...]")
        BrewinatorCommand.exit()
    }
    let report = await PinsCheck(
        scanner: FileRepoManifestScanner(),
        lookup: NuGetVersionLookup(httpFetcher: URLSessionHTTPFetcher())
    ).run(roots: config.dotnetRepoRoots.map { URL(fileURLWithPath: $0) })
    print(report.render())
    BrewinatorCommand.exit()
}

// `brew update` only refreshes Homebrew's own metadata, so it is pointless
// (and a needless network call) when brew is not an enabled source.
if command.update, config.sources.contains(.brew) {
    print("Updating Homebrew...")
    do {
        try await brewClient.update()
    } catch {
        // Degrade to syncing against whatever metadata Homebrew already had,
        // rather than losing the whole 09:00 run to a transient network failure.
        logger.warn("brew update failed (\(error)) - continuing with existing metadata")
    }
    print("")
}

let httpFetcher = URLSessionHTTPFetcher()
let database = ResolutionDatabase.live

// Config-map vendor classes first, then the bespoke vendor one-offs, then
// generic forge resolution, and the installed-app fallback dead last. Order
// within each group is irrelevant - every `canHandle` is an exact, mutually
// exclusive match - but the last entry is the one broad predicate, so it has
// to stay last: anything it moves ahead of, it would hijack.
let providers: [OutdatedProvider] = config.sources.map { source in
    switch source {
    case .brew: BrewOutdatedProvider(client: brewClient)
    case .dotnet: DotnetToolProvider(lister: ProcessDotnetToolLister(), httpFetcher: httpFetcher)
    }
}
let sync = BrewNotesSync(
    providers: providers,
    archiveStore: FileArchiveStore(directory: URL(fileURLWithPath: config.archiveDirectory)),
    resolver: Resolver(sources: [
        JetBrainsProducts(httpFetcher: httpFetcher, database: database),
        SparkleAppcast(httpFetcher: httpFetcher, database: database),
        TagCompare(httpFetcher: httpFetcher, database: database),
        MarkdownChangelog(httpFetcher: httpFetcher, database: database),
        NewsFileChangelog(httpFetcher: httpFetcher, database: database),
        GNUPatchNotes(httpFetcher: httpFetcher, database: database),
        FirefoxReleaseNotes(httpFetcher: httpFetcher, database: database),
        VLCReleaseNotes(httpFetcher: httpFetcher, database: database),
        FFmpegChangelog(httpFetcher: httpFetcher, database: database),
        DotnetSdkReleaseNotes(httpFetcher: httpFetcher, database: database),
        NSSReleaseNotes(httpFetcher: httpFetcher, database: database),
        SQLiteReleaseNotes(httpFetcher: httpFetcher, database: database),
        ClaudeDesktopChangelog(httpFetcher: httpFetcher, database: database),
        ObsidianChangelog(httpFetcher: httpFetcher, database: database),
        WindowsAppChangelog(httpFetcher: httpFetcher, database: database),
        MicrosoftOpenJDKReleaseNotes(httpFetcher: httpFetcher, database: database),
        SteamClientUpdateNotes(httpFetcher: httpFetcher, database: database),
        AndroidStudioBlog(httpFetcher: httpFetcher, database: database),
        ZwiftLauncherNotes(httpFetcher: httpFetcher, database: database),
        MPG123News(httpFetcher: httpFetcher, database: database),
        BitcoinCoreReleaseNotes(httpFetcher: httpFetcher, database: database),
        LogiOptionsPlusReleaseNotes(httpFetcher: httpFetcher, database: database),
        ForgeReleases(httpFetcher: httpFetcher, database: database),
        GitLabReleases(httpFetcher: httpFetcher, database: database),
        AppBundleReleaseNotes(locator: CaskroomAppBundleLocator(), httpFetcher: httpFetcher),
    ]),
    config: config,
    logger: logger
)

// A banner is a heartbeat, so it must never be the thing that fails the run -
// a notifier error is logged and swallowed.
let notifier = NotifierSelection.resolve(archiveDirectoryPath: config.archiveDirectory)
let notify: (NotificationContent) -> Void = { content in
    guard config.notify else { return }
    do {
        try notifier.post(content)
    } catch {
        logger.warn("notification failed - \(error)")
    }
}

// The cask writes the agent's plist but cannot load it - see
// `NotifierAgentActivation`. Doing it here, ahead of the sync's network work,
// leaves the agent time to come up before the banner is posted at the end.
if config.notify, notifier is ResidentAgentNotifier {
    NotifierAgentActivation.activate(logger: logger)
}

do {
    // The listing prints from inside the sync, before prune and the first
    // fetch - see `BrewNotesSync.run(onOutdated:)`.
    let result = try await sync.run { print(OutdatedListing.render($0)) }

    if !result.trashedFiles.isEmpty {
        print("")
        print("Moved to Trash (\(result.trashedFiles.count)):")
        for file in result.trashedFiles {
            print("  - \(file.lastPathComponent)")
        }
    }

    if !result.newItems.isEmpty {
        print("")
        print("New release notes (\(result.newItems.count)):")
        for item in result.newItems {
            print("  - \(item.name) \(item.version)")
        }
        print("See: \(config.archiveDirectory)")
    } else if !result.outdated.isEmpty {
        print("")
        print("No new release notes.")
    }

    notify(NotificationSummary.render(result))
} catch {
    notify(NotificationSummary.renderFailure(error))
    BrewinatorCommand.exit(withError: error)
}
