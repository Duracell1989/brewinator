import Foundation
import Testing

@testable import Brewinator

private struct FakeLister: DotnetToolLister {
    var tools: [InstalledDotnetTool]
    var fails = false

    func installedGlobalTools() async throws -> [InstalledDotnetTool] {
        if fails { throw DotnetToolError.processFailed(exitCode: 1) }
        return tools
    }
}

private func versionsURL(_ id: String) throws -> URL {
    try #require(URL(string: "https://api.nuget.org/v3-flatcontainer/\(id)/index.json"))
}

private func nuspecURL(_ id: String, _ version: String) throws -> URL {
    try #require(URL(string: "https://api.nuget.org/v3-flatcontainer/\(id)/\(version)/\(id).nuspec"))
}

private func versionsJSON(_ versions: [String]) -> String {
    #"{"versions": [\#(versions.map { "\"\($0)\"" }.joined(separator: ","))]}"#
}

private let csharpierNuspec = """
    <?xml version="1.0" encoding="utf-8"?>
    <package><metadata><id>csharpier</id>
    <repository type="git" url="https://github.com/belav/csharpier" commit="611c938" />
    </metadata></package>
    """

@Suite("DotnetToolProvider")
struct DotnetToolProviderTests {
    private func provider(_ tools: [InstalledDotnetTool], http: FakeHTTPFetcher, fails: Bool = false) -> DotnetToolProvider {
        DotnetToolProvider(lister: FakeLister(tools: tools, fails: fails), httpFetcher: http)
    }

    @Test("an outdated tool is reported with its newest stable version and the forge url from its nuspec")
    func reportsOutdatedTool() async throws {
        var http = FakeHTTPFetcher()
        http.respond(to: try versionsURL("csharpier"), string: versionsJSON(["1.4.0", "1.4.1", "1.4.2", "1.5.0-beta.1"]), statusCode: 200)
        http.respond(to: try nuspecURL("csharpier", "1.4.2"), string: csharpierNuspec, statusCode: 200)

        let result = try await provider([InstalledDotnetTool(id: "csharpier", version: "1.4.0")], http: http).outdated()

        #expect(result.count == 1)
        #expect(result.first?.name == "csharpier")
        #expect(result.first?.kind == .dotnetTool)
        #expect(result.first?.installedVersion == "1.4.0")
        #expect(result.first?.currentVersion == "1.4.2")
        #expect(result.first?.stableURL == "https://github.com/belav/csharpier")
    }

    @Test("a tool already on the newest stable version is not reported, and a newer prerelease does not count")
    func upToDateIsOmitted() async throws {
        var http = FakeHTTPFetcher()
        http.respond(to: try versionsURL("csharpier"), string: versionsJSON(["1.4.2", "1.5.0-beta.1"]), statusCode: 200)

        let result = try await provider([InstalledDotnetTool(id: "csharpier", version: "1.4.2")], http: http).outdated()

        #expect(result.isEmpty)
    }

    @Test("an installed version newer than NuGet's latest stable (a prerelease install) is not reported as outdated")
    func installedAheadIsOmitted() async throws {
        var http = FakeHTTPFetcher()
        http.respond(to: try versionsURL("csharpier"), string: versionsJSON(["1.4.2"]), statusCode: 200)

        let result = try await provider([InstalledDotnetTool(id: "csharpier", version: "1.5.0")], http: http).outdated()

        #expect(result.isEmpty)
    }

    @Test("the package id is lowercased in the NuGet url, as the flat container requires")
    func lowercasesId() async throws {
        var http = FakeHTTPFetcher()
        http.respond(to: try versionsURL("dotnet-reportgenerator-globaltool"), string: versionsJSON(["5.6.2", "5.6.3"]), statusCode: 200)
        http.respond(to: try nuspecURL("dotnet-reportgenerator-globaltool", "5.6.3"), string: "<package/>", statusCode: 200)

        let result = try await provider([InstalledDotnetTool(id: "dotnet-ReportGenerator-GlobalTool", version: "5.6.2")], http: http).outdated()

        #expect(result.first?.currentVersion == "5.6.3")
    }

    @Test("a missing nuspec costs the forge link only: the tool is still reported")
    func nuspecFailureIsNotFatal() async throws {
        var http = FakeHTTPFetcher()
        http.respond(to: try versionsURL("csharpier"), string: versionsJSON(["1.4.0", "1.4.2"]), statusCode: 200)
        http.fail(try nuspecURL("csharpier", "1.4.2"))

        let result = try await provider([InstalledDotnetTool(id: "csharpier", version: "1.4.0")], http: http).outdated()

        #expect(result.first?.currentVersion == "1.4.2")
        #expect(result.first?.stableURL == nil)
    }

    // An empty list has to mean "nothing is outdated", never "NuGet was down".
    @Test("a failed version lookup fails the whole provider instead of reading as up to date")
    func versionLookupFailureThrows() async throws {
        var http = FakeHTTPFetcher()
        http.fail(try versionsURL("csharpier"))

        await #expect(throws: (any Error).self) {
            try await provider([InstalledDotnetTool(id: "csharpier", version: "1.4.0")], http: http).outdated()
        }
    }

    @Test("a non-200 from NuGet fails the provider too")
    func versionLookupNon200Throws() async throws {
        var http = FakeHTTPFetcher()
        http.respond(to: try versionsURL("csharpier"), string: "", statusCode: 503)

        await #expect(throws: (any Error).self) {
            try await provider([InstalledDotnetTool(id: "csharpier", version: "1.4.0")], http: http).outdated()
        }
    }

    @Test("a failing dotnet process fails the provider")
    func listerFailureThrows() async {
        await #expect(throws: DotnetToolError.processFailed(exitCode: 1)) {
            try await provider([], http: FakeHTTPFetcher(), fails: true).outdated()
        }
    }

    @Test("the source is dotnet")
    func source() {
        #expect(provider([], http: FakeHTTPFetcher()).source == .dotnet)
    }
}

@Suite("DotnetTool parsing")
struct DotnetToolParsingTests {
    @Test("dotnet tool list -g output is read past its two header lines")
    func parsesToolList() {
        let output = """
            Package Id                             Version           Commands
            ----------------------------------------------------------------------------
            csharpier                              1.4.2             csharpier
            dotnet-reportgenerator-globaltool      5.6.2             reportgenerator
            ilspycmd                               11.2.0.10050      ilspycmd

            """

        let tools = ProcessDotnetToolLister.parseToolList(output)

        #expect(
            tools == [
                InstalledDotnetTool(id: "csharpier", version: "1.4.2"),
                InstalledDotnetTool(id: "dotnet-reportgenerator-globaltool", version: "5.6.2"),
                InstalledDotnetTool(id: "ilspycmd", version: "11.2.0.10050"),
            ])
    }

    @Test("no tools installed gives an empty list, not an error")
    func emptyList() {
        let output = "Package Id      Version      Commands\n-------------------------------------\n"
        #expect(ProcessDotnetToolLister.parseToolList(output).isEmpty)
    }

    @Test("the nuspec's repository url wins over projectUrl, which is often a marketing page")
    func nuspecUrls() {
        let nuspec = """
            <metadata><projectUrl>https://redirect.sonarsource.com/doc/x.html</projectUrl>
            <repository type="git" url="https://github.com/SonarSource/sonar-scanner-msbuild.git" /></metadata>
            """
        let urls = DotnetToolProvider.nuspecURLs(nuspec)
        #expect(urls.repository == "https://github.com/SonarSource/sonar-scanner-msbuild.git")
        #expect(urls.project == "https://redirect.sonarsource.com/doc/x.html")
    }

    @Test("a nuspec with neither yields nothing")
    func nuspecWithoutUrls() {
        let urls = DotnetToolProvider.nuspecURLs("<package><metadata><id>x</id></metadata></package>")
        #expect(urls.repository == nil)
        #expect(urls.project == nil)
    }
}

@Suite("VersionOrdering")
struct VersionOrderingTests {
    @Test("components compare numerically, not as text")
    func numeric() {
        #expect(VersionOrdering.isNewer("1.10.0", than: "1.9.0"))
        #expect(!VersionOrdering.isNewer("1.9.0", than: "1.10.0"))
    }

    @Test("a fourth component counts")
    func fourComponents() {
        #expect(VersionOrdering.isNewer("11.2.0.10050", than: "11.2.0"))
        #expect(VersionOrdering.isNewer("11.2.0.10051", than: "11.2.0.10050"))
    }

    @Test("equal versions, including a missing trailing zero, are not newer")
    func equal() {
        #expect(!VersionOrdering.isNewer("1.4.0", than: "1.4"))
        #expect(!VersionOrdering.isNewer("1.4", than: "1.4.0"))
        #expect(!VersionOrdering.isNewer("2.0.0", than: "2.0.0"))
    }

    @Test("a prerelease is recognised by its hyphen")
    func prerelease() {
        #expect(VersionOrdering.isPrerelease("1.5.0-beta.1"))
        #expect(!VersionOrdering.isPrerelease("1.5.0"))
    }
}
