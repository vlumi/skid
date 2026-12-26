import XCTest

@testable import SkidCore
@testable import SkidKit

/// **A seat with a driver in the fleet is the AI's**, a human's own included:
/// what `-skid-demo-drive` relies on, so a screenshot of a race shows every
/// car racing instead of one parked on the grid.
@MainActor
final class DemoDriveTests: XCTestCase {
    /// How far seat 1's car gets from its grid slot in ten seconds of a one-human race
    /// nobody is touching.
    private func travel(handedToTheAI: Bool) throws -> Double {
        let couch = CouchGame(
            signingKeys: NoSigningKey(),
            libraryFilename: "demo-\(UUID().uuidString).json",
            profileFilename: "demo-\(UUID().uuidString).json",
            setupFilename: "demo-\(UUID().uuidString).json")
        couch.playerCount = 1
        // Alone on the track: a field of AI cars can shunt a parked one off its slot.
        couch.fillWithAI = false
        couch.startRace()
        let session = try XCTUnwrap(couch.session)
        session.started = true
        if handedToTheAI {
            couch.aiFleet.drivers[PlayerID(0)] = AIDriver.make(couch.aiDifficulty, gridIndex: 0)
        }
        let start = try XCTUnwrap(session.race.cars.first).state.position
        // The farthest it ever gets, not where it is at the end: the seed is
        // the clock's, and a lap can bring a car back past its own grid slot.
        var farthest = 0.0
        for frame in 0...600 {
            session.advance(to: Double(frame) / 60)
            let position = try XCTUnwrap(session.race.cars.first).state.position
            farthest = max(farthest, (position - start).length)
        }
        return farthest
    }

    func testAnUntouchedHumanSeatStaysOnTheGrid() throws {
        XCTAssertLessThan(try travel(handedToTheAI: false), 1)
    }

    func testASeatHandedToTheAIDrivesOff() throws {
        XCTAssertGreaterThan(try travel(handedToTheAI: true), 100)
    }
}
