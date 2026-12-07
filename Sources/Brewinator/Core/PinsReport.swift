/// The `pins` answer: for each tool pinned in a repo manifest, the newest stable
/// version on NuGet and which repos are behind it. A report, not an inbox: a pin
/// is cleared by a pull request in its own repo, so none of this is archived.
struct PinsReport: Sendable, Equatable {
    struct Pin: Sendable, Equatable {
        let repo: String
        let version: String
        let isBehind: Bool
    }

    struct Tool: Sendable, Equatable {
        let id: String
        /// Nil when the NuGet lookup failed. Nothing is behind an unknown version.
        let latest: String?
        let pins: [Pin]
    }

    let tools: [Tool]
    /// Repos with a manifest file that could not be parsed.
    let unreadable: [String]

    static func build(manifests: [RepoManifest], latest: [String: String], unreadable: [String]) -> PinsReport {
        var pinsByTool: [String: [Pin]] = [:]
        for manifest in manifests {
            for tool in manifest.tools {
                let newest = latest[tool.id]
                let isBehind = newest.map { VersionOrdering.isNewer($0, than: tool.version) } ?? false
                pinsByTool[tool.id, default: []].append(Pin(repo: manifest.repo, version: tool.version, isBehind: isBehind))
            }
        }
        let tools = pinsByTool.keys.sorted().map { id in
            Tool(id: id, latest: latest[id], pins: (pinsByTool[id] ?? []).sorted { $0.repo < $1.repo })
        }
        return PinsReport(tools: tools, unreadable: unreadable)
    }

    func render() -> String {
        var sections = tools.map(Self.render)
        if tools.isEmpty {
            sections.append("No dotnet tool manifests found.")
        } else {
            let pins = tools.flatMap(\.pins)
            sections.append("\(pins.filter(\.isBehind).count) of \(pins.count) pins are behind.")
        }
        if !unreadable.isEmpty {
            sections.append("Could not read the tool manifest in: \(unreadable.joined(separator: ", "))")
        }
        return sections.joined(separator: "\n\n")
    }

    private static func render(_ tool: Tool) -> String {
        let newest = tool.latest ?? "unknown (NuGet lookup failed)"
        let repoWidth = tool.pins.map(\.repo.count).max() ?? 0
        let versionWidth = tool.pins.map(\.version.count).max() ?? 0
        let rows = tool.pins.map { pin in
            let repo = pin.repo + String(repeating: " ", count: repoWidth - pin.repo.count)
            let version = pin.version + String(repeating: " ", count: versionWidth - pin.version.count)
            return "  \(repo)  \(version)  \(pin.isBehind ? "behind" : "current")"
        }
        return (["\(tool.id) - newest \(newest)"] + rows).joined(separator: "\n")
    }
}
