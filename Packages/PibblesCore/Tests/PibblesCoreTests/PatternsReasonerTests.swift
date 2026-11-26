import XCTest
import Foundation
@testable import PibblesCore

final class PatternsReasonerTests: XCTestCase {
    /// 5 × 5: rows 5 / 1 1 / 0 / 3 / 2 2.
    func puzzle() -> PatternsPuzzle {
        let solution = [1, 1, 1, 1, 1,
                        1, 0, 0, 0, 1,
                        0, 0, 0, 0, 0,
                        0, 1, 1, 1, 0,
                        1, 1, 0, 1, 1]
        return PatternsRules.puzzle(size: 5, solution: solution)
    }

    func testAFullRowComesFirstAndIsLevelOne() {
        let p = puzzle()
        let step = PatternsReasoner.next(p, cells: Array(repeating: 0, count: 25))
        XCTAssertEqual(step?.cells, [0, 1, 2, 3, 4])
        XCTAssertEqual(step?.values, [1, 1, 1, 1, 1])
        XCTAssertEqual(step?.because, [0, 1, 2, 3, 4])
        XCTAssertEqual(step?.level, 1)
    }

    func testOverlapInAnEmptyLine() {
        // Row with clue 3 in 5 squares: the middle square is always filled.
        let grid = Array(repeating: -1, count: 25)
        let rows: [[Int]] = [[3], [1], [1], [1], [1]]
        let cols: [[Int]] = [[1], [1], [1], [1], [1]]
        let step = PatternsReasoner.step(size: 5, rowClues: rows, colClues: cols, grid: grid, maxLevel: 1)
        XCTAssertEqual(step?.cells, [2])
        XCTAssertEqual(step?.values, [1])
        XCTAssertEqual(step?.level, 1)
    }

    func testAHalfKnownLineIsLevelTwo() {
        // Row 0, clue 2, with the first square filled (and column 1 done): the second is
        // filled, the rest empty.
        var grid = Array(repeating: -1, count: 25)
        grid[0] = 1
        for index in [5, 10, 15, 20] { grid[index] = 0 }
        let rows: [[Int]] = [[2], [1], [1], [1], [1]]
        let cols: [[Int]] = [[1], [1], [1], [1], [2]]
        XCTAssertNil(PatternsReasoner.step(size: 5, rowClues: rows, colClues: cols, grid: grid, maxLevel: 1))
        let step = PatternsReasoner.step(size: 5, rowClues: rows, colClues: cols, grid: grid, maxLevel: 2)
        XCTAssertEqual(step?.cells, [1, 2, 3, 4])
        XCTAssertEqual(step?.values, [1, 2, 2, 2])
        XCTAssertEqual(step?.level, 2)
    }

    func testAWrongSquareIsRepairedFirst() {
        let p = puzzle()
        var cells = Array(repeating: 0, count: 25)
        cells[6] = 1
        let fix = PatternsReasoner.next(p, cells: cells)
        XCTAssertEqual(fix?.isFix, true)
        XCTAssertEqual(fix?.cells, [6])
        XCTAssertEqual(fix?.values, [2])
        // Row 2 is 1 1: with the second square filled next to the first, column 2 breaks.
        XCTAssertFalse(fix?.english.hasPrefix("This square is not right") ?? true)
        cells[6] = 0
        cells[0] = 2
        XCTAssertEqual(PatternsReasoner.next(p, cells: cells)?.values, [1])
        XCTAssertNil(PatternsReasoner.next(p, cells: p.solution))
    }

    func testEditionTwoFollowsTheHintsWithinTheWeekdayLimit() {
        for weekday in 0..<7 {
            for seed in ["patterns|2026-11-27", "patterns|2026-12-02", "x"] {
                let p = PatternsGenerator.generate(weekday: weekday, seed: seed, edition: 2)
                XCTAssertEqual(p.size, PatternsGenerator.sizes[weekday])
                XCTAssertEqual(PatternsSolver.countSolutions(size: p.size, rowClues: p.rowClues, colClues: p.colClues, limit: 2), 1)
                var cells = Array(repeating: 0, count: p.size * p.size)
                var hard = 0
                var count = 0
                while let step = PatternsReasoner.next(p, cells: cells), count < 100 {
                    XCTAssertTrue(step.level <= 2)
                    if step.level > 1 { hard += 1 }
                    for k in 0..<step.cells.count { cells[step.cells[k]] = step.values[k] }
                    count += 1
                }
                XCTAssertTrue(PatternsRules.isSolved(p, cells: cells))
                XCTAssertTrue(hard <= PatternsGenerator.logicalHardSteps[weekday])
            }
        }
    }

    func testEditionTwoFingerprint() {
        let p = PatternsGenerator.generate(weekday: 4, seed: "patterns|2026-11-27", edition: 2)
        // Recorded on 26 November 2026; the Kotlin translation must give the same.
        XCTAssertEqual(p.solution, [1, 1, 0, 0, 1, 1, 0, 0, 1, 1, 0, 0, 0, 0, 1, 1, 0, 0, 1, 0, 0, 0, 0, 1, 1, 0, 0, 0, 0, 1, 1, 1, 1, 1, 1, 1])
    }

    func testEditionTwoIsFast() {
        let start = Date()
        for index in 0..<20 { _ = PatternsGenerator.generate(weekday: index % 7, seed: "fast\(index)", edition: 2) }
        XCTAssertTrue(Date().timeIntervalSince(start) < 2.0)
    }
}
