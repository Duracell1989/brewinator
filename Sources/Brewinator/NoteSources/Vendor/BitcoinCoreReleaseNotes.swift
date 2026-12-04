import Foundation

/// Bitcoin Core: one page per release on bitcoincore.org, no forge repo on the
/// cask (it names only a bitcoincore.org download). The page is the project's
/// own release-notes document rendered as an article: upgrade and
/// compatibility boilerplate first, then "Notable changes", then low-level
/// changes and a long contributor list.
///
/// The notes start at "Notable changes" - the upgrade steps are the same on
/// every page - and stop before "Credits". A page without a "Notable changes"
/// heading falls back to the release-notes heading, then to the whole article.
///
/// A **404 is permanent**, as for VLC: the site publishes a page per release it
/// announces, and a version without one (`32.0` has none) would otherwise
/// retry the same 404 every day and never archive anything.
///
/// Casks only, like `VLCReleaseNotes`.
struct BitcoinCoreReleaseNotes: NoteSource {
    private static let maxLines = 80
    private static let articleOpen = "<article class=\"page\">"
    private static let startMarkers = ["<h1 id=\"notable-changes\">", "<h1 id=\"v"]
    private static let creditsMarker = "<h1 id=\"credits\">"

    private let httpFetcher: HTTPFetching
    private let database: ResolutionDatabase

    init(httpFetcher: HTTPFetching, database: ResolutionDatabase) {
        self.httpFetcher = httpFetcher
        self.database = database
    }

    func canHandle(_ package: OutdatedPackageInfo) -> Bool {
        package.name == "bitcoin-core" && package.kind == .cask
    }

    func fetch(_ package: OutdatedPackageInfo) async -> Result<ReleaseNotes, FetchError> {
        let outcome = await VersionedNotesPage.fetch(
            template: database.bitcoinCoreNotesURLTemplate,
            versionSlug: package.cleanCurrentVersion,
            packageName: package.name,
            notFound: .cacheableStub("bitcoincore.org published no release page for this version"),
            httpFetcher: httpFetcher
        )

        let html: String
        let url: URL
        switch outcome {
        case .failure(let error):
            return .failure(error)
        case .stub(let notes):
            return .success(notes)
        case .page(let pageHTML, let pageURL):
            html = pageHTML
            url = pageURL
        }

        let block = Self.extractNotes(from: html)
        let text = HTMLTextReducer.reduce(block).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else {
            return .success(ReleaseNotes(markdown: "_No release notes found — \(url.absoluteString)_\n\n"))
        }

        let content = "### Bitcoin Core \(package.cleanCurrentVersion)\n\n\(text)"
        let markdown = MarkdownSection.body(content, maxLines: Self.maxLines, link: url.absoluteString, linkLabel: "Full release notes")
        return .success(ReleaseNotes(markdown: markdown))
    }

    /// From the first start marker present inside the article through to the
    /// credits heading (or the article's end).
    private static func extractNotes(from html: String) -> String {
        guard let article = html.range(of: articleOpen) else { return "" }
        var body = String(html[article.upperBound...])
        if let end = body.range(of: "</article>") {
            body = String(body[..<end.lowerBound])
        }
        if let credits = body.range(of: creditsMarker) {
            body = String(body[..<credits.lowerBound])
        }
        for marker in startMarkers {
            if let start = body.range(of: marker) {
                return String(body[start.lowerBound...])
            }
        }
        return body
    }
}
