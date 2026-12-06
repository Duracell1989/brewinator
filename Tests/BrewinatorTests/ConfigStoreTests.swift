import Foundation
import Testing

@testable import Brewinator

@Suite("FileConfigStore")
struct ConfigStoreTests {
    @Test("missing config file throws notFound")
    func missingFileThrowsNotFound() {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let fileURL = directory.appendingPathComponent("config.json")
        let store = FileConfigStore(fileURL: fileURL)

        #expect(throws: ConfigStoreError.notFound(path: fileURL.path)) {
            try store.load()
        }
    }

    @Test("malformed JSON throws ConfigStoreError.invalid, not a raw DecodingError — main.swift only catches ConfigStoreError")
    func malformedJSONThrowsInvalidConfigStoreError() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let fileURL = directory.appendingPathComponent("config.json")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        try Data("not json".utf8).write(to: fileURL)
        let store = FileConfigStore(fileURL: fileURL)

        do {
            _ = try store.load()
            Issue.record("expected load() to throw")
        } catch let error as ConfigStoreError {
            guard case .invalid(let path, _) = error else {
                Issue.record("expected .invalid, got \(error)")
                return
            }
            #expect(path == fileURL.path)
        } catch {
            Issue.record("expected a ConfigStoreError, got a raw \(type(of: error)): \(error)")
        }
    }

    @Test("save then load round-trips exactly")
    func saveThenLoadRoundTrips() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let fileURL = directory.appendingPathComponent("config.json")
        let store = FileConfigStore(fileURL: fileURL)
        defer { try? FileManager.default.removeItem(at: directory) }

        let config = UserConfig(archiveDirectory: "/tmp/notes", skipList: ["discord", "lib*"], notify: true)
        try store.save(config)

        #expect(try store.load() == config)
    }
}

@Suite("UserConfig.sources")
struct UserConfigSourcesTests {
    // Every config written before multi-source support lacks the key, and the
    // daily launchd run reads it: a missing key must not turn into a parse error.
    @Test("a config file without a sources key loads with brew only")
    func missingKeyDefaultsToBrew() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let fileURL = directory.appendingPathComponent("config.json")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        try Data(#"{"archiveDirectory": "/notes", "notify": true, "skipList": ["nspr"]}"#.utf8).write(to: fileURL)

        let config = try FileConfigStore(fileURL: fileURL).load()

        #expect(config.sources == [.brew])
        #expect(config.skipList == ["nspr"])
    }

    @Test("sources survive a save and load")
    func sourcesRoundTrip() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let store = FileConfigStore(fileURL: directory.appendingPathComponent("config.json"))
        defer { try? FileManager.default.removeItem(at: directory) }

        let config = UserConfig(archiveDirectory: "/notes", skipList: [], notify: false, sources: [.brew, .dotnet])
        try store.save(config)

        #expect(try store.load().sources == [.brew, .dotnet])
    }

    @Test("the shipped default is brew only, so an upgrade changes nothing silently")
    func defaultIsBrewOnly() {
        #expect(UserConfig.default.sources == [.brew])
    }
}

@Suite("ConfigStore.loadOrCreate")
struct ConfigStoreLoadOrCreateTests {
    private func tempFileURL() -> URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathComponent("config.json")
    }

    @Test("a missing config is created from the default instead of failing the first run")
    func missingFileIsCreated() throws {
        let fileURL = tempFileURL()
        defer { try? FileManager.default.removeItem(at: fileURL.deletingLastPathComponent()) }
        let store = FileConfigStore(fileURL: fileURL)

        let loaded = try store.loadOrCreate(default: UserConfig.default)

        #expect(loaded.created)
        #expect(loaded.config == UserConfig.default)
        #expect(try store.load() == UserConfig.default)
    }

    @Test("an existing config is returned untouched — never overwritten by the default")
    func existingFileIsKept() throws {
        let fileURL = tempFileURL()
        defer { try? FileManager.default.removeItem(at: fileURL.deletingLastPathComponent()) }
        let store = FileConfigStore(fileURL: fileURL)
        let existing = UserConfig(archiveDirectory: "/mine", skipList: ["spotify"], notify: true)
        try store.save(existing)

        let loaded = try store.loadOrCreate(default: UserConfig.default)

        #expect(!loaded.created)
        #expect(loaded.config == existing)
    }

    @Test("a malformed config throws instead of being silently replaced — a typo must never cost the user their skip list")
    func malformedFileIsNotClobbered() throws {
        let fileURL = tempFileURL()
        defer { try? FileManager.default.removeItem(at: fileURL.deletingLastPathComponent()) }
        try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("{ oops".utf8).write(to: fileURL)
        let store = FileConfigStore(fileURL: fileURL)

        #expect(throws: (any Error).self) {
            _ = try store.loadOrCreate(default: UserConfig.default)
        }
        #expect(try String(contentsOf: fileURL, encoding: .utf8) == "{ oops")
    }

    @Test("the shipped default archives to a visible folder in the user's home, not a hidden support directory")
    func defaultArchivesUnderHome() {
        let home = FileManager.default.homeDirectoryForCurrentUser.path

        #expect(UserConfig.default.archiveDirectory == "\(home)/Mac Updates")
        #expect(UserConfig.default.skipList.isEmpty)
        #expect(!UserConfig.default.notify)
    }
}

@Suite("ConfigStore.save formatting")
struct ConfigStoreSaveFormattingTests {
    @Test("paths are written unescaped — the config is meant to be hand-edited, and JSONEncoder escapes every slash by default")
    func writesUnescapedSlashes() throws {
        let fileURL = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathComponent("config.json")
        defer { try? FileManager.default.removeItem(at: fileURL.deletingLastPathComponent()) }
        let store = FileConfigStore(fileURL: fileURL)

        try store.save(UserConfig(archiveDirectory: "/Users/someone/Mac Updates", skipList: [], notify: false))

        let written = try String(contentsOf: fileURL, encoding: .utf8)
        #expect(written.contains("/Users/someone/Mac Updates"))
        #expect(!written.contains("\\/"))
    }
}

@Suite("ConfigStore.loadOrCreate write failures")
struct ConfigStoreWriteFailureTests {
    /// `save` throws raw `CocoaError`s from `createDirectory`/`data.write`.
    /// Those are not `ConfigStoreError`, so they slipped past main.swift's typed
    /// catch and killed the process with "Fatal error: Error raised at top
    /// level" instead of a message naming the file it could not write.
    @Test("a save failure surfaces as ConfigStoreError.notWritable, not a raw filesystem error")
    func saveFailureIsWrapped() {
        let store = InMemoryConfigStore()
        store.saveError = CocoaError(.fileWriteNoPermission)

        do {
            _ = try store.loadOrCreate(default: UserConfig.default)
            Issue.record("expected loadOrCreate to throw")
        } catch let error as ConfigStoreError {
            guard case .notWritable(let path, _) = error else {
                Issue.record("expected .notWritable, got \(error)")
                return
            }
            #expect(path == store.path)
        } catch {
            Issue.record("expected a ConfigStoreError, got a raw \(type(of: error)): \(error)")
        }
    }
}

@Suite("ConfigStoreError messages")
struct ConfigStoreErrorMessageTests {
    @Test("notFound reads as a sentence rather than an enum case")
    func notFoundDescription() {
        let description = String(describing: ConfigStoreError.notFound(path: "/tmp/config.json"))

        #expect(description.contains("/tmp/config.json"))
        #expect(!description.contains("notFound("))
    }

    @Test("invalid names the file and the reason")
    func invalidDescription() {
        let description = String(describing: ConfigStoreError.invalid(path: "/tmp/config.json", reason: "bad json"))

        #expect(description.contains("/tmp/config.json"))
        #expect(description.contains("bad json"))
        #expect(!description.contains("invalid("))
    }

    @Test("notWritable names the file and the reason")
    func notWritableDescription() {
        let description = String(describing: ConfigStoreError.notWritable(path: "/tmp/config.json", reason: "no permission"))

        #expect(description.contains("/tmp/config.json"))
        #expect(description.contains("no permission"))
        #expect(!description.contains("notWritable("))
    }
}
