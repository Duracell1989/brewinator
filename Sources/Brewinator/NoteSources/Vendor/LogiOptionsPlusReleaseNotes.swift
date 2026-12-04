import Foundation

/// Logi Options+: Logitech's Release Notes page on marketplace.logi.com. The
/// cask names only a download URL and a marketing homepage, so nothing points
/// at a forge, and the app is closed-source.
///
/// The page is a Next.js app, but it is statically generated: every release
/// is already in the `__NEXT_DATA__` JSON in the HTML, so no JavaScript has to
/// run. Each release is `{ version, releaseDate, sections: [{ title, note }] }`
/// with `note` as Markdown. `version` is free text - `3.0.1033034 &
/// 3.0.1033036` for two builds shipped together, `2.7.970334 (macOS only)` for
/// a platform-specific one - so it is split on `&`, stripped of any
/// parenthetical and matched on the exact build number.
///
/// Casks only, for the same reason the other vendor sources are scoped by
/// kind.
struct LogiOptionsPlusReleaseNotes: NoteSource {
    private static let maxLines = 60
    private static let dataOpen = "<script id=\"__NEXT_DATA__\" type=\"application/json\">"

    private let httpFetcher: HTTPFetching
    private let database: ResolutionDatabase

    init(httpFetcher: HTTPFetching, database: ResolutionDatabase) {
        self.httpFetcher = httpFetcher
        self.database = database
    }

    func canHandle(_ package: OutdatedPackageInfo) -> Bool {
        package.name == "logi-options+" && package.kind == .cask
    }

    func fetch(_ package: OutdatedPackageInfo) async -> Result<ReleaseNotes, FetchError> {
        let url = database.logiOptionsPlusReleaseNotesURL

        let data: Data
        let status: Int
        do {
            (data, status) = try await httpFetcher.fetch(url)
        } catch {
            return .failure(.transient(reason: "\(package.name): \(error)"))
        }
        guard status == 200 else {
            return .failure(.transient(reason: "\(package.name): HTTP \(status)"))
        }
        guard let html = String(data: data, encoding: .utf8), let releases = Self.releases(in: html) else {
            // The page is up but the embedded data is gone or reshaped: the
            // markup changed, which a retry will not fix but must not freeze
            // into an archived stub either.
            return .failure(.transient(reason: "\(package.name): release data not found in page"))
        }

        let version = package.cleanCurrentVersion
        guard let release = releases.first(where: { Self.builds(of: $0.version).contains(version) }) else {
            return .success(ReleaseNotes(markdown: "_No release notes found for \(version) — \(url.absoluteString)_\n\n"))
        }

        let content = Self.render(release)
        let markdown = MarkdownSection.body(content, maxLines: Self.maxLines, link: url.absoluteString, linkLabel: "Full release notes")
        return .success(ReleaseNotes(markdown: markdown))
    }

    private static func releases(in html: String) -> [LogiRelease]? {
        guard let open = html.range(of: dataOpen),
            let close = html.range(of: "</script>", range: open.upperBound..<html.endIndex),
            let json = String(html[open.upperBound..<close.lowerBound]).data(using: .utf8),
            let decoded = try? JSONDecoder().decode(LogiNextData.self, from: json)
        else { return nil }
        return decoded.props.pageProps.releaseNotes
    }

    /// `3.0.1033034 & 3.0.1033036` -> both builds; `2.7.970334 (macOS only)` -> `2.7.970334`.
    private static func builds(of versionField: String) -> [String] {
        versionField.components(separatedBy: "&").map { part in
            let beforeNote = part.components(separatedBy: "(").first ?? part
            return beforeNote.trimmingCharacters(in: .whitespacesAndNewlines)
        }
    }

    private static func render(_ release: LogiRelease) -> String {
        let date = release.releaseDate.map { " (\($0))" } ?? ""
        var lines = ["### Options+ \(release.version)\(date)"]
        for section in release.sections ?? [] {
            let note = (section.note ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            guard !note.isEmpty else { continue }
            lines.append("")
            if let title = section.title, !title.isEmpty {
                lines.append("#### \(title)")
                lines.append("")
            }
            lines.append(note)
        }
        return lines.joined(separator: "\n")
    }
}

/// One entry of the page's `releaseNotes` array.
private struct LogiRelease: Decodable {
    let version: String
    let releaseDate: String?
    let sections: [LogiReleaseSection]?
}

private struct LogiReleaseSection: Decodable {
    let title: String?
    let note: String?
}

/// Only the path down to `releaseNotes`; everything else in `__NEXT_DATA__` is ignored.
private struct LogiNextData: Decodable {
    let props: LogiProps
}

private struct LogiProps: Decodable {
    let pageProps: LogiPageProps
}

private struct LogiPageProps: Decodable {
    let releaseNotes: [LogiRelease]
}
