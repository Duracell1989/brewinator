import Foundation
import Testing

@testable import Brewinator

@Suite("NewsHeadingStyle")
struct NewsHeadingStyleTests {
    @Test("gnupg reads the version as the first token, ignoring the date and libtool triple")
    func gnupgHeadings() {
        #expect(NewsHeadingStyle.gnupg.version(of: "Noteworthy changes in version 2.2.0 (2026-08-31)   [C47/A2/R0]") == "2.2.0")
        #expect(NewsHeadingStyle.gnupg.version(of: "Noteworthy changes in version 2.5.22 (2026-08-31)") == "2.5.22")
        #expect(NewsHeadingStyle.gnupg.version(of: "Noteworthy changes in version 1.61 (2026-05-07) [C42/A42/R1]") == "1.61")
        #expect(NewsHeadingStyle.gnupg.version(of: "Noteworthy changes in version 2.2.1 (unreleased)   [C__/A_/R0]") == "2.2.1")
    }

    // Regression guard for lifting this out of GitLabReleases: these three
    // shapes are the ones pango/GLib/poppler actually ship.
    @Test("gnome reads the version as the last token, ignoring a project name and trailing date")
    func gnomeHeadings() {
        #expect(NewsHeadingStyle.gnome.version(of: "Overview of changes in 1.58.2, 05-08-2026") == "1.58.2")
        #expect(NewsHeadingStyle.gnome.version(of: "Overview of Changes in GLib 2.88.0") == "2.88.0")
        #expect(NewsHeadingStyle.gnome.version(of: "Overview of changes leading to 11.0.0") == "11.0.0")
    }

    /// One cumulative file spans 20 years of poppler, so the modern colon form
    /// and the 2005-era dated ones all have to parse.
    @Test("poppler reads the version as the first token, with or without the trailing colon")
    func popplerHeadings() {
        #expect(NewsHeadingStyle.poppler.version(of: "Release 26.09.0:") == "26.09.0")
        #expect(NewsHeadingStyle.poppler.version(of: "Release 0.2.0  (Tue Apr  5 12:32:10 EDT 2005)") == "0.2.0")
        #expect(NewsHeadingStyle.poppler.version(of: "Release 0.1 - no date yet") == "0.1")
        #expect(NewsHeadingStyle.poppler.version(of: "Release 0.1.1") == "0.1.1")
    }

    @Test("freetype reads the newer end of the span, ignoring the trailing date")
    func freetypeHeadings() {
        #expect(NewsHeadingStyle.freetype.version(of: "CHANGES BETWEEN 2.14.3 and 2.15.0 (2026-Oct-12)") == "2.15.0")
        #expect(NewsHeadingStyle.freetype.version(of: "CHANGES BETWEEN 2.3.11 and 2.3.12") == "2.3.12")
        #expect(NewsHeadingStyle.freetype.version(of: "  CHANGES BETWEEN 2.14.3 and 2.15.0") == nil)
        #expect(NewsHeadingStyle.freetype.version(of: "Release 26.09.0:") == nil)
        #expect(NewsHeadingStyle.poppler.version(of: "CHANGES BETWEEN 2.14.3 and 2.15.0 (2026-Oct-12)") == nil)
    }

    @Test("freetype range runs from the target section down to the installed one, exclusive")
    func freetypeRange() {
        let changes = """
            CHANGES BETWEEN 2.14.3 and 2.15.0 (2026-Oct-12)

              I. IMPORTANT CHANGES

              - Support for OFF5.

            CHANGES BETWEEN 2.14.2 and 2.14.3 (2026-Mar-22)

              - Older fix.
            """
        let result = NewsRangeExtractor.extract(from: changes, newest: "2.15.0", oldest: "2.14.3", style: .freetype)
        #expect(result.contains("Support for OFF5"))
        #expect(!result.contains("Older fix"))
    }

    /// Shapes from the real file: a codename that changes per minor, one with
    /// a parenthesised subtitle, and the 0.2.2 entry that names its rc.
    @Test("dav1d reads the version as the first token, ignoring the codename")
    func dav1dHeadings() {
        #expect(NewsHeadingStyle.dav1d.version(of: "Changes for 1.5.5 'Sonic':") == "1.5.5")
        #expect(NewsHeadingStyle.dav1d.version(of: "Changes for 1.3.0 'Tundra Peregrine Falcon (Calidus)':") == "1.3.0")
        #expect(NewsHeadingStyle.dav1d.version(of: "Changes for 0.2.2 (0.3.0-rc) 'Antelope':") == "0.2.2")
        #expect(NewsHeadingStyle.dav1d.version(of: "compared to 0.5.0:") == nil)
        #expect(NewsHeadingStyle.dav1d.version(of: " - Changes for 1.5.5 in the CLI") == nil)
        #expect(NewsHeadingStyle.poppler.version(of: "Changes for 1.5.5 'Sonic':") == nil)
    }

    @Test("dav1d range runs from the target section down to the installed one, exclusive")
    func dav1dRange() {
        let news = """
            Changes for 1.5.5 'Sonic':
            --------------------------

             - x86: fix an out-of-bounds read in high bitdepth SGR AVX-512 assembly

            Changes for 1.5.4 'Sonic':
            --------------------------

             - Older fix.
            """
        let result = NewsRangeExtractor.extract(from: news, newest: "1.5.5", oldest: "1.5.4", style: .dav1d)
        #expect(result.contains("out-of-bounds read"))
        #expect(!result.contains("Older fix"))
    }

    @Test("gnutls reads the version as the first token, ignoring the release date and sub-sections")
    func gnutlsHeadings() {
        #expect(NewsHeadingStyle.gnutls.version(of: "* Version 3.8.14 (released 2026-11-18)") == "3.8.14")
        #expect(NewsHeadingStyle.gnutls.version(of: "* Version 3.9.0 (unreleased)") == "3.9.0")
        #expect(NewsHeadingStyle.gnutls.version(of: "** libgnutls: Fix crash on certificate list memory allocation failure") == nil)
        #expect(NewsHeadingStyle.gnutls.version(of: "  * Version 3.8.14 (released 2026-11-18)") == nil)
        #expect(NewsHeadingStyle.gnupg.version(of: "* Version 3.8.14 (released 2026-11-18)") == nil)
    }

    @Test("gnutls real NEWS: the target section runs down to the installed one, exclusive")
    func gnutlsRealFixtureRange() throws {
        let news = try Fixture.string("gnutls-news-sample", extension: "txt")
        let result = NewsRangeExtractor.extract(from: news, newest: "3.8.14", oldest: "3.8.13", style: .gnutls)
        #expect(result.contains("certificate list memory allocation failure"))
        #expect(!result.contains("Version 3.8.13"))
        #expect(!result.contains("GnuTLS NEWS -- History of user-visible changes."))
    }

    @Test("the production database reads gnutls from its GitLab NEWS in the gnutls style")
    func liveDatabaseRegistersGnutls() {
        let spec = ResolutionDatabase.live.newsFileSources["gnutls"]
        #expect(spec?.headingStyle == .gnutls)
        #expect(spec?.url.absoluteString == "https://gitlab.com/gnutls/gnutls/-/raw/master/NEWS")
    }

    @Test("no style matches another's headings or ordinary prose")
    func stylesDoNotOverlap() {
        #expect(NewsHeadingStyle.gnome.version(of: "Noteworthy changes in version 2.2.0 (2026-08-31)") == nil)
        #expect(NewsHeadingStyle.gnupg.version(of: "Overview of changes in 1.58.2, 05-08-2026") == nil)
        #expect(NewsHeadingStyle.gnupg.version(of: " * Handle the new SIGINFO status line.  [T8368]") == nil)
        #expect(NewsHeadingStyle.gnome.version(of: "------------------------------------------------") == nil)
        #expect(NewsHeadingStyle.poppler.version(of: "Noteworthy changes in version 2.2.0 (2026-08-31)") == nil)
        #expect(NewsHeadingStyle.gnupg.version(of: "Release 26.09.0:") == nil)
        #expect(NewsHeadingStyle.gnome.version(of: "Release 26.09.0:") == nil)
        #expect(NewsHeadingStyle.dav1d.version(of: "Release 26.09.0:") == nil)
        #expect(NewsHeadingStyle.dav1d.version(of: "Noteworthy changes in version 2.2.0 (2026-08-31)") == nil)
        #expect(NewsHeadingStyle.gnupg.version(of: "Changes for 1.5.5 'Sonic':") == nil)
    }

    /// Every poppler body line is indented, so the column-0 anchor is the whole
    /// defence against a bullet that happens to start with the word.
    @Test("poppler does not match an indented line that starts with the same word")
    func popplerRequiresColumnZero() {
        #expect(NewsHeadingStyle.poppler.version(of: "         * Release notes are now generated") == nil)
        #expect(NewsHeadingStyle.poppler.version(of: "Released 26.09.0") == nil)
    }
}

@Suite("NewsRangeExtractor")
struct NewsRangeExtractorTests {
    private let news = """
        Noteworthy changes in version 3.0 (unreleased)
        ----------------------------------------------

         * Not shipped yet.

        Noteworthy changes in version 2.0 (2026-08-31)
        ----------------------------------------------

         * Second.

        Noteworthy changes in version 1.0 (2026-01-01)
        ----------------------------------------------

         * First.
        """

    @Test("the range is half-open: newest inclusive, oldest exclusive")
    func halfOpenRange() {
        let section = NewsRangeExtractor.extract(from: news, newest: "2.0", oldest: "1.0", style: .gnupg)
        #expect(section.contains("Second."))
        #expect(!section.contains("First."))
        #expect(!section.contains("Not shipped yet."))
    }

    @Test("an empty oldest runs to the end of the file")
    func openEndedRange() {
        let section = NewsRangeExtractor.extract(from: news, newest: "2.0", oldest: "", style: .gnupg)
        #expect(section.contains("Second."))
        #expect(section.contains("First."))
        #expect(!section.contains("Not shipped yet."))
    }

    @Test("an empty newest starts at the first heading in the file")
    func openStartedRange() {
        let section = NewsRangeExtractor.extract(from: news, newest: "", oldest: "2.0", style: .gnupg)
        #expect(section.contains("Not shipped yet."))
        #expect(!section.contains("Second."))
    }

    @Test("a newest version absent from the file yields nothing")
    func missingNewestYieldsNothing() {
        let section = NewsRangeExtractor.extract(from: news, newest: "9.9", oldest: "1.0", style: .gnupg)
        #expect(section.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
    }

    @Test("the wrong heading style matches no heading at all")
    func wrongStyleYieldsNothing() {
        let section = NewsRangeExtractor.extract(from: news, newest: "2.0", oldest: "1.0", style: .gnome)
        #expect(section.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
    }
}
