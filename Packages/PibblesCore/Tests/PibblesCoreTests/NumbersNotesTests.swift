import Foundation
import XCTest
@testable import PibblesCore

final class NumbersNotesTests: XCTestCase {
    func testEmptyHasNoNotes() {
        let notes = NumbersNotes.empty(size: 4)
        XCTAssertEqual(notes.count, 16)
        XCTAssertTrue(NumbersNotes.isEmpty(notes))
        XCTAssertFalse(NumbersNotes.has(notes, cell: 0, value: 1))
    }

    func testToggleAddsAndRemoves() {
        var notes = NumbersNotes.empty(size: 4)
        notes = NumbersNotes.toggled(notes, cell: 5, value: 2)
        notes = NumbersNotes.toggled(notes, cell: 5, value: 4)
        XCTAssertTrue(NumbersNotes.has(notes, cell: 5, value: 2))
        XCTAssertTrue(NumbersNotes.has(notes, cell: 5, value: 4))
        XCTAssertFalse(NumbersNotes.has(notes, cell: 5, value: 3))
        XCTAssertFalse(NumbersNotes.has(notes, cell: 6, value: 2))
        XCTAssertFalse(NumbersNotes.isEmpty(notes))
        notes = NumbersNotes.toggled(notes, cell: 5, value: 2)
        XCTAssertFalse(NumbersNotes.has(notes, cell: 5, value: 2))
        XCTAssertTrue(NumbersNotes.has(notes, cell: 5, value: 4))
    }

    func testToggleOutsideTheBoardChangesNothing() {
        let notes = NumbersNotes.empty(size: 4)
        XCTAssertEqual(NumbersNotes.toggled(notes, cell: 16, value: 1), notes)
        XCTAssertEqual(NumbersNotes.toggled(notes, cell: -1, value: 1), notes)
        XCTAssertEqual(NumbersNotes.toggled(notes, cell: 0, value: 0), notes)
        XCTAssertFalse(NumbersNotes.has(notes, cell: 99, value: 1))
    }

    func testClearedEmptiesOneSquare() {
        var notes = NumbersNotes.empty(size: 4)
        notes = NumbersNotes.toggled(notes, cell: 0, value: 1)
        notes = NumbersNotes.toggled(notes, cell: 1, value: 1)
        notes = NumbersNotes.cleared(notes, cell: 0)
        XCTAssertFalse(NumbersNotes.has(notes, cell: 0, value: 1))
        XCTAssertTrue(NumbersNotes.has(notes, cell: 1, value: 1))
    }

    /// Entering 3 in a square drops that square's notes and takes 3 out of the notes of
    /// its row and column; other notes stay.
    func testEnteringTidiesRowAndColumn() {
        var notes = NumbersNotes.empty(size: 4)
        // Square 5 is row 1, column 1.
        notes = NumbersNotes.toggled(notes, cell: 5, value: 1)
        notes = NumbersNotes.toggled(notes, cell: 5, value: 3)
        notes = NumbersNotes.toggled(notes, cell: 7, value: 3)   // same row
        notes = NumbersNotes.toggled(notes, cell: 7, value: 2)
        notes = NumbersNotes.toggled(notes, cell: 13, value: 3)  // same column
        notes = NumbersNotes.toggled(notes, cell: 10, value: 3)  // neither
        notes = NumbersNotes.afterEntering(notes, size: 4, cell: 5, value: 3)
        XCTAssertEqual(notes[5], 0)
        XCTAssertFalse(NumbersNotes.has(notes, cell: 7, value: 3))
        XCTAssertTrue(NumbersNotes.has(notes, cell: 7, value: 2))
        XCTAssertFalse(NumbersNotes.has(notes, cell: 13, value: 3))
        XCTAssertTrue(NumbersNotes.has(notes, cell: 10, value: 3))
    }

    func testErasingKeepsNotes() {
        var notes = NumbersNotes.empty(size: 4)
        notes = NumbersNotes.toggled(notes, cell: 7, value: 3)
        XCTAssertEqual(NumbersNotes.afterEntering(notes, size: 4, cell: 5, value: 0), notes)
    }
}
