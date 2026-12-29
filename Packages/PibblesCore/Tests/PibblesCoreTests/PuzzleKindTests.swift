import Foundation
import XCTest
@testable import PibblesCore

final class PuzzleKindTests: XCTestCase {
    func testTheAppOffersDuoPixelsStarsAndLinks() {
        // Decision of 29 December 2026: back to four puzzles (docs/voorstel-vier-puzzels.md)
        XCTAssertEqual(PuzzleKind.active, [PuzzleKind.logic, PuzzleKind.patterns, PuzzleKind.stars, PuzzleKind.links])
    }

    func testBlocksSignsAndSumsAreArchived() {
        for kind in [PuzzleKind.blocks, PuzzleKind.numbers, PuzzleKind.sums] {
            XCTAssertTrue(PuzzleKind.archived.contains(kind), kind.rawValue)
            XCTAssertFalse(PuzzleKind.active.contains(kind), kind.rawValue)
        }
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
        XCTAssertTrue(Daily.numbers(day: day).size > 0)
        XCTAssertTrue(Daily.sums(day: day).size > 0)
    }
}
