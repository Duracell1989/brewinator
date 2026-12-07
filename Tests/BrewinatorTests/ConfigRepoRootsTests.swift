import Foundation
import Testing

@testable import Brewinator

@Suite("dotnetRepoRoots")
struct ConfigRepoRootsTests {
    private func editor() -> (ConfigEditor, InMemoryConfigStore) {
        let store = InMemoryConfigStore(config: UserConfig(archiveDirectory: "/notes", skipList: [], notify: false))
        return (ConfigEditor(store: store), store)
    }

    @Test("a new config has no repo roots, so the pins report scans nothing until asked to")
    func defaultIsEmpty() {
        #expect(UserConfig.default.dotnetRepoRoots.isEmpty)
    }

    @Test("a config file written before the key existed still loads, with no roots")
    func oldConfigLoads() throws {
        let json = #"{"archiveDirectory": "/notes", "skipList": [], "notify": false}"#

        let config = try JSONDecoder().decode(UserConfig.self, from: Data(json.utf8))

        #expect(config.dotnetRepoRoots.isEmpty)
    }

    @Test("set takes a comma-separated list of absolute paths and persists it in order")
    func setRoots() throws {
        let (editor, store) = editor()

        let message = try editor.set(key: "dotnetRepoRoots", value: "/Volumes/Vault/Development/Repos, /tmp/other")

        #expect(try store.load().dotnetRepoRoots == ["/Volumes/Vault/Development/Repos", "/tmp/other"])
        #expect(message == "dotnetRepoRoots = /Volumes/Vault/Development/Repos, /tmp/other")
    }

    @Test("a leading ~ is expanded before it is stored")
    func tildeExpands() throws {
        let (editor, store) = editor()

        _ = try editor.set(key: "dotnetRepoRoots", value: "~/Repos")

        #expect(try store.load().dotnetRepoRoots == [NSHomeDirectory() + "/Repos"])
    }

    @Test("a relative path is refused: it would resolve against whatever directory the run starts in")
    func relativeRefused() {
        let (editor, store) = editor()

        #expect(throws: ConfigEditorError.invalidRepoRoot("Repos")) {
            try editor.set(key: "dotnetRepoRoots", value: "/ok,Repos")
        }
        #expect((try? store.load().dotnetRepoRoots) == [])
        #expect(ConfigEditorError.invalidRepoRoot("Repos").description.contains("absolute"))
    }

    @Test("an empty value clears the list")
    func emptyClears() throws {
        let (editor, store) = editor()
        _ = try editor.set(key: "dotnetRepoRoots", value: "/a")

        _ = try editor.set(key: "dotnetRepoRoots", value: "")

        #expect(try store.load().dotnetRepoRoots.isEmpty)
    }

    @Test("show lists the roots, and says none are set when there are none")
    func showRoots() throws {
        let (editor, _) = editor()
        #expect(try editor.show().contains("dotnetRepoRoots   (none)"))

        _ = try editor.set(key: "dotnetRepoRoots", value: "/a,/b")

        #expect(try editor.show().contains("dotnetRepoRoots   /a, /b"))
    }

    @Test("the unknown-key message lists dotnetRepoRoots as a valid key")
    func unknownKeyMessage() {
        #expect(ConfigEditorError.unknownKey("x").description.contains("dotnetRepoRoots"))
    }
}
