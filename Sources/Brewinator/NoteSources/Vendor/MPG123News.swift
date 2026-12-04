import Foundation

/// mpg123: one entry per release in the project's own news archive at
/// mpg123.de. No forge repo can be resolved - the formula names only the
/// mpg123.de tarball and homepage, the source lives in Subversion on
/// SourceForge, and SourceForge has no release objects.
///
/// The archive is one HTML page (~290 KB) holding every release back to 2000,
/// each as a `newsblock` whose title is `Releasing mpg123 version X.Y.Z:`.
/// Entries are matched on the exact version, so `1.33.8` never lands on
/// `1.33.80`, and a point release that has no entry of its own gets a
/// cacheable stub rather than the notes of its neighbour.
///
/// Formulae only: the name is the formula's, and the first claimant takes the
/// whole result.
struct MPG123News: NoteSource {
    private static let maxLines = 60
    private static let blockMarker = "<div class=\"newsblock\">"
    private static let bodyMarker = "<div class=\"newsbody\">"
    private static let dateMarker = "<span class=\"newsdate\">"
    private static let titleMarker = "<span class=\"newstitle\">"
    /// Every entry closes with a pointer to the download page; it is chrome.
    private static let footerMarker = "<p>Head over to"

    private let httpFetcher: HTTPFetching
    private let database: ResolutionDatabase

    init(httpFetcher: HTTPFetching, database: ResolutionDatabase) {
        self.httpFetcher = httpFetcher
        self.database = database
    }

    func canHandle(_ package: OutdatedPackageInfo) -> Bool {
        package.name == "mpg123" && package.kind == .formula
    }

    func fetch(_ package: OutdatedPackageInfo) async -> Result<ReleaseNotes, FetchError> {
        let url = database.mpg123NewsURL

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
        guard let html = String(data: data, encoding: .utf8), !html.isEmpty else {
            return .failure(.transient(reason: "\(package.name): news archive was empty or not valid UTF-8"))
        }

        let version = package.cleanCurrentVersion
        guard let entry = Self.entry(for: version, in: html) else {
            return .success(ReleaseNotes(markdown: "_No news entry found for \(version) — \(url.absoluteString)_\n\n"))
        }

        let text = HTMLTextReducer.reduce(Self.joiningListItems(entry.bodyHTML)).trimmingCharacters(in: .whitespacesAndNewlines)
        let heading = "### mpg123 \(version) (\(entry.date))"
        let content = text.isEmpty ? heading : "\(heading)\n\n\(text)"
        let link = "\(url.absoluteString)#\(entry.date)"
        return .success(ReleaseNotes(markdown: MarkdownSection.body(content, maxLines: Self.maxLines, link: link, linkLabel: "Full news archive")))
    }

    private struct Entry {
        let date: String
        let bodyHTML: String
    }

    /// The first block titled for exactly this version. Splitting on the block
    /// marker keeps each entry's date, title and body together without
    /// tracking nesting: a `newsblock` holds no other `newsblock`.
    private static func entry(for version: String, in html: String) -> Entry? {
        for block in html.components(separatedBy: blockMarker).dropFirst() {
            guard let title = text(of: titleMarker, in: block), isReleaseTitle(title, for: version) else { continue }
            guard let bodyStart = block.range(of: bodyMarker) else { continue }

            var body = String(block[bodyStart.upperBound...])
            if let footer = body.range(of: footerMarker) {
                body = String(body[..<footer.lowerBound])
            }
            return Entry(date: text(of: dateMarker, in: block) ?? "unknown date", bodyHTML: body)
        }
        return nil
    }

    /// The archive puts each item's text on the line after its `<li>`, and the
    /// reducer turns a `<li>` into a bullet on its own line - leaving a bare
    /// `-` above every entry. Pulling the text up onto the `<li>` line fixes
    /// that without touching the shared reducer, whose other callers write
    /// `<li>text</li>` on one line already.
    private static func joiningListItems(_ html: String) -> String {
        html.replacingOccurrences(of: "<li>\\s+", with: "<li>", options: .regularExpression)
    }

    /// `Releasing mpg123 version 1.34.0: ` - the version must end the title
    /// (before the colon), so a longer version sharing the prefix does not match.
    private static func isReleaseTitle(_ title: String, for version: String) -> Bool {
        let trimmed = title.trimmingCharacters(in: CharacterSet(charactersIn: ": \t\n"))
        return trimmed == "Releasing mpg123 version \(version)"
    }

    /// The text of the first element opened by `marker` (a `<span class=...>`).
    private static func text(of marker: String, in block: String) -> String? {
        guard let open = block.range(of: marker),
            let close = block.range(of: "</span>", range: open.upperBound..<block.endIndex)
        else { return nil }
        return String(block[open.upperBound..<close.lowerBound])
    }
}
