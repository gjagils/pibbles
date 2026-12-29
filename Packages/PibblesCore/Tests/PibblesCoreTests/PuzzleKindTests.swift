import Foundation
import XCTest
@testable import PibblesCore

final class PuzzleKindTests: XCTestCase {
    func testBlocksIsArchived() {
        XCTAssertTrue(PuzzleKind.archived.contains(PuzzleKind.blocks))
        XCTAssertFalse(PuzzleKind.active.contains(PuzzleKind.blocks))
    }

    func testActiveAndArchivedTogetherAreAllKinds() {
        XCTAssertEqual(PuzzleKind.active.count + PuzzleKind.archived.count, PuzzleKind.allCases.count)
        for kind in PuzzleKind.allCases {
            XCTAssertTrue(PuzzleKind.active.contains(kind) != PuzzleKind.archived.contains(kind), kind.rawValue)
        }
    }

    func testThereIsAlwaysAPuzzleOnOffer() {
        // The screens start on `active[0]`
        XCTAssertFalse(PuzzleKind.active.isEmpty)
    }

    func testAnArchivedKindStillHasItsDailyPuzzle() {
        // Archived means hidden in the app; the generator and the week pack keep it
        let day = PuzzleCalendar.dayNumber(year: 2026, month: 12, day: 29)
        XCTAssertNotNil(Daily.blocks(day: day))
    }
}
