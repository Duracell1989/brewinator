import Testing

@testable import Brewinator

@Suite("PinsReport")
struct PinsReportTests {
    private let manifests = [
        RepoManifest(repo: "sevenzipsharper", tools: [PinnedTool(id: "csharpier", version: "1.4.0")]),
        RepoManifest(
            repo: "fastbinaryjson",
            tools: [PinnedTool(id: "csharpier", version: "1.3.0"), PinnedTool(id: "dotnet-sonarscanner", version: "11.3.0")]),
        RepoManifest(repo: "keypressmeter", tools: [PinnedTool(id: "csharpier", version: "1.4.2")]),
    ]

    @Test("a tool pinned in several repos becomes one row, repos sorted by name, each marked behind or current")
    func groupsByTool() {
        let report = PinsReport.build(
            manifests: manifests,
            latest: ["csharpier": "1.4.2", "dotnet-sonarscanner": "11.3.0"],
            unreadable: []
        )

        #expect(report.tools.map(\.id) == ["csharpier", "dotnet-sonarscanner"])
        #expect(report.tools[0].latest == "1.4.2")
        #expect(
            report.tools[0].pins == [
                PinsReport.Pin(repo: "fastbinaryjson", version: "1.3.0", isBehind: true),
                PinsReport.Pin(repo: "keypressmeter", version: "1.4.2", isBehind: false),
                PinsReport.Pin(repo: "sevenzipsharper", version: "1.4.0", isBehind: true),
            ])
    }

    @Test("a tool whose newest version is unknown is never marked behind")
    func unknownLatest() {
        let report = PinsReport.build(manifests: manifests, latest: [:], unreadable: [])

        #expect(report.tools.allSatisfy { $0.latest == nil })
        #expect(report.tools.flatMap(\.pins).allSatisfy { !$0.isBehind })
    }

    @Test("render lists every tool with its newest version and each pin, and ends with the count of pins behind")
    func render() {
        let report = PinsReport.build(
            manifests: manifests,
            latest: ["csharpier": "1.4.2", "dotnet-sonarscanner": "11.3.0"],
            unreadable: []
        )

        #expect(
            report.render() == """
                csharpier - newest 1.4.2
                  fastbinaryjson   1.3.0  behind
                  keypressmeter    1.4.2  current
                  sevenzipsharper  1.4.0  behind

                dotnet-sonarscanner - newest 11.3.0
                  fastbinaryjson  11.3.0  current

                2 of 4 pins are behind.
                """)
    }

    @Test("render says so when the newest version could not be looked up, and names repos whose manifest could not be read")
    func renderWithGaps() {
        let report = PinsReport.build(
            manifests: [RepoManifest(repo: "romforge", tools: [PinnedTool(id: "csharpier", version: "1.4.0")])],
            latest: [:],
            unreadable: ["broken-repo"]
        )

        let text = report.render()

        #expect(text.contains("csharpier - newest unknown (NuGet lookup failed)"))
        #expect(text.contains("Could not read the tool manifest in: broken-repo"))
        #expect(text.contains("0 of 1 pins are behind."))
    }

    @Test("with no manifests render says where it looked instead of printing an empty report")
    func renderEmpty() {
        let report = PinsReport.build(manifests: [], latest: [:], unreadable: [])

        #expect(report.render() == "No dotnet tool manifests found.")
    }
}
