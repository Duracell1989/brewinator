import Foundation

/// The heading convention a project's `NEWS` file uses. A case owns both how a
/// heading line is recognised and how the version is read out of it — the two
/// rules are inseparable, and one regex spanning every style reads worse than
/// one small regex per style.
enum NewsHeadingStyle: String, Sendable, Equatable, Codable {
    /// GNOME: "Overview of changes in 1.58.2, 05-08-2026", "Overview of
    /// Changes in GLib 2.88.0", "Overview of changes leading to 11.0.0".
    case gnome

    /// GnuPG: "Noteworthy changes in version 2.2.0 (2026-08-31)  [C47/A2/R0]".
    /// Shared by every project on the `gpg/*` mirrors.
    case gnupg

    /// poppler: "Release 26.09.0:". Its 2005-era entries drop the colon and
    /// trail a date instead — "Release 0.2.0  (Tue Apr  5 12:32:10 EDT 2005)",
    /// "Release 0.1 - no date yet" — and all three shapes are still in the one
    /// cumulative file.
    case poppler

    /// FreeType's `docs/CHANGES`: "CHANGES BETWEEN 2.14.3 and 2.15.0 (2026-Oct-12)".
    /// A section is named for the pair of versions it spans, and the version a
    /// release introduces is the *second* one.
    case freetype

    /// dav1d: "Changes for 1.5.5 'Sonic':". The quoted codename changes per
    /// minor and may contain spaces and parentheses; 0.2.2 also names its rc
    /// ("Changes for 0.2.2 (0.3.0-rc) 'Antelope':").
    case dav1d

    /// GnuTLS: "* Version 3.8.14 (released 2026-11-18)". Sub-sections are
    /// "** libgnutls: ...", so only a single-star heading names a version.
    case gnutls

    /// The version a heading line announces, or nil when the line is not a
    /// heading in this style.
    func version(of line: String) -> String? {
        switch self {
        case .gnome:
            return Self.gnomeVersion(of: line)
        case .gnupg:
            return Self.gnupgVersion(of: line)
        case .poppler:
            return Self.popplerVersion(of: line)
        case .freetype:
            return Self.freetypeVersion(of: line)
        case .dav1d:
            return Self.dav1dVersion(of: line)
        case .gnutls:
            return Self.gnutlsVersion(of: line)
        }
    }

    /// Headings vary ("...in 1.58.2, 05-08-2026", "...in GLib 2.88.0",
    /// "...leading to 11.0.0"), so the version is the last whitespace-separated
    /// token once the prefix and any trailing ", <date>" are stripped.
    private static func gnomeVersion(of line: String) -> String? {
        guard var rest = suffix(of: line, afterPattern: #"^Overview of [Cc]hanges (in|leading to)[ \t]+"#) else {
            return nil
        }
        if let commaIndex = rest.firstIndex(of: ",") {
            rest = String(rest[rest.startIndex..<commaIndex])
        }
        let tokens = rest.split(whereSeparator: { $0 == " " || $0 == "\t" })
        return tokens.last.map(String.init)
    }

    /// Mirror image of the GNOME rule: the version is the *first* token after
    /// the prefix, because everything after it — the "(2026-08-31)" date, the
    /// optional "[C47/A2/R0]" libtool triple — is trailing noise.
    private static func gnupgVersion(of line: String) -> String? {
        guard let rest = suffix(of: line, afterPattern: #"^Noteworthy changes in version[ \t]+"#) else {
            return nil
        }
        let tokens = rest.split(whereSeparator: { $0 == " " || $0 == "\t" })
        return tokens.first.map(String.init)
    }

    /// The GnuPG first-token rule plus a trailing colon to strip, which is what
    /// separates the modern "Release 26.09.0:" headings from the old ones that
    /// put a date after the version.
    private static func popplerVersion(of line: String) -> String? {
        guard let rest = suffix(of: line, afterPattern: #"^Release[ \t]+"#),
            var version = rest.split(whereSeparator: { $0 == " " || $0 == "\t" }).first.map(String.init)
        else {
            return nil
        }
        if version.hasSuffix(":") {
            version.removeLast()
        }
        return version.isEmpty ? nil : version
    }

    /// The token after "and" - the newer end of the span. Column-0 anchored for
    /// the same reason as poppler: body text mentions "CHANGES BETWEEN" in prose.
    /// The 2.3.x-era headings run the pair backwards ("2.3.10 and 2.3.9"), which
    /// makes them wrong here, but nothing that old is ever an upgrade target.
    private static func freetypeVersion(of line: String) -> String? {
        guard let rest = suffix(of: line, afterPattern: #"^CHANGES BETWEEN[ \t]+[0-9][0-9.]*[ \t]+and[ \t]+"#) else {
            return nil
        }
        return rest.split(whereSeparator: { $0 == " " || $0 == "\t" }).first.map(String.init)
    }

    /// The first token after the prefix; the codename and any "(rc)" after it
    /// are noise. Column-0 anchored like the others: bullets are indented.
    private static func dav1dVersion(of line: String) -> String? {
        guard let rest = suffix(of: line, afterPattern: #"^Changes for[ \t]+"#) else {
            return nil
        }
        return rest.split(whereSeparator: { $0 == " " || $0 == "\t" }).first.map(String.init)
    }

    /// The first token after the prefix; the "(released <date>)" is noise. A
    /// development section reads "(unreleased)" and still parses, which is
    /// harmless: the range starts at the target version, not the top.
    private static func gnutlsVersion(of line: String) -> String? {
        guard let rest = suffix(of: line, afterPattern: #"^\* Version[ \t]+"#) else {
            return nil
        }
        return rest.split(whereSeparator: { $0 == " " || $0 == "\t" }).first.map(String.init)
    }

    private static func suffix(of line: String, afterPattern pattern: String) -> String? {
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return nil }
        let range = NSRange(line.startIndex..<line.endIndex, in: line)
        guard let match = regex.firstMatch(in: line, range: range), let matchRange = Range(match.range, in: line) else {
            return nil
        }
        return String(line[matchRange.upperBound...])
    }
}

/// Extracts a *range* of version sections out of a `NEWS` file, from `newest`
/// down to `oldest` (exclusive). The range matters: pango 1.58.2 says only
/// "No changes" and the substance is in 1.58.1.
///
/// Starting at `newest` rather than at the top of the file is also what keeps
/// an in-development section out of the notes — every GnuPG NEWS file carries
/// an "(unreleased)" heading above the newest shipped one.
enum NewsRangeExtractor {
    static func extract(from text: String, newest: String, oldest: String, style: NewsHeadingStyle) -> String {
        var started = false
        var output: [String] = []

        for line in text.components(separatedBy: "\n") {
            if let version = style.version(of: line) {
                if !started {
                    if newest.isEmpty || version == newest {
                        started = true
                    } else {
                        continue
                    }
                } else if !oldest.isEmpty && version == oldest {
                    break
                }
            }
            if started {
                output.append(line)
            }
        }
        return output.joined(separator: "\n")
    }
}
