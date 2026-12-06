import Foundation

/// A tag-compare spec for upstreams that tag every release but publish no
/// release bodies — notes are reconstructed from the commit log between two
/// tags.
struct TagCompareSpec: Sendable, Equatable, Codable {
    /// `owner/repo` on GitHub; the full project path on GitLab, which may nest
    /// groups (`xorg/proto/xorgproto`).
    let repo: String
    let tagTemplate: String
    let subpath: String?
    /// The GitLab host serving `repo`. Nil means GitHub.
    var gitlabHost: String?
}

/// A `NEWS`-file source for an upstream that keeps well-structured release
/// notes in-tree but publishes nothing a forge API can return.
struct NewsFileSpec: Sendable, Equatable, Codable {
    let url: URL
    let headingStyle: NewsHeadingStyle
}

/// A GNU project whose Homebrew version is `<release>.<patch level>` rather
/// than an upstream release — the notes for a bump live in the numbered patch
/// reports, not in any release object or `NEWS` entry.
struct GNUPatchSpec: Sendable, Equatable, Codable {
    /// `%release` -> `8.3`, `%compact` -> `83`, `%patch` -> `004`.
    let urlTemplate: String
}

/// The public half of the config split - where release notes actually live for
/// each supported package. The private half is `UserConfig`.
///
/// Swift literals rather than a bundled JSON resource: it changes only
/// alongside code and gets compile-time checking. `Codable` is speculative -
/// nothing decodes this today.
struct ResolutionDatabase: Sendable, Equatable, Codable {
    let forgeHosts: [ForgeHost]
    let repoOverrides: [String: String]
    let tagCompareSpecs: [String: TagCompareSpec]
    let sparkleFeeds: [String: URL]
    let jetbrainsCodes: [String: String]
    let markdownChangelogSources: [String: URL]
    /// `CHANGELOG.md` read at the release's own git ref, for projects that cut
    /// patch releases off a branch so `main`'s changelog lags the tag. `%s` is
    /// the exact target version, which is also the tag name.
    let taggedChangelogURLTemplates: [String: String]
    let newsFileSources: [String: NewsFileSpec]
    let gnuPatchProjects: [String: GNUPatchSpec]
    let gitlabStubPattern: String
    let gitlabStubMaxLength: Int
    let gitlabNewsFiles: [String]
    let downloadHostForges: [DownloadHostForge]

    /// %s = exact target version.
    let firefoxNotesURLTemplate: String
    /// %s = exact target version.
    let vlcNotesURLTemplate: String
    /// %s = exact target version; one page per release at bitcoincore.org.
    let bitcoinCoreNotesURLTemplate: String
    /// %s = git ref (`release/<major.minor>` or `master`).
    let ffmpegChangelogURLTemplate: String
    /// %s = channel (major.minor).
    let dotnetReleasesURLTemplate: String
    let dotnetNotableChangesHeading: String
    /// %s = exact target version with dots swapped for underscores (`3.128` ->
    /// `3_128`) — the Sphinx page's own filename convention.
    let nssNotesURLTemplate: String
    /// %s = exact target version with dots swapped for underscores (`3.54.0` ->
    /// `3_54_0`) — the release log's own filename convention.
    let sqliteNotesURLTemplate: String
    let windowsAppURL: URL
    /// Steam Client news (app 593110), `patchnotes` tag; one post per client build.
    let steamClientNewsURL: URL
    /// The Microsoft Build of OpenJDK release notes page, one `<h3>` per version.
    let microsoftOpenJDKReleaseNotesURL: URL
    /// The `claude` Desktop cask's changelog page.
    let claudeDesktopChangelogURL: URL
    /// `owner/repo`.
    let obsidianRepo: String
    let androidStudioFeedURL: URL
    /// Base of the Zwift forum (Discourse); the launcher notes are forum posts.
    let zwiftForumURL: URL
    /// mpg123's news archive: one page, one `newsblock` per release.
    let mpg123NewsURL: URL
    /// Logitech's Options+ Release Notes page; the data is embedded as `__NEXT_DATA__` JSON.
    let logiOptionsPlusReleaseNotesURL: URL

    static let live = ResolutionDatabase(
        forgeHosts: [
            ForgeHost(host: "github.com", dialect: .github),
            ForgeHost(host: "gitea.com", dialect: .gitea),
            ForgeHost(host: "codeberg.org", dialect: .gitea),
            ForgeHost(host: "gitlab.com", dialect: .gitlab),
            ForgeHost(host: "gitlab.gnome.org", dialect: .gitlab),
            ForgeHost(host: "gitlab.freedesktop.org", dialect: .gitlab),
        ],
        // Only entries that no URL on the formula/cask exposes. `node` and
        // `pango` used to live here; both name their forge in `head do`, so
        // head-URL scanning now resolves them to the same repo. `signal` stays:
        // casks have no head URL at all. `scroll-reverser` is the same case: the
        // cask homepage and download are both on pilotmoon.com, but the project
        // publishes release notes as GitHub release bodies. `little-cms2` too:
        // tarball on SourceForge, homepage littlecms.com, no head, while the
        // notes are GitHub release bodies tagged `lcms2.<version>`.
        repoOverrides: [
            "little-cms2": "mm2/Little-CMS",
            "scroll-reverser": "pilotmoon/Scroll-Reverser",
            "signal": "signalapp/Signal-Desktop",
        ],
        tagCompareSpecs: [
            // X.Org tags every release but publishes no release object, NEWS or
            // ChangeLog - the tag annotation is just "xorgproto 2026.1" under a
            // PGP signature - so the commit log between tags is the only prose.
            // The formula names no forge at all (tarball on
            // xorg.freedesktop.org/archive, homepage www.x.org, no head), and a
            // `downloadHostForges` prefix cannot supply the project path
            // because it is not a segment of that URL.
            "xorgproto": TagCompareSpec(
                repo: "xorg/proto/xorgproto",
                tagTemplate: "xorgproto-%s",
                subpath: nil,
                gitlabHost: "gitlab.freedesktop.org"
            ),
            // The X.Org client libraries share xorgproto's situation: tarballs on
            // xorg.freedesktop.org/archive, no forge on the formula, tags but no
            // release objects. Their tags keep the upstream capitalisation
            // (`libX11-1.8.14`, `libXrender-0.9.13`) while the GitLab paths and
            // the Homebrew names are lowercase, so the template cannot be
            // derived from the key.
            "libx11": TagCompareSpec(
                repo: "xorg/lib/libx11",
                tagTemplate: "libX11-%s",
                subpath: nil,
                gitlabHost: "gitlab.freedesktop.org"
            ),
            "libxrender": TagCompareSpec(
                repo: "xorg/lib/libxrender",
                tagTemplate: "libXrender-%s",
                subpath: nil,
                gitlabHost: "gitlab.freedesktop.org"
            ),
            // Same situation again; `libxcb` is the one lowercase tag.
            "libxau": TagCompareSpec(
                repo: "xorg/lib/libxau",
                tagTemplate: "libXau-%s",
                subpath: nil,
                gitlabHost: "gitlab.freedesktop.org"
            ),
            "libxcb": TagCompareSpec(
                repo: "xorg/lib/libxcb",
                tagTemplate: "libxcb-%s",
                subpath: nil,
                gitlabHost: "gitlab.freedesktop.org"
            ),
            "libxdmcp": TagCompareSpec(
                repo: "xorg/lib/libxdmcp",
                tagTemplate: "libXdmcp-%s",
                subpath: nil,
                gitlabHost: "gitlab.freedesktop.org"
            ),
            "libxext": TagCompareSpec(
                repo: "xorg/lib/libxext",
                tagTemplate: "libXext-%s",
                subpath: nil,
                gitlabHost: "gitlab.freedesktop.org"
            ),
            // Do not "fix" this back to Proton's own version.json feed: its
            // `ReleaseNotes` array is empty on every release ever published, and
            // `ProtonMail/inbox-desktop` was archived 2025-03 with its source
            // removed. The commit log between tags is the only real source.
            "proton-mail": TagCompareSpec(
                repo: "ProtonMail/WebClients",
                tagTemplate: "proton-inbox-desktop@%s",
                subpath: "applications/inbox-desktop"
            ),
        ],
        sparkleFeeds: [
            "vivaldi": URL(string: "https://update.vivaldi.com/update/1.0/public/mac/appcast.xml")!,
            // The Unarchiver updates through MacPaw's DevMate, which has no
            // `SUFeedURL` for `AppBundleReleaseNotes` to discover, so the feed
            // is registered. It is Sparkle-shaped: each item names its version
            // in `sparkle:shortVersionString` and links an HTML notes page.
            "the-unarchiver": URL(string: "https://updateinfo.devmate.com/com.macpaw.site.theunarchiver/updates.xml")!,
        ],
        jetbrainsCodes: [
            "jetbrains-toolbox": "TBA"
        ],
        markdownChangelogSources: [
            "claude-code": URL(string: "https://raw.githubusercontent.com/anthropics/claude-code/main/CHANGELOG.md")!,
            // Proton Pass desktop is built from the WebClients monorepo, which
            // nothing on the cask names: the homepage is a marketing page, the
            // download URL is proton.me, and casks carry no head URL to scan —
            // so forge resolution has nothing to go on and the placeholder is
            // correct rather than broken. Not a `tagCompareSpecs` entry like
            // `proton-mail` above: that one diffs commit subjects only because
            // inbox-desktop ships no changelog, whereas pass-desktop keeps a
            // curated one in the tree. Proton's own version.json is no use for
            // either — Pass publishes no `ReleaseNotes` key at all.
            //
            // Read from `main`, not from the release tag: a cask bumped before
            // Proton merges the entry then falls through to the no-entry
            // message instead of 404ing the whole fetch.
            "proton-pass": URL(string: "https://raw.githubusercontent.com/ProtonMail/WebClients/main/applications/pass-desktop/CHANGELOG.md")!,
        ],
        taggedChangelogURLTemplates: [
            // rustup tags every release with the bare version but has never
            // published a GitHub Release, and `main`'s CHANGELOG.md stops at the
            // last minor (1.29.0) because patch releases are cut elsewhere. The
            // changelog at the tag carries the curated section, so read it
            // there; the commit log between tags was mostly dependency-bot and
            // CI noise, listed oldest first.
            "rustup": "https://raw.githubusercontent.com/rust-lang/rustup/%s/CHANGELOG.md"
        ],
        // The whole GnuPG family resolves through here rather than through
        // `repoOverrides`. Their canonical host is git.gnupg.org, whose gitweb
        // is intermittently offline behind a 429 against scrapers; the official
        // `gpg/*` GitHub mirrors are reachable but publish zero releases, so
        // pointing forge resolution at them would only trade the no-forge
        // placeholder for an empty releases page — and, being an early-return
        // contract, would block this source from ever running. The in-tree NEWS
        // file is the only machine-readable source that actually carries notes.
        // Read from `master` rather than from the release tag: NEWS is cumulative,
        // so one static URL serves every version, and `NewsRangeExtractor` starting
        // at the target version is what keeps the "(unreleased)" section at the top
        // of the file out of the notes.
        newsFileSources: [
            "gnupg": NewsFileSpec(url: URL(string: "https://raw.githubusercontent.com/gpg/gnupg/master/NEWS")!, headingStyle: .gnupg),
            "gpgme": NewsFileSpec(url: URL(string: "https://raw.githubusercontent.com/gpg/gpgme/master/NEWS")!, headingStyle: .gnupg),
            "gpgmepp": NewsFileSpec(url: URL(string: "https://raw.githubusercontent.com/gpg/gpgmepp/master/NEWS")!, headingStyle: .gnupg),
            "libassuan": NewsFileSpec(url: URL(string: "https://raw.githubusercontent.com/gpg/libassuan/master/NEWS")!, headingStyle: .gnupg),
            // The formula downloads from a gnupg.org mirror, so no forge resolves,
            // and gitlab.com/gnutls/gnutls has tags but no release objects.
            "gnutls": NewsFileSpec(url: URL(string: "https://gitlab.com/gnutls/gnutls/-/raw/master/NEWS")!, headingStyle: .gnutls),
            "libgcrypt": NewsFileSpec(url: URL(string: "https://raw.githubusercontent.com/gpg/libgcrypt/master/NEWS")!, headingStyle: .gnupg),
            "libgpg-error": NewsFileSpec(url: URL(string: "https://raw.githubusercontent.com/gpg/libgpg-error/master/NEWS")!, headingStyle: .gnupg),
            "libksba": NewsFileSpec(url: URL(string: "https://raw.githubusercontent.com/gpg/libksba/master/NEWS")!, headingStyle: .gnupg),
            "npth": NewsFileSpec(url: URL(string: "https://raw.githubusercontent.com/gpg/npth/master/NEWS")!, headingStyle: .gnupg),
            "pinentry": NewsFileSpec(url: URL(string: "https://raw.githubusercontent.com/gpg/pinentry/master/NEWS")!, headingStyle: .gnupg),
            // poppler is on a forge brewinator can talk to, and resolves there
            // now that head URLs are scanned — but gitlab.freedesktop.org has
            // zero release objects for it, so that path can only ever report
            // "No releases published". Same trade as the GnuPG mirrors above.
            // This source runs first, so the NEWS file wins either way.
            "poppler": NewsFileSpec(url: URL(string: "https://gitlab.freedesktop.org/poppler/poppler/-/raw/master/NEWS")!, headingStyle: .poppler),
            // The formula downloads from SourceForge and the homepage is
            // freetype.org, so no forge resolves from any URL on it. The
            // gitlab.freedesktop.org project exists but publishes no release
            // objects (the API returns `[]`); `docs/CHANGES` is the only prose.
            "freetype": NewsFileSpec(
                url: URL(string: "https://gitlab.freedesktop.org/freetype/freetype/-/raw/master/docs/CHANGES")!,
                headingStyle: .freetype
            ),
            // The formula names only code.videolan.org, which is no supported
            // forge and sits behind the same Anubis wall as VLC's GitLab, so NEWS,
            // tags and releases all return a challenge page. VideoLAN's read-only
            // GitHub mirror is reachable but has one release object (0.1.0, 2018),
            // so a `repoOverrides` entry would only report "No releases published".
            // The in-tree NEWS carries a curated section per release.
            "dav1d": NewsFileSpec(url: URL(string: "https://raw.githubusercontent.com/videolan/dav1d/master/NEWS")!, headingStyle: .dav1d),
        ],
        gnuPatchProjects: [
            // Chet Ramey ships fixes for both of these as numbered patch files
            // instead of point releases, and Homebrew encodes the applied patch
            // count as the version's last component: `readline 8.3.6` is
            // upstream 8.3 with patches 001-006 applied, against a `url` still
            // pinned at `readline-8.3.tar.gz`. No forge and no NEWS entry
            // covers that bump - see `GNUPatchNotes`. The two projects' patch
            // reports are laid out identically, so one source handles both.
            //
            // A package here must not also appear in `newsFileSources`:
            // `NewsFileChangelog` is ahead of `GNUPatchNotes` in the source
            // list and would claim it first, on a file that documents only the
            // release the patches apply to.
            "bash": GNUPatchSpec(urlTemplate: "https://ftp.gnu.org/gnu/bash/bash-%release-patches/bash%compact-%patch"),
            "readline": GNUPatchSpec(urlTemplate: "https://ftp.gnu.org/gnu/readline/readline-%release-patches/readline%compact-%patch"),
        ],
        gitlabStubPattern: "^the .* release\\.?$",
        gitlabStubMaxLength: 30,
        gitlabNewsFiles: ["NEWS", "NEWS.md", "ChangeLog.md"],
        // GNOME formulae name a download host and a documentation homepage,
        // and most carry no `head do` at all, so nothing on them points at a
        // forge - librsvg, glib and gdk-pixbuf all reported "No forge repo
        // detected" against a GitLab that publishes real releases for every
        // version. `gitlab.gnome.org` is already a known forge host; only the
        // link from the tarball URL to it was missing.
        downloadHostForges: [
            DownloadHostForge(downloadPrefix: "download.gnome.org/sources/", forgeHost: "gitlab.gnome.org", owner: "GNOME")
        ],
        firefoxNotesURLTemplate: "https://www.firefox.com/en-US/firefox/%s/releasenotes/",
        // The cask names get.videolan.org and a marketing homepage, and casks
        // carry no head URL, so nothing on it points at a forge. Adding
        // code.videolan.org as a forge host would not have helped: its
        // releases API returns `[]` for videolan/vlc, and the host is behind an
        // Anubis proof-of-work wall that turns repeated raw fetches into
        // challenge pages - see `VLCReleaseNotes`. www.videolan.org publishes a
        // per-version page instead, and is not gated.
        vlcNotesURLTemplate: "https://www.videolan.org/vlc/releases/%s.html",
        bitcoinCoreNotesURLTemplate: "https://bitcoincore.org/en/releases/%s/",
        ffmpegChangelogURLTemplate: "https://raw.githubusercontent.com/FFmpeg/FFmpeg/%s/Changelog",
        dotnetReleasesURLTemplate: "https://builds.dotnet.microsoft.com/dotnet/release-metadata/%s/releases.json",
        dotnetNotableChangesHeading: "### Notable Changes",
        nssNotesURLTemplate: "https://firefox-source-docs.mozilla.org/security/nss/releases/nss_%s.html",
        sqliteNotesURLTemplate: "https://sqlite.org/releaselog/%s.html",
        windowsAppURL: URL(string: "https://learn.microsoft.com/en-us/windows-app/whats-new")!,
        steamClientNewsURL: URL(string: "https://api.steampowered.com/ISteamNews/GetNewsForApp/v2/?appid=593110&count=20&maxlength=0&tags=patchnotes")!,
        microsoftOpenJDKReleaseNotesURL: URL(string: "https://learn.microsoft.com/en-us/java/openjdk/release-notes")!,
        claudeDesktopChangelogURL: URL(string: "https://claude.com/docs/cowork/changelog.md")!,
        obsidianRepo: "obsidianmd/obsidian-releases",
        androidStudioFeedURL: URL(string: "https://androidstudio.googleblog.com/feeds/posts/default?alt=json&max-results=25")!,
        zwiftForumURL: URL(string: "https://forums.zwift.com")!,
        mpg123NewsURL: URL(string: "https://www.mpg123.de/cgi-bin/news.cgi")!,
        logiOptionsPlusReleaseNotesURL: URL(string: "https://marketplace.logi.com/releasenotes/optionsplus/en")!
    )
}
