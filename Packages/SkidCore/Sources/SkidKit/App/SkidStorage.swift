import Foundation

/// **Where the app keeps its files** — the library, profiles, records and the
/// remembered setup. One answer, because five places each worked it out for
/// themselves and all five said "Application Support", including under test:
/// a `CouchGame()` built by a test loaded and rewrote the developer's own
/// track library, every run.
enum SkidStorage {
    /// The environment variable that moves the files somewhere else, for a run
    /// that must leave the real ones alone (the Mac's screenshot capture).
    static let override = "SKID_DATA_DIR"

    /// Resolved once per process, and created.
    static let directory: URL = {
        let url = location(
            environment: ProcessInfo.processInfo.environment,
            underTest: NSClassFromString("XCTestCase") != nil)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }()

    /// The rule, apart from the process it is asked in:
    /// - an override wins;
    /// - a test process gets a folder of its own under the temporary
    ///   directory, never the real one — a test names its files to keep them
    ///   apart from each other, which does nothing to keep them out of here;
    /// - anything else is `Application Support/Skid`.
    static func location(environment: [String: String], underTest: Bool) -> URL {
        if let path = environment[override], !path.isEmpty {
            return URL(fileURLWithPath: path, isDirectory: true)
        }
        if underTest {
            return FileManager.default.temporaryDirectory
                .appendingPathComponent("skid-tests-\(ProcessInfo.processInfo.processIdentifier)")
        }
        let base =
            FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)
            .first ?? FileManager.default.temporaryDirectory
        return base.appendingPathComponent("Skid", isDirectory: true)
    }
}
