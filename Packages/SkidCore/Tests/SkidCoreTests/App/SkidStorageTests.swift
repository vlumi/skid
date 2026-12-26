import Foundation
import XCTest

@testable import SkidKit

/// **A test must never reach the real files.** Tests name their files apart
/// from each other, but for months a `CouchGame()` built with a default name
/// loaded and rewrote the developer's own `Application Support/Skid` — the
/// track library included — on every run.
@MainActor
final class SkidStorageTests: XCTestCase {
    private let real = FileManager.default
        .urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("Skid").standardizedFileURL.path

    func testThisProcessKeepsItsFilesOutOfApplicationSupport() {
        XCTAssertFalse(SkidStorage.directory.standardizedFileURL.path.hasPrefix(real))
        // Through the default-named files a careless test would build.
        for file in [
            TrackLibraryFile().url, ProfileFile().url, HiscoreFile().url, SetupFile().url,
            ResetAllData.directory(),
        ] {
            XCTAssertFalse(
                file.standardizedFileURL.path.hasPrefix(real), "\(file.path) is the real thing")
        }
    }

    func testTheRule() {
        let app = SkidStorage.location(environment: [:], underTest: false)
        XCTAssertEqual(app.standardizedFileURL.path, real, "the app itself lost its files")
        let test = SkidStorage.location(environment: [:], underTest: true)
        XCTAssertFalse(test.standardizedFileURL.path.hasPrefix(real))
        // An override wins either way; an empty one is no override.
        for underTest in [false, true] {
            let moved = SkidStorage.location(
                environment: [SkidStorage.override: "/tmp/elsewhere"], underTest: underTest)
            XCTAssertEqual(moved.path, "/tmp/elsewhere")
        }
        let empty = SkidStorage.location(environment: [SkidStorage.override: ""], underTest: false)
        XCTAssertEqual(empty.standardizedFileURL.path, real)
    }
}
