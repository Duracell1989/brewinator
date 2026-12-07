import Foundation
import Testing

@testable import Brewinator

@Suite("ToolManifestParser")
struct ToolManifestTests {
    private let manifest = """
        {
          "version": 1,
          "isRoot": true,
          "tools": {
            "csharpier": { "version": "1.4.0", "commands": ["csharpier"], "rollForward": false },
            "JetBrains.ReSharper.GlobalTools": { "version": "2026.3.0", "commands": ["jb"], "rollForward": false }
          }
        }
        """

    @Test("each tool becomes a pin, with the id lowercased the way NuGet and the manifest key it, sorted by id")
    func parsesTools() throws {
        let pins = try #require(ToolManifestParser.parse(Data(manifest.utf8)))

        #expect(
            pins == [
                PinnedTool(id: "csharpier", version: "1.4.0"),
                PinnedTool(id: "jetbrains.resharper.globaltools", version: "2026.3.0"),
            ])
    }

    @Test("a manifest without a tools key pins nothing")
    func missingToolsKey() throws {
        let pins = try #require(ToolManifestParser.parse(Data(#"{"version": 1}"#.utf8)))

        #expect(pins.isEmpty)
    }

    @Test("malformed JSON is nil, so the caller can say the file was unreadable instead of reporting it as empty")
    func malformed() {
        #expect(ToolManifestParser.parse(Data("not json".utf8)) == nil)
        #expect(ToolManifestParser.parse(Data(#"{"tools": {"csharpier": {"commands": []}}}"#.utf8)) == nil)
    }
}
