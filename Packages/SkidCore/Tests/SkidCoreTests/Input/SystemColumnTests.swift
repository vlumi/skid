import CoreGraphics
import SwiftUI
import XCTest

@testable import SkidCore
@testable import SkidKit

/// A folding phone's system column: a side safe-area inset that is ordinary
/// screen below the camera and clock. The numbers are the folded screen's own,
/// as the system reports them: 466×678, an 84pt column on the right, occluded
/// down to 82.
@MainActor
final class SystemColumnTests: XCTestCase {
    private let screen = CGSize(width: 466, height: 678)
    private let insets = EdgeInsets(top: 0, leading: 0, bottom: 34, trailing: 84)
    private let column = SystemColumn(side: .right, width: 84, free: 82...678)
    /// A wide track: the folded screen binds it by width, so the column matters.
    private let track = TrackLibrary.track(id: "small")

    // MARK: - the free span

    func testTheFreeSpanIsTheTallestGapBetweenOcclusions() {
        XCTAssertEqual(SystemColumn.tallestGap(in: 0...678, around: [29...66, 0...82]), 82...678)
        XCTAssertEqual(SystemColumn.tallestGap(in: 0...678, around: []), 0...678)
        // An occlusion in the middle: the longer side wins.
        XCTAssertEqual(SystemColumn.tallestGap(in: 0...600, around: [100...200]), 200...600)
        // Wholly occluded: nothing is free.
        let none = SystemColumn.tallestGap(in: 0...600, around: [0...600])
        XCTAssertEqual(none.upperBound - none.lowerBound, 0)
    }

    // MARK: - the map

    func testTheMapTakesTheColumnWhenItClearsTheCamera() {
        let safe = TrackRenderer.raceMapRect(track: track, in: screen, safeInsets: insets)
        let wide = TrackRenderer.raceMapRect(
            track: track, in: screen, safeInsets: insets, column: column)
        XCTAssertLessThanOrEqual(safe.maxX, screen.width - 84 + 0.5, "no column, no trespass")
        XCTAssertGreaterThan(wide.width, safe.width * 1.05, "the column bought no extra map")
        XCTAssertGreaterThan(wide.maxX, screen.width - 84, "the map never entered the column")
        XCTAssertGreaterThanOrEqual(wide.minY, 82, "the map runs under the camera")
    }

    func testTheMapStaysInTheSafeAreaWhenItWouldMeetTheCamera() {
        // The same column, occluded far further down: the wide fit would sit
        // under it, so the map keeps to the safe area.
        let low = SystemColumn(side: .right, width: 84, free: 400...678)
        let safe = TrackRenderer.raceMapRect(track: track, in: screen, safeInsets: insets)
        let map = TrackRenderer.raceMapRect(
            track: track, in: screen, safeInsets: insets, column: low)
        XCTAssertEqual(map, safe)
    }

    // MARK: - the boxes

    func testABoxBelowTheCameraReachesTheScreenEdge() {
        let map = TrackRenderer.raceMapRect(
            track: track, in: screen, safeInsets: insets, column: column)
        let facing = SeatingConfig(faceToFace: true, openCorner: .topLeft)
        let rig = CouchRig(colorIndices: [0, 1], seating: facing)
        rig.layout(size: screen, mapRect: map, safeInsets: insets, column: column)
        let near = rig.players[0], far = rig.players[1]
        XCTAssertEqual(near.content.maxX, screen.width, "the near box stops short of the column")
        XCTAssertEqual(near.content.maxY, screen.height - 34, "the home indicator is still kept")
        // The far box holds the camera's corner: its content stays clear.
        XCTAssertEqual(far.content.maxX, screen.width - 84, "the far box runs under the camera")
        // Without a column, every inset holds.
        let plain = CouchRig(colorIndices: [0, 1], seating: facing)
        plain.layout(size: screen, mapRect: map, safeInsets: insets)
        XCTAssertEqual(plain.players[0].content.maxX, screen.width - 84)
    }

    func testAColumnOnTheLeftIsMirrored() {
        let left = SystemColumn(side: .left, width: 84, free: 82...678)
        let leading = EdgeInsets(top: 0, leading: 84, bottom: 34, trailing: 0)
        XCTAssertEqual(left.relaxing(leading).leading, 0)
        let map = TrackRenderer.raceMapRect(
            track: track, in: screen, safeInsets: leading, column: left)
        let rig = CouchRig(colorIndices: [0])
        rig.layout(size: screen, mapRect: map, safeInsets: leading, column: left)
        XCTAssertEqual(rig.players[0].content.minX, 0)
        XCTAssertEqual(rig.players[0].content.maxX, screen.width)
    }
}
