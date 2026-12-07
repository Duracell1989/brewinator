# Changelog

All notable changes to this project are documented here.

The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and this project uses [Semantic Versioning](https://semver.org/spec/v2.0.0.html). Versions before `1.0.0` may change behaviour in a minor bump.

The release workflow reads the section matching the tag it is building, and fails if there isn't one.

## [Unreleased]

## [0.22.0] - 2026-12-07

### Added

- `brewinator pins` compares the .NET tools pinned in your repos' `dotnet-tools.json` (repo root or `.config/`) with the newest stable version on NuGet, and shows which repos are behind. A report only: nothing is archived, and a failed NuGet lookup shows that tool as unknown instead of failing the report.
- `dotnetRepoRoots` setting, the folders `pins` searches (children and grandchildren of each). Empty by default; `brewinator config set dotnetRepoRoots ~/Repos`. A config file without the key keeps loading.

## [0.21.0] - 2026-12-06

### Added

- Global .NET tools as a second source. `brewinator config set sources brew,dotnet` also compares `dotnet tool list -g` with NuGet (stable versions only) and archives release notes from the repository each package's nuspec names. The default stays `["brew"]`, so an upgrade changes nothing until you opt in, and a config file without the `sources` key keeps loading.
- Archived notes are named for their source: `[brew] node (formula) - 23.0.0.md`, `[dotnet] ilspycmd (dotnetTool) - 11.2.0.md`. Notes archived before the prefix existed keep working: they still count as the existing note, so nothing is fetched twice, and they are pruned once the package is upgraded.

### Changed

- The default archive folder for a new config is `~/Mac Updates` (was `~/Brew Release Notes`). An existing config keeps its path.
- A source that cannot be read (garbled `brew outdated`, NuGet unreachable) keeps its archived notes instead of reading as "nothing outdated". The run throws only when every enabled source fails.

## [0.20.0] - 2026-12-06

### Added

- `the-unarchiver` reads MacPaw's DevMate feed (`updateinfo.devmate.com`), instead of reporting "No forge repo detected". The app updates through DevMate, so it carries no `SUFeedURL` for the installed-app fallback to find; the feed is Sparkle-shaped and links an HTML notes page per version.

### Fixed

- A Sparkle feed that does not list the requested version now archives "No release notes in the Sparkle feed" instead of the newest item's notes under the wrong version. Forge release lists keep the newest-release fallback.

## [0.19.0] - 2026-12-04

### Added

- `libxau`, `libxcb`, `libxdmcp` and `libxext` read the commit log between their tags on gitlab.freedesktop.org, like `libx11` and `libxrender`. Their tags keep the upstream capitalisation (`libXau-1.0.12`, `libxcb-1.17.0`).
- `gnutls` reads its `NEWS` file on gitlab.com with a new `gnutls` heading style (`* Version 3.8.14 (released 2026-11-18)`), instead of reporting "No forge repo detected". The formula names only a gnupg.org mirror, and the GitLab project publishes no release objects.
- `bitcoin-core` reads the per-release page on bitcoincore.org, from "Notable changes" to just before the credits. A version with no page, such as `32.0`, gets a cacheable stub rather than a daily retry.
- `mpg123` reads its release entry from the project's news archive at mpg123.de instead of reporting "No forge repo detected". The formula names only the mpg123.de tarball and SourceForge, which publishes no release objects; the entry is matched on the exact version and a release with no entry gets a cacheable stub.
- `logi-options+` reads its release notes from Logitech's Release Notes page instead of reporting "No forge repo detected". The page is statically generated, so the releases are taken from its embedded `__NEXT_DATA__` JSON; a combined entry such as `3.0.1033034 & 3.0.1033036` matches either build, and a `(macOS only)` suffix is ignored.
- `dav1d` reads its in-tree `NEWS` from VideoLAN's GitHub mirror with a new `dav1d` heading style instead of reporting "No forge repo detected". The formula names only code.videolan.org, which sits behind an Anubis wall, and the mirror publishes no release objects; each NEWS section is headed "Changes for 1.5.5 'Sonic':".
- `little-cms2` reads its GitHub release bodies on `mm2/Little-CMS` instead of reporting "No forge repo detected". The formula names only SourceForge and littlecms.com, so a `repoOverrides` entry supplies the repo. Release matching now also accepts a tag that is the version behind a name prefix (`lcms2.20`, `release-1.2`) before falling back to the newest release, so a later rc is no longer shown as the target's notes. Exact tags still win, and `12.20` or `1.2.20` do not match `2.20`.

## [0.18.1] - 2026-11-05

### Fixed

- `rustup` notes now cover every release between the installed and the new version instead of only the newest, so upgrading across several releases no longer hides an intermediate one (1.29.2 was a security release). Tagged changelogs step over `[Unreleased]` and prerelease blocks inside that range.
- The newest-section fallback of a fixed-URL changelog no longer picks an `[Unreleased]` block as the newest release.

## [0.18.0] - 2026-11-05

### Added

- `rustup` reads its curated `CHANGELOG.md` at the release tag instead of archiving "No matching release found". The project tags every release but publishes no GitHub Release, and `main`'s changelog stops at the last minor because patch releases are cut elsewhere, so the section for 1.29.3 only exists at the tag. `MarkdownChangelog` now also reads `## [1.29.3] - 2026-11-03` headings and per-version URL templates (`taggedChangelogURLTemplates`).
- A single `_Skipped - no release notes.md` file in the archive lists every outdated package that is skipped, with versions and the reason (built-in skip list entries carry their own; yours say "on your skip list"). A skipped package no longer looks like a fetch that silently failed. The file is rewritten when the set changes and moved to the Trash when nothing outdated is skipped.

## [0.17.0] - 2026-10-28

### Added

- `steam` reads Valve's "Steam Client Update" post for the build instead of reporting "No forge repo detected". The cask version is `6.1,<build timestamp>,<sha1>` and the posts carry no version, so the first post at or after the build time (within three days) is used; Steam BBCode is converted to Markdown.
- `microsoft-openjdk` and the pinned `microsoft-openjdk@N` casks read their section of Microsoft's OpenJDK release notes page instead of reporting "No forge repo detected". The casks name only an `aka.ms` redirect and the homepage, so no forge resolves; the page has an `OpenJDK <version>` heading per release, respins included.

## [0.16.1] - 2026-10-22

### Fixed

- `claude` (Claude Desktop) notes work again. The changelog page dropped its `<Update label="vX" description="DATE">` blocks for plain `**vX**` label lines with no date, so `ClaudeDesktopChangelog` matched nothing and archived "No changelog entry found" for 3.1623.0 and 3.1623.1. Both shapes are read now; a bold-label block has no date in its header.

## [0.16.0] - 2026-10-22

### Changed

- `deepl` joins the built-in skip list. Its Sparkle appcast items carry no notes and no notes link, and the vendor publishes no Mac changelog; the only one on its site covers the API.

### Added

- `scroll-reverser` resolves through `repoOverrides` to `pilotmoon/Scroll-Reverser` instead of reporting "No forge repo detected". The cask names only pilotmoon.com, so no forge is exposed by any URL, but the GitHub project publishes a release per version.

## [0.15.0] - 2026-10-19

### Added

- `freetype` resolves through `NewsFileChangelog` with a new `freetype` heading style instead of reporting "No forge repo detected". The formula downloads from SourceForge and the homepage is freetype.org, so no forge resolves, and the gitlab.freedesktop.org project publishes no release objects. `docs/CHANGES` is the only prose; each section is headed "CHANGES BETWEEN 2.14.3 and 2.15.0", and the version a release introduces is the second one.
- `libx11` and `libxrender` resolve through `TagCompare` instead of reporting "No forge repo detected". Same situation as `xorgproto`: tarballs on `xorg.freedesktop.org/archive`, no forge on the formula, tags but no release objects. The tags keep upstream's capitalisation (`libX11-1.8.14`, `libXrender-0.9.13`), so each spec carries its own template.

### Changed

- `libunistring` joins the built-in skip list. GNU publishes its `NEWS` only on Savannah, which answers scrapers with a 502, and the GitHub mirror has been frozen at 1.0 since 2022.

## [0.14.0] - 2026-10-15

### Added

- `zwift` resolves through a new `ZwiftLauncherNotes` source instead of reporting "No forge repo detected". The cask tracks the Launcher, which Zwift announces as a forum post titled "Zwift Launcher for macOS v 1.1.19 [October 2026]". The title carries the month, so the topic is found through the Discourse search endpoint and its first post is the note. A missing topic stays transient, since Homebrew can bump the cask before the post is up.

### Changed

- `SQLiteReleaseNotes` caps a note at 150 lines instead of the usual 60. A SQLite release log is one flat list with wrapped, nested items, and 60 cut 3.54.0 off before its Windows and performance entries.

## [0.13.0] - 2026-10-12

### Added

- `sqlite` resolves through a new `SQLiteReleaseNotes` source instead of reporting "No forge repo detected". Upstream is Fossil, which `ForgeRepoResolver` does not speak, but sqlite.org publishes one hand-written page per version (`releaselog/3_54_0.html`). The `Hashes:` footer (source ID and SHA3 of `sqlite3.c`) is dropped as build provenance. A 404 stays transient, since Homebrew can bump the formula before the page is up.
- `xorgproto` resolves through `TagCompare` instead of reporting "No forge repo detected". The formula names no forge anywhere (tarball on `xorg.freedesktop.org/archive`, homepage `www.x.org`, no head URL), and gitlab.freedesktop.org publishes no release objects, `NEWS` or `ChangeLog` for it; the tags are PGP-signed with only "xorgproto 2026.1" as the message. The commit log between tags is the only prose, and for 2025.1 to 2026.1 it is 11 real changes (keysyms additions, a RandR reply-padding fix, licence cleanup).
- `TagCompareSpec` takes an optional `gitlabHost`. Nil keeps the GitHub behaviour unchanged. On GitLab the project path may nest groups, so it is sent as one percent-encoded segment (`xorg%2Fproto%2Fxorgproto`), and commit messages are read from the top level of each commit rather than from under `commit`. The "Full diff" link names the host.

## [0.12.3] - 2026-09-25

### Changed

- `ca-certificates` joins the built-in skip list. It is not a release: curl.se regenerates the PEM bundle from Mozilla's `certdata.txt` on a cron and names the file after the day it ran, which Homebrew takes as the version, so no release object exists behind any bump. Forge resolution failing was a symptom rather than the cause - pointing it at `curl/curl` would surface curl's own releases, and the homepage the formula names carries only a date, SHA256 and certificate count per bundle, with no prose to extract. Diagnosed on the 2026-08-13 -> 2026-09-25 bump, whose two bundles are byte-identical apart from the extraction timestamp and the `certdata.txt` hash in the header comment: same 121 certificates, same bytes. What a reader would actually want from a trust-store bump is which anchors moved, and that is a diff of two bundles rather than a document to fetch - out of scope for a note source.

## [0.12.2] - 2026-09-23

### Fixed

- A 404 from videolan.org is now archived once instead of retried forever. VideoLAN publishes a page per *release*, and its four-component point releases never get one - `3.0.17.3`, `3.0.17.4` and `3.0.11.1` all 404 today while `3.0.16` and `3.0.18` are 200. Treating that as transient, copied from `FirefoxReleaseNotes` where a late-published page is a real possibility, meant a bump to such a version would re-fetch the same 404 on every daily run and never write an archive file - strictly worse than the "No forge repo detected" placeholder it replaced, which at least archived once and stopped. Every other non-200 stays transient.
- `VLCReleaseNotes` claims casks only. A formula sharing the name would otherwise be sent to a videolan.org URL built from its own version and never reach its real notes, since the first claimant takes the whole result. The test asserting this had named the guarantee without exercising it.
- An `<h1>` whose text sits on a following line no longer hands the block to the next heading. It used to be skipped as an empty heading, which started capture at the evergreen "3.0 Highlights" marketing section instead - archived as that version's release notes, once and permanently, with no warn line, because a non-empty result is a success.
- Heading detection is case-insensitive and accepts a tab after the tag name, matching what `HTMLTextReducer.containsOpen` already does, and reads only the `<h1>` element's own text so a sibling on the same line stays out of the heading.
- A 200 response with an undecodable or empty body no longer reports itself as "HTTP 200" - that line is the only surface a failed fetch gets, and naming the status as the cause hid the real one.

### Changed

- The release is created as a **draft** and published only after its asset is verified. Passing the zip to `gh release create` as an argument already did that internally - draft, upload, publish - so splitting the upload out in 0.12.1 quietly gave up the atomicity: the tag went public and asset-less for the length of the upload, and a failed upload would strand an empty *published* release that the next attempt could not recreate. Creating only when the release is absent makes every step idempotent, so a job that dies partway can simply be re-run.
- The gate no longer reads the API's `assets` array. That array read empty for v0.12.0 and v0.12.1 while both files downloaded fine, which is what prompted a needless 0.12.1 in the first place, so gating on it trades a missing asset for a false alarm on a good release. The asset is downloaded back and checksummed against the zip that was built - which a name match cannot do, since a truncated or zero-byte upload keeps the right name and fails for users as a sha256 mismatch in the cask. A final step confirms the published download URL, the one the cask resolves, actually serves the file.
- The comment in `release.yml` no longer repeats the claim 0.12.1 retracted. It described v0.12.0 as having published twice with no asset, which is not what happened.
- README's list of bespoke vendor sources is current again; VLC, NSS and the GNU patch sources were all missing.
- `VersionedNotesPage` holds the preamble the three "one page per exact version" sources repeated verbatim - fill a `%s` template, fetch, and turn a transport error, a bad status or an undecodable body into the right `Result`. Firefox, NSS and VLC each carried their own copy, down to the shared "invalid release notes URL" string, so the 404-policy fix above would otherwise have had to be made three times or left to diverge. Only the preamble moved: the three sources genuinely differ after it, and folding the whole `fetch` in would have meant a parameter per difference. A 404 is now an explicit `NotFoundPolicy` at each call site rather than an implicit consequence of how the guard was written.
- The plain tag strip lives on `HTMLTextReducer` as `removingTags`, instead of once per vendor source. `reduce`'s own version had already drifted to `<[^>]+>`, which is the divergence this prevents.

## [0.12.1] - 2026-09-23

### Changed

- `BrewinatorNotify.zip` is uploaded in its own `gh release upload --clobber` step, and a step after it re-reads the release and fails the build unless the asset is listed. It used to be a positional argument to `gh release create`, which creates and uploads in one call and reports success either way. A release missing that zip leaves `brew install duracell1989/tap/brewinator-notifier` broken for everyone, so it is worth a step that can say so out loud.
- No behaviour change in `brewinator` itself.

**Correction.** This version was cut in the belief that v0.12.0 had published with no asset at all. It had not: `v0.12.0/BrewinatorNotify.zip` downloads correctly, as does v0.12.1's, and each tag serves its own distinct file. What misled the release was the GitHub API's `assets` array, which reads empty for both v0.12.0 and v0.12.1 while the download endpoint serves the real file and the runner's own `gh release view` lists it by name - v0.11.0 on the identical call reports its asset fine. The empty listing was the fault, not the release. The upload split above is kept as a guard; it fixes no failure that actually occurred, and v0.12.0 was never broken.

## [0.12.0] - 2026-09-23

### Added

- Release notes for `vlc`, read from the per-version page on www.videolan.org. The cask names `get.videolan.org` and a marketing homepage, and casks carry no `head do`, so all three URL scans missed and every upgrade reported "No forge repo detected". Adding `code.videolan.org` as a forge host would not have fixed it: the releases API returns `[]` for `videolan/vlc`, so that path could only ever report "No releases published" - the same trade as poppler and the GnuPG mirrors. The in-tree `NEWS` file is no escape either, because it lives on the same host, and that host sits behind an Anubis proof-of-work wall: raw fetches succeed a handful of times and then start returning challenge pages, which is the Savannah problem again and disqualifies it for a source that runs unattended every day. www.videolan.org is not gated and publishes a hand-written block per release.
- The release block is located by position - the first `<h1>` below the banner, through to the `<h1>` that opens the next section - rather than by its wording. The heading is not stable: 3.0.24 calls it "3.0.24 Highlights", 3.0.23 calls the same block "3.0.22/3.0.23 Fixes", and the 3.0.21 page never updated its heading past "3.0.19/3.0.20 Fixes". Matching "<version> Highlights" would have missed three of those four pages. The heading is emitted verbatim, so a stale upstream one is visible in the archive instead of being silently relabelled.
- The evergreen "3.0 Highlights" and "3.0 Features" sections, identical on every release page, stop the capture instead of padding every note with the same marketing copy.
- A non-200 stays transient rather than archiving a stub, since `BrewNotesSync` writes an archive file once and never revisits that version - a page served late by a mirror should cost a retry, not a permanent placeholder.

## [0.11.0] - 2026-09-17

### Added

- Release notes for `readline` and `bash`, read from the numbered patch reports on ftp.gnu.org. Both projects ship fixes as patch files rather than point releases, and Homebrew encodes the applied patch count as the version's last component - `readline 8.3.3 -> 8.3.6` is not three releases but patches 004, 005 and 006 against a `url` still pinned at `readline-8.3.tar.gz`. Nothing already in the source list could cover that: the stable URL, homepage and absent head URL name no forge, and resolving one would not have helped either, since upstream is Savannah cgit - no release objects, and not a dialect `ForgeRepoResolver` speaks. The in-tree `NEWS` file is no better, describing 8.3 against 8.2 and never mentioning a patch. The notes exist only as the `Bug-Description` block inside each patch file, so that is what the new source reads. One parser covers both projects because their patch reports are laid out identically.
- The source claims a package only for a same-release patch bump. A real release bump (`8.3.6 -> 8.4`) falls through to the rest of the list instead: a patch range is meaningless across one, and `Resolver` hands the first claimant the whole result with no fallback.
- The preamble always states what the bump *applies*, never what happened to come back. ftp.gnu.org throttles, and an early build narrowed its own stated range to whatever it fetched - turning a retrieval gap into a false claim that the upgrade applied fewer patches than it did. The same applies to the 12-report cap: the full range is named, and the omission is called out separately.
- An unreachable report aborts the range transiently instead of archiving a partial note. `BrewNotesSync` writes an archive file once and never revisits that version, so a note written during a throttle would be permanently degraded with nothing to repair it; failing costs only a retry on the next run. Stopping at the first failure also keeps 12 reports against a hung host from adding minutes to an unattended run.
- A report that is fetched but cannot be parsed is archived as a named gap rather than retried. The two failures are kept apart deliberately - conflating them either retries a layout change forever or makes a throttle permanent - and the transient reason now carries the URL and the HTTP status, so a throttle is distinguishable from a mistyped template.
- Only formulae are claimed. A cask sharing a formula's bare name would otherwise be fetched from ftp.gnu.org and never reach its real notes, since the first claimant takes the whole result.
- Parser hardening: CRLF-served reports no longer leak a carriage return into headings, reporter names or bug-report links; a description written on the `Bug-Description:` line itself is kept instead of read as empty; and the diff is detected by its unified header lines as well as the `Patch (apply with` marker, so a reformatted marker ends the description instead of archiving the whole patch as release notes.

## [0.10.0] - 2026-09-10

### Added

- Release notes for `proton-pass`, read from `applications/pass-desktop/CHANGELOG.md` in `ProtonMail/WebClients`. Nothing on the cask names that repo - the homepage is a marketing page, the download URL is proton.me, and casks carry no `head do` to scan - so forge resolution had nothing to work with and every upgrade reported "No forge repo detected". Deliberately not a `TagCompare` entry like `proton-mail`: that one diffs commit subjects only because inbox-desktop ships no changelog, whereas pass-desktop keeps a curated one in the tree. Proton's own `version.json` is no help for either, since Pass publishes no `ReleaseNotes` key at all. Read from `main` rather than the release tag, so a cask bumped before Proton merges the entry falls through to the no-entry message instead of failing the fetch.

### Changed

- `MarkdownChangelog` now reads a `### Version 1.40.2` heading alongside the `## 2.1.231` shape it already handled, so one source covers both consumers instead of gaining a per-source heading style like `NewsFileSpec` has. The match stays narrow - the whole line must be the marker, an optional `Version` word and a dotted version - so a bullet mentioning a version, or a non-version subheading such as `### Breaking changes`, is not read as the start of the next release.

## [0.9.2] - 2026-09-09

### Fixed

- Forge repo resolution now derives the repo from a download host that names the project but no forge, so the GNOME family stops reporting "No forge repo detected". Their formulae put the tarball on `download.gnome.org/sources/<project>/`, point `homepage` at documentation, and mostly carry no `head do` at all, so none of the three URLs scanned named a forge - on this machine `librsvg`, `glib` and `gdk-pixbuf`, every one of them with a `gitlab.gnome.org` project publishing real release notes for the exact version being upgraded to. `gitlab.gnome.org` was already a known forge host; only the link from the tarball URL to it was missing. The mapping runs last, after all three URL scans have failed, so a formula that names its forge outright still wins - `pango` shares the same download host and keeps resolving through its `head do`.

## [0.9.1] - 2026-09-09

### Changed

- The `brewinator-notifier` cask now loads the notifier agent while it installs, instead of leaving it dormant until brewinator next runs. It ships an `install-agent.sh` inside `BrewinatorNotify.zip` and runs it as an `installer script:`, which - unlike the declarative install steps - runs outside Homebrew's sandbox, where launchd accepts job submission (Homebrew/brew#23891). The script also receives the cask's real app directory, so the plist no longer hard-codes `/Applications`. Homebrew runs installer artifacts before it moves the app, so the job first fails with exit 78 and `KeepAlive` picks it up once the app lands, about a throttle interval later. `NotifierAgentActivation` stays as the fallback for installs predating this and for an agent unloaded by hand.

## [0.9.0] - 2026-09-08

### Added

- Release notes for `poppler`, read from its in-tree `NEWS` file. Its forge is now resolved (see below), but gitlab.freedesktop.org publishes zero release objects for the project, so that path can only ever report "No releases published" - the same trade already made for the GnuPG mirrors. The `NEWS` file is the only machine-readable source that carries the notes.
- A `NEWS` heading style for poppler's `Release 26.09.0:` format, including the 2005-era `Release 0.2.0  (Tue Apr  5 12:32:10 EDT 2005)` and `Release 0.1 - no date yet` shapes that are still in the same cumulative file.
- The resident notification agent is now loaded automatically when its plist is on disk but nothing has registered it with launchd. The `brewinator-notifier` cask writes the plist and cannot load it: Homebrew's declarative install steps run inside a sandbox, and launchd refuses job submission from any sandboxed process - even a fully permissive `sandbox-exec -p '(version 1)(allow default)'` profile fails with `Bootstrap failed: 5: Input/output error`. Until now a fresh cask install therefore posted to nobody until the next login, because `ResidentAgentNotifier` drops its banner in silence when the agent isn't running.

### Changed

- Forge repo resolution now also scans the formula's `head` URL, after the stable URL and the homepage. A project that publishes its tarballs and its docs on its own domain names its forge nowhere else, so every one of them archived as "No forge repo detected" - on this machine cairo, ffmpeg, libidn2, libpng, libssh2, libuv, node, pango and poppler. The head URL is checked last because it names the development remote, which for a fork or a mirror need not be where the releases are published.
- `node` and `pango` no longer need hand-written `repoOverrides` entries - head-URL scanning resolves both to the repo the override named. `signal` keeps its override: casks have no head URL at all.

## [0.8.0] - 2026-09-04

### Added

- A last-resort note source that reads the cask's own installed `.app`, for vendors who publish no changelog a forge, feed or vendor page can reach. It takes the requested version's section out of `Contents/Resources/ReleaseNotes.html` (the cumulative changelog Sparkle shows in its update dialog), and otherwise follows `SUFeedURL` from `Contents/Info.plist` to the app's own appcast - discovered from the bundle, with no database entry needed. It runs last, so it can only ever replace the "No forge repo detected" placeholder. On this machine it covers `proton-drive` (bundled changelog; Proton publishes per-version notes nowhere else), `protonvpn` and `telegram` (discovered feeds).
- Sparkle appcasts whose items carry their notes inline in `<description>` as CDATA HTML are now read. Only `sparkle:releaseNotesLink` was understood before, so ProtonVPN, QLMarkdown and Telegram-style feeds resolved to "No release-notes link in the Sparkle feed" even though the notes were right there in the feed.

### Changed

- Sparkle items are also matched on the version published as an `<enclosure>` attribute, not just as a child element. ProtonVPN and Telegram publish it only there, so the match previously fell back to the newest item - which would have archived a beta's notes under the requested version.
- A channel-level `<description>` is no longer read as the first item's notes.
- HTML reduction drops `<style>` and `<script>` sections wherever they appear, not just inside `<head>`. An app's bundled `ReleaseNotes.html` inlines its stylesheet outside `<head>`, and CSS survives tag stripping intact.
- The "nothing in this feed" message is now "No release notes in the Sparkle feed", since a feed can carry notes two ways and neither being present is what it reports.

## [0.7.0] - 2026-09-01

### Added

- Release notes for the whole GnuPG family: gnupg, gpgme, gpgmepp, libassuan, libgcrypt, libgpg-error, libksba, npth and pinentry. They are read from each project's in-tree `NEWS` file, because their canonical host (git.gnupg.org) is intermittently offline behind an anti-scraper 429 and the official `gpg/*` GitHub mirrors publish no releases at all. All nine used to archive as "No forge repo detected".
- Release notes for `nss`, read from the Firefox source docs.

### Changed

- The NEWS-file reader that GitLab packages already used for GNOME-style stub descriptions is now shared, and understands GnuPG's heading format alongside GNOME's. Behaviour for GNOME packages is unchanged.

## [0.6.1] - 2026-08-25

### Fixed

- `BrewinatorNotify.app` (the resident agent from `brewinator-notifier`) crashed on every single launch once installed as a real `KeepAlive` LaunchAgent. Its authorization and notification-post completion handlers were written as closures inline inside an `@MainActor` method, which inferred `@MainActor` isolation from that lexical nesting - but `UNUserNotificationCenter` actually invokes both off the main thread, and Swift 6's runtime isolation check trapped the mismatch every time. Moved both to plain top-level functions, which have no isolation to infer.

## [0.6.0] - 2026-08-24

### Added

- `BrewinatorNotify.app`, a resident notification agent distributed through the separate, opt-in `brewinator-notifier` cask. When it's installed, notifications get a real icon and app name instead of Script Editor's, and clicking one reveals the archive in Finder. Nothing changes for anyone who doesn't install it - `brewinator` falls back to the existing `osascript` banner automatically.

### Notes

- Installing the resident agent requires launching it once so macOS can register it for notification permission - not fully unattended yet on a brand-new install.

## [0.5.0] - 2026-08-19

### Added

- `notify` now works. With it set to `true`, every run posts a desktop notification saying how many release notes were written and for which packages, or how many packages are outdated when there were none to write. A failed run says so instead.
- The notification fires on quiet runs too, deliberately: the point is to confirm the scheduled run happened, so an absent notification means the run did not happen rather than that nothing changed.

### Notes

- The notification carries Script Editor's name and icon. `display notification` offers no way to change either, and the alternative - shipping an application bundle - is the wrong shape for a command-line tool installed through a Homebrew formula.
- macOS can suppress the notification silently. If none appears, check System Settings > Notifications for the Script Editor entry.

## [0.4.1] - 2026-08-19

### Fixed

- Release notes were never fetched for any formula installed from a third-party tap, brewinator itself included. `brew outdated` reports such a formula by its tap-qualified name (`someone/tap/sometool`) while `brew info` reports it short, so the two could not be joined and the formula was left with no source URL to resolve against. Formulae now carry both names.
- A tapped formula's slashes were also taken as real path separators when naming its archive file, so the write landed in a subdirectory that does not exist and failed. Archive filenames use the short name.
- Every failed write leaked one temp file that could never be cleaned up: `prune` only collects `.md` files, and the temp file's extension is the process id. Temp files are now removed whatever the outcome.

## [0.4.0] - 2026-08-18

Acts on a full review of everything released so far. Several of these are user-facing bugs that shipped in `0.3.x`.

### Fixed

- Every `config` verb failed on a machine with no config file, exiting with a raw `notFound` error - while the command's own help promised the file is created automatically. All verbs now create it.
- `config set archiveDirectory '~/Notes'` stored the tilde literally when no shell expanded it (a quoted value, a script, a launchd plist). The path was then resolved against the process working directory, so an unattended run could create a directory named `~` and prune inside it. Tildes are expanded; empty and relative paths are rejected.
- `config skip remove <package>` reported "not in the skip list" for packages skipped by the built-in list, with no hint that brewinator itself was skipping them and no way to find out. It now explains and links the issue tracker. `config skip add` no longer copies a built-in into the user's own list.
- An unwritable config directory crashed the process at top level instead of reporting the problem.
- `brewinator config skip` printed `USAGE: skip <subcommand>`, a command that cannot be typed.
- Errors from the `config` verbs reached the terminal as raw enum cases (`Error: unknownKey("bogus")`); they now read as sentences that name the valid keys.

### Added

- Pruned files are reported. A `Moved to Trash (N):` block lists what was removed from the archive; previously a run could empty the archive in silence.

### Changed

- The outdated listing prints before pruning and before the first network fetch, so it appears immediately instead of after every fetch has finished.
- `prune` reports the archived filenames it moved rather than their renamed paths inside Trash.

## [0.3.1] - 2026-08-18

### Fixed

- The config file was written with escaped slashes (`"\/Volumes\/..."`). It is meant to be hand-edited, so it is now written unescaped.

## [0.3.0] - 2026-08-18

### Added

- `config` subcommand: `config`, `config set <key> <value>`, `config skip add|remove <pattern>`.
- The config file is created automatically on first run, archiving to `~/Brew Release Notes` by default. A malformed config still errors rather than being overwritten.
- A built-in skip list for packages that publish no per-version release notes anywhere (Spotify, Discord, WhatsApp, the Microsoft Office casks). It ships in the code rather than in each user's config so it can be corrected in a release.

### Fixed

- Packages whose version differs only in a build id rendered as a meaningless `X -> X` row.

## [0.2.0] - 2026-08-18

### Fixed

- `brewinator --help` printed nothing and ran a full sync against the real config and archive. `parseAsRoot()` returns an auxiliary command for `--help` rather than throwing, and `0.1.0` discarded it.

### Added

- `--update`, which runs `brew update` before checking what is outdated. Off by default; the daily job wants it.
- `--version`.
- The outdated set is listed on every run, replacing a separate `brew outdated --verbose` call.

## [0.1.0] - 2026-08-17

Initial release: a Swift rewrite of the original `brew-notes.zsh`, distributed through `duracell1989/tap`.

[0.12.2]: https://github.com/Duracell1989/brewinator/releases/tag/v0.12.2
[0.12.1]: https://github.com/Duracell1989/brewinator/releases/tag/v0.12.1
[0.12.0]: https://github.com/Duracell1989/brewinator/releases/tag/v0.12.0
[0.11.0]: https://github.com/Duracell1989/brewinator/releases/tag/v0.11.0
[0.10.0]: https://github.com/Duracell1989/brewinator/releases/tag/v0.10.0
[0.9.2]: https://github.com/Duracell1989/brewinator/releases/tag/v0.9.2
[0.9.1]: https://github.com/Duracell1989/brewinator/releases/tag/v0.9.1
[0.9.0]: https://github.com/Duracell1989/brewinator/releases/tag/v0.9.0
[0.8.0]: https://github.com/Duracell1989/brewinator/releases/tag/v0.8.0
[0.7.0]: https://github.com/Duracell1989/brewinator/releases/tag/v0.7.0
[0.6.1]: https://github.com/Duracell1989/brewinator/releases/tag/v0.6.1
[0.6.0]: https://github.com/Duracell1989/brewinator/releases/tag/v0.6.0
[0.5.0]: https://github.com/Duracell1989/brewinator/releases/tag/v0.5.0
[0.4.1]: https://github.com/Duracell1989/brewinator/releases/tag/v0.4.1
[0.4.0]: https://github.com/Duracell1989/brewinator/releases/tag/v0.4.0
[0.3.1]: https://github.com/Duracell1989/brewinator/releases/tag/v0.3.1
[0.3.0]: https://github.com/Duracell1989/brewinator/releases/tag/v0.3.0
[0.2.0]: https://github.com/Duracell1989/brewinator/releases/tag/v0.2.0
[0.1.0]: https://github.com/Duracell1989/brewinator/releases/tag/v0.1.0
