import XCTest
import Foundation
@testable import PibblesCore

/// Edition 3 (from 29 November 2026): boards grow at most once a week (Links twice) and the
/// number of steps above level 1 is lower. The puzzles come through `Daily`, as in the app.
final class EditionThreeTests: XCTestCase {
    /// Monday 30 November 2026.
    let monday = 329

    func testBoardsGrowAtMostOnce() {
        var blocks = [Int]()
        var pieces = [Int]()
        var duo = [Int]()
        var pixels = [Int]()
        var signs = [Int]()
        var sums = [Int]()
        var stars = [Int]()
        var links = [Int]()
        for weekday in 0..<7 {
            let day = monday + weekday
            blocks.append(Daily.blocks(day: day)?.size ?? 0)
            pieces.append(Daily.blocks(day: day)?.pieces.count ?? 0)
            duo.append(Daily.logic(day: day).size)
            pixels.append(Daily.patterns(day: day).size)
            signs.append(Daily.numbers(day: day).size)
            sums.append(Daily.sums(day: day).size)
            stars.append(Daily.stars(day: day).size)
            links.append(Daily.links(day: day).size)
        }
        XCTAssertEqual(blocks, [5, 5, 5, 6, 6, 6, 6])
        XCTAssertEqual(pieces, [4, 4, 5, 5, 6, 6, 7])
        XCTAssertEqual(duo, [6, 6, 6, 6, 6, 6, 6])
        XCTAssertEqual(pixels, [5, 5, 5, 6, 6, 6, 6])
        XCTAssertEqual(signs, [4, 4, 4, 5, 5, 5, 5])
        XCTAssertEqual(sums, [4, 4, 4, 5, 5, 5, 5])
        XCTAssertEqual(stars, [5, 5, 5, 6, 6, 6, 6])
        XCTAssertEqual(links, [5, 5, 6, 6, 6, 7, 7])
    }

    func testEveryPuzzleHasOneSolutionAndStaysWithinTheWeekday() {
        let hardDuo = [0, 0, 0, 0, 0, 2, 3]
        let hardPixels = [0, 0, 1, 1, 2, 2, 3]
        let hardSigns = [0, 0, 1, 1, 2, 3, 4]
        for week in 0..<2 {
            for weekday in 0..<7 {
                let day = monday + week * 7 + weekday
                let duo = Daily.logic(day: day)
                XCTAssertEqual(LogicSolver.countSolutions(size: 6, givens: duo.givens, limit: 2), 1)
                let duoGrade = LogicReasoner.grade(size: 6, givens: duo.givens, maxLevel: 2)
                XCTAssertTrue((duoGrade?.hardSteps ?? 99) <= hardDuo[weekday])
                let pixels = Daily.patterns(day: day)
                let pixelsGrade = PatternsReasoner.grade(size: pixels.size, rowClues: pixels.rowClues, colClues: pixels.colClues, maxLevel: 2)
                XCTAssertTrue((pixelsGrade?.hardSteps ?? 99) <= hardPixels[weekday])
                let signs = Daily.numbers(day: day)
                XCTAssertEqual(NumbersSolver.countSolutions(size: signs.size, givens: signs.givens, relations: signs.relations, limit: 2), 1)
                var given = 0
                for value in signs.givens { if value > 0 { given += 1 } }
                XCTAssertTrue(given >= 1)
                // Following the hints solves Signs within the weekday's number of harder steps.
                var values = signs.givens
                var hard = 0
                var count = 0
                while let step = NumbersReasoner.next(signs, values: values), count < 100 {
                    if step.level > 1 { hard += 1 }
                    XCTAssertTrue(step.level <= 2)
                    for k in 0..<step.cells.count { values[step.cells[k]] = step.values[k] }
                    count += 1
                }
                XCTAssertEqual(values, signs.solution)
                XCTAssertTrue(hard <= hardSigns[weekday])
                let sums = Daily.sums(day: day)
                XCTAssertEqual(SumsSolver.countSolutions(size: sums.size, cages: sums.cages, sums: sums.sums, limit: 2), 1)
                let stars = Daily.stars(day: day)
                XCTAssertEqual(StarsSolver.countSolutions(size: stars.size, regions: stars.regions, limit: 2), 1)
                let links = Daily.links(day: day)
                XCTAssertEqual(LinksSolver.countSolutions(size: links.size, ends: links.ends, limit: 2), 1)
                XCTAssertNotNil(Daily.blocks(day: day))
            }
        }
    }

    func sum(_ values: [Int], _ start: Int64) -> Int64 {
        var hash = start
        let prime: Int64 = 31
        let mask: Int64 = 0xFFFFFFF
        for value in values { hash = (hash * prime + Int64(value + 2)) & mask }
        return hash
    }

    /// One number over the whole week of 30 November 2026, all seven kinds. Recorded on
    /// 28 November 2026; the Kotlin translation must give the same.
    func testFingerprint() {
        var hash: Int64 = 7
        for weekday in 0..<7 {
            let day = monday + weekday
            hash = sum(Daily.blocks(day: day)?.solution ?? [Int](), hash)
            hash = sum(Daily.logic(day: day).givens, hash)
            hash = sum(Daily.patterns(day: day).solution, hash)
            hash = sum(Daily.numbers(day: day).givens, hash)
            hash = sum(Daily.sums(day: day).sums, hash)
            hash = sum(Daily.stars(day: day).solution, hash)
            hash = sum(Daily.links(day: day).ends, hash)
        }
        XCTAssertEqual(hash, 222108096)
    }
}
