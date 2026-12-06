/// One ecosystem's answer to "what is outdated here". `BrewNotesSync` asks every
/// enabled provider, so adding an ecosystem means adding a provider, not
/// touching the sync.
protocol OutdatedProvider: Sendable {
    var source: PackageSource { get }

    /// Packages with whatever the note sources need to find them (`stableURL`,
    /// `homepage`, `headURL`) already merged in. Throws when the ecosystem's
    /// answer cannot be trusted - an empty list must only ever mean "nothing is
    /// outdated".
    func outdated() async throws -> [OutdatedPackageInfo]
}

/// Homebrew formulae and casks.
struct BrewOutdatedProvider: OutdatedProvider {
    let client: BrewClient

    var source: PackageSource { .brew }

    func outdated() async throws -> [OutdatedPackageInfo] {
        let outdated = try await client.outdated()

        // Unlike `outdated()`, a failed `brew info` must not abort the sync - it
        // only costs forge-repo resolution for the packages it covers. Queried
        // by full name so a tapped formula can't be shadowed by a core one.
        let formulaInfo = (try? await client.formulaInfo(names: outdated.formulae.map(\.fullName))) ?? [:]
        let caskInfo = (try? await client.caskInfo(names: outdated.casks.map(\.name))) ?? [:]

        return outdated.formulae.map { Self.enrich($0, with: formulaInfo) }
            + outdated.casks.map { Self.enrich($0, with: caskInfo) }
    }

    /// Joined on `fullName`, which both kinds' info dictionaries are keyed by:
    /// formulae by `full_name`, casks by `.token` (`outdated.rb:205` emits
    /// `name: c.token`, so a cask's `fullName` is that same token).
    private static func enrich(_ package: OutdatedPackageInfo, with info: [String: PackageURLInfo]) -> OutdatedPackageInfo {
        guard let match = info[package.fullName] else { return package }
        var enriched = package
        enriched.stableURL = match.stableURL
        enriched.homepage = match.homepage
        enriched.headURL = match.headURL
        return enriched
    }
}
