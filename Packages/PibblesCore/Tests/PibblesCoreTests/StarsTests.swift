import Foundation
import XCTest
@testable import PibblesCore

/// A 4×4 puzzle with exactly one solution, columns [1, 3, 0, 2]:
/// 0 0 1 1
/// 1 1 1 1
/// 2 2 2 2
/// 3 3 3 3
/// With rows as regions a 4×4 grid has two solutions, [1, 3, 0, 2] and [2, 0, 3, 1]; moving
/// cells 2 and 3 into region 1 puts two stars of the second one in region 1.
private let regions4 = [0, 0, 1, 1,
                        1, 1, 1, 1,
                        2, 2, 2, 2,
                        3, 3, 3, 3]

private func puzzle4() -> StarsPuzzle {
    return StarsPuzzle(size: 4, regions: regions4, solution: [1, 3, 0, 2])
}

/// Per cell 0, with 2 (star) at the given cells.
private func stars(_ cells: [Int], count: Int) -> [Int] {
    var grid = Array(repeating: 0, count: count)
    for cell in cells {
        grid[cell] = 2
    }
    return grid
}

/// Region ids by rows: region r is row r.
private func rowRegions(_ n: Int) -> [Int] {
    var list = [Int]()
    var cell = 0
    while cell < n * n {
        list.append(cell / n)
        cell += 1
    }
    return list
}

final class StarsRulesTests: XCTestCase {
    func testSolvedGrid() {
        let grid = stars([1, 7, 8, 14], count: 16)
        XCTAssertTrue(StarsRules.isSolved(puzzle4(), stars: grid))
        XCTAssertEqual(StarsRules.conflicts(puzzle4(), stars: grid), [Int]())
    }

    func testNoStarMarksDoNotMatter() {
        var grid = stars([1, 7, 8, 14], count: 16)
        grid[0] = 1
        grid[15] = 1
        XCTAssertTrue(StarsRules.isSolved(puzzle4(), stars: grid))
    }

    func testMissingStarIsNotSolved() {
        let grid = stars([1, 7, 8], count: 16)
        XCTAssertFalse(StarsRules.isSolved(puzzle4(), stars: grid))
        XCTAssertEqual(StarsRules.conflicts(puzzle4(), stars: grid), [Int]())
    }

    func testWrongLengthIsNotSolved() {
        XCTAssertFalse(StarsRules.isSolved(puzzle4(), stars: [2, 0, 0]))
        XCTAssertEqual(StarsRules.conflicts(puzzle4(), stars: [2, 2, 0]), [Int]())
        XCTAssertEqual(StarsRules.autoMarks(puzzle4(), stars: [2, 2, 0]), [Int]())
    }

    func testRulesNotTheStoredSolution() {
        // A valid placement is solved even when the stored solution says otherwise.
        let other = StarsPuzzle(size: 4, regions: rowRegions(4), solution: [1, 3, 0, 2])
        XCTAssertTrue(StarsRules.isSolved(other, stars: stars([2, 4, 11, 13], count: 16)))
    }

    func testOtherPlacementBreaksRegion() {
        // [2, 0, 3, 1]: cells 2 and 4 are both in region 1.
        let grid = stars([2, 4, 11, 13], count: 16)
        XCTAssertFalse(StarsRules.isSolved(puzzle4(), stars: grid))
        XCTAssertEqual(StarsRules.conflicts(puzzle4(), stars: grid), [2, 4])
    }

    func testConflicts() {
        // Touching diagonally.
        XCTAssertEqual(StarsRules.conflicts(puzzle4(), stars: stars([0, 5], count: 16)), [0, 5])
        // Same row (also same region).
        XCTAssertEqual(StarsRules.conflicts(puzzle4(), stars: stars([8, 10], count: 16)), [8, 10])
        // Same column, far apart.
        XCTAssertEqual(StarsRules.conflicts(puzzle4(), stars: stars([0, 8], count: 16)), [0, 8])
        // Same region only.
        XCTAssertEqual(StarsRules.conflicts(puzzle4(), stars: stars([3, 4], count: 16)), [3, 4])
        // Fine together, a third one clashes with one of them.
        XCTAssertEqual(StarsRules.conflicts(puzzle4(), stars: stars([1, 7, 9], count: 16)), [1, 9])
        // Too many stars is not solved.
        XCTAssertFalse(StarsRules.isSolved(puzzle4(), stars: stars([1, 7, 8, 14, 9], count: 16)))
    }

    func testAutoMarks() {
        // Star at cell 1 (row 0, column 1, region 0): row 0, column 1, region 0 and the
        // neighbours 0, 2, 4, 5, 6.
        XCTAssertEqual(StarsRules.autoMarks(puzzle4(), stars: stars([1], count: 16)), [0, 2, 3, 4, 5, 6, 9, 13])
        // Cells the player marked or starred are not empty, so not listed.
        var grid = stars([1], count: 16)
        grid[4] = 1
        XCTAssertEqual(StarsRules.autoMarks(puzzle4(), stars: grid), [0, 2, 3, 5, 6, 9, 13])
        // Star at cell 14 (row 3, column 2, region 3).
        XCTAssertEqual(StarsRules.autoMarks(puzzle4(), stars: stars([14], count: 16)),
                       [2, 6, 9, 10, 11, 12, 13, 15])
        XCTAssertEqual(StarsRules.autoMarks(puzzle4(), stars: Array(repeating: 0, count: 16)), [Int]())
    }

    func testAutoMarksOfRegion() {
        // Star at cell 3 (region 1): every other region-1 cell is marked.
        XCTAssertEqual(StarsRules.autoMarks(puzzle4(), stars: stars([3], count: 16)), [0, 1, 2, 4, 5, 6, 7, 11, 15])
    }
}

final class StarsSolverTests: XCTestCase {
    func testUnique() {
        XCTAssertEqual(StarsSolver.countSolutions(size: 4, regions: regions4, limit: 10), 1)
        XCTAssertEqual(StarsSolver.firstSolution(size: 4, regions: regions4), [1, 3, 0, 2])
    }

    func testAmbiguousRowsAsRegions() {
        // Regions by rows add nothing: the count is the number of permutations without
        // neighbouring columns in consecutive rows (2, 14, 90, 646).
        XCTAssertEqual(StarsSolver.countSolutions(size: 4, regions: rowRegions(4), limit: 1000), 2)
        XCTAssertEqual(StarsSolver.countSolutions(size: 5, regions: rowRegions(5), limit: 1000), 14)
        XCTAssertEqual(StarsSolver.countSolutions(size: 6, regions: rowRegions(6), limit: 1000), 90)
        XCTAssertEqual(StarsSolver.countSolutions(size: 7, regions: rowRegions(7), limit: 1000), 646)
        XCTAssertEqual(StarsSolver.countSolutions(size: 5, regions: rowRegions(5), limit: 2), 2)
    }

    func testImpossible() {
        // No placement at all on 2×2 and 3×3.
        XCTAssertEqual(StarsSolver.countSolutions(size: 2, regions: rowRegions(2), limit: 10), 0)
        XCTAssertEqual(StarsSolver.countSolutions(size: 3, regions: rowRegions(3), limit: 10), 0)
        // Regions 0 and 1 are 2×1 blocks on top of each other: their stars always touch.
        let blocked = [0, 0, 2, 2,
                       1, 1, 2, 2,
                       3, 3, 3, 3,
                       3, 3, 3, 3]
        XCTAssertEqual(StarsSolver.countSolutions(size: 4, regions: blocked, limit: 10), 0)
        XCTAssertNil(StarsSolver.firstSolution(size: 4, regions: blocked))
    }

    func testMalformed() {
        XCTAssertEqual(StarsSolver.countSolutions(size: 4, regions: [0, 1, 2, 3], limit: 10), 0)
        var outOfRange = regions4
        outOfRange[15] = 4
        XCTAssertEqual(StarsSolver.countSolutions(size: 4, regions: outOfRange, limit: 10), 0)
        var negative = regions4
        negative[0] = -1
        XCTAssertEqual(StarsSolver.countSolutions(size: 4, regions: negative, limit: 10), 0)
        // Region 3 missing (only ids 0…2).
        var missing = regions4
        var cell = 12
        while cell < 16 {
            missing[cell] = 2
            cell += 1
        }
        XCTAssertEqual(StarsSolver.countSolutions(size: 4, regions: missing, limit: 10), 0)
        XCTAssertEqual(StarsSolver.countSolutions(size: 0, regions: [Int](), limit: 10), 0)
        XCTAssertEqual(StarsSolver.countSolutions(size: 4, regions: regions4, limit: 0), 0)
        XCTAssertEqual(StarsSolver.countSolutions(size: 1, regions: [0], limit: 10), 1)
    }
}

final class StarsGeneratorTests: XCTestCase {
    private func check(_ weekday: Int, regions: [Int], solution: [Int]) {
        let seed = PuzzleKind.stars.seed(dateKey: PuzzleCalendar.dateKey(day: PuzzleCalendar.dayNumber(year: 2026, month: 11, day: 23 + weekday)))
        let puzzle = StarsGenerator.generate(weekday: weekday, seed: seed)
        XCTAssertEqual(puzzle.size, StarsGenerator.sizes[weekday], seed)
        XCTAssertEqual(puzzle.regions, regions, seed)
        XCTAssertEqual(puzzle.solution, solution, seed)
    }

    /// Recorded from a Swift run; the same test runs in Kotlin through Skip, so both agree.
    /// Seeds `stars|2026-11-23` (Monday) … `stars|2026-11-29` (Sunday).
    func testFingerprints() {
        check(0, regions: [1, 1, 2, 0, 0, 1, 1, 2, 2, 0, 1, 4, 2, 2, 2, 1, 4, 4, 2, 3, 1, 4, 3, 3, 3],
              solution: [3, 0, 2, 4, 1])
        check(1, regions: [1, 1, 0, 0, 0, 1, 1, 0, 0, 0, 4, 1, 2, 2, 3, 4, 4, 4, 3, 3, 4, 4, 4, 4, 4],
              solution: [3, 0, 2, 4, 1])
        check(2, regions: [1, 1, 1, 1, 0, 2, 1, 1, 1, 1, 0, 2, 1, 1, 1, 1, 2, 2, 5, 3, 3, 4, 4, 2, 5, 3, 3, 4,
                           4, 2, 5, 5, 5, 5, 4, 2],
              solution: [4, 2, 5, 1, 3, 0])
        check(3, regions: [0, 0, 0, 1, 1, 1, 0, 0, 1, 1, 1, 1, 2, 0, 0, 1, 1, 1, 2, 2, 3, 3, 1, 1, 4, 4, 3, 3,
                           5, 5, 4, 3, 3, 3, 3, 5],
              solution: [2, 4, 0, 3, 1, 5])
        check(4, regions: [0, 0, 2, 2, 2, 2, 0, 4, 2, 2, 1, 1, 0, 4, 4, 2, 1, 5, 3, 4, 4, 2, 1, 5, 3, 4, 4, 4,
                           5, 5, 3, 5, 5, 5, 5, 5],
              solution: [1, 5, 3, 0, 2, 4])
        check(5, regions: [1, 1, 1, 0, 0, 0, 0, 1, 3, 1, 1, 0, 0, 0, 1, 3, 1, 0, 0, 2, 2, 3, 3, 5, 0, 2, 2, 2,
                           3, 3, 5, 2, 2, 2, 4, 3, 5, 5, 5, 5, 4, 4, 3, 5, 5, 5, 6, 6, 4],
              solution: [3, 0, 5, 1, 6, 2, 4])
        check(6, regions: [1, 1, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 2, 0, 1, 1, 1, 1, 0, 2, 0, 1, 1, 3, 3, 0, 0, 5,
                           4, 4, 4, 0, 0, 5, 5, 4, 6, 4, 0, 0, 5, 5, 4, 6, 6, 6, 5, 5, 5],
              solution: [4, 0, 5, 3, 1, 6, 2])
    }

    func testSizes() {
        XCTAssertEqual(StarsGenerator.sizes, [5, 5, 6, 6, 6, 7, 7])
    }

    func testSameSeedGivesTheSamePuzzle() {
        XCTAssertEqual(StarsGenerator.generate(weekday: 5, seed: "abc"), StarsGenerator.generate(weekday: 5, seed: "abc"))
        XCTAssertNotEqual(StarsGenerator.generate(weekday: 5, seed: "abc"), StarsGenerator.generate(weekday: 5, seed: "abd"))
    }

    /// Every region is one orthogonally connected piece.
    private func regionsConnected(_ size: Int, _ regions: [Int]) -> Bool {
        var region = 0
        while region < size {
            var start = -1
            var total = 0
            var cell = 0
            while cell < size * size {
                if regions[cell] == region {
                    total += 1
                    if start < 0 { start = cell }
                }
                cell += 1
            }
            if start < 0 { return false }
            var seen = Array(repeating: false, count: size * size)
            var stack = [start]
            seen[start] = true
            var reached = 0
            while !stack.isEmpty {
                let current = stack.removeLast()
                reached += 1
                let row = current / size
                let col = current % size
                var next = [Int]()
                if row > 0 { next.append(current - size) }
                if row + 1 < size { next.append(current + size) }
                if col > 0 { next.append(current - 1) }
                if col + 1 < size { next.append(current + 1) }
                for other in next {
                    if !seen[other] && regions[other] == region {
                        seen[other] = true
                        stack.append(other)
                    }
                }
            }
            if reached != total { return false }
            region += 1
        }
        return true
    }

    private func assertValid(_ puzzle: StarsPuzzle, _ label: String) {
        let n = puzzle.size
        XCTAssertEqual(puzzle.regions.count, n * n, label)
        XCTAssertEqual(puzzle.solution.count, n, label)
        var grid = Array(repeating: 0, count: n * n)
        var row = 0
        while row < n {
            grid[row * n + puzzle.solution[row]] = 2
            row += 1
        }
        XCTAssertTrue(StarsRules.isSolved(puzzle, stars: grid), label)
        XCTAssertTrue(regionsConnected(n, puzzle.regions), label)
        XCTAssertEqual(StarsSolver.countSolutions(size: n, regions: puzzle.regions, limit: 2), 1, label)
        XCTAssertEqual(StarsSolver.firstSolution(size: n, regions: puzzle.regions) ?? [Int](), puzzle.solution, label)
    }

    func testGeneratedPuzzlesAreValidAndUnique() {
        for weekday in 0..<7 {
            for seed in ["stars|2026-01-05", "stars|2027-03-14", "a", "b"] {
                let puzzle = StarsGenerator.generate(weekday: weekday, seed: seed)
                XCTAssertEqual(puzzle.size, StarsGenerator.sizes[weekday])
                assertValid(puzzle, "\(weekday) \(seed)")
            }
        }
    }

    func testFallbacksAreValidAndUnique() {
        for size in [5, 6, 7, 8] {
            assertValid(StarsGenerator.fallback(size: size), "fallback \(size)")
        }
    }

    func testGenerationTime() {
        var weekday = 0
        while weekday < 7 {
            let start = Date()
            var round = 0
            while round < 5 {
                _ = StarsGenerator.generate(weekday: weekday, seed: "time|\(round)")
                round += 1
            }
            let milliseconds = Int(Date().timeIntervalSince(start) * 1000.0) / 5
            print("STARS TIMING weekday \(weekday) size \(StarsGenerator.sizes[weekday]): \(milliseconds) ms per puzzle")
            XCTAssertLessThan(milliseconds, 5000)
            weekday += 1
        }
    }

    func testJSONRoundTripWithExactKeys() throws {
        let puzzle = puzzle4()
        let data = try JSONEncoder().encode(puzzle)
        let decoded = try JSONDecoder().decode(StarsPuzzle.self, from: data)
        XCTAssertEqual(decoded, puzzle)

        let json = "{\"size\":4,\"regions\":[0,0,1,1,1,1,1,1,2,2,2,2,3,3,3,3],\"solution\":[1,3,0,2]}"
        let parsed = try JSONDecoder().decode(StarsPuzzle.self, from: json.data(using: String.Encoding.utf8)!)
        XCTAssertEqual(parsed, puzzle)

        let text = String(data: data, encoding: String.Encoding.utf8) ?? ""
        for key in ["\"size\"", "\"regions\"", "\"solution\""] {
            XCTAssertTrue(text.contains(key), key)
        }
        XCTAssertFalse(text.contains("\"stars\""))
    }
}

final class StarsReasonerTests: XCTestCase {
    /// 5 × 5 with rows as areas, except that area 0 is only `first` and the rest of row 0
    /// joins area 1.
    private func rowsWithSmallArea(_ first: [Int]) -> [Int] {
        var regions = rowRegions(5)
        for cell in 0..<5 { regions[cell] = 1 }
        for cell in first { regions[cell] = 0 }
        return regions
    }

    private func empty(_ n: Int) -> [Int] {
        return Array(repeating: 0, count: n * n)
    }

    /// Columns as areas.
    private func columnRegions(_ n: Int) -> [Int] {
        var list = [Int]()
        for cell in 0..<(n * n) { list.append(cell % n) }
        return list
    }

    func testSquaresAroundAStarAreKnownWithoutAStep() {
        var grid = empty(5)
        grid[4] = 2
        let free = StarsReasoner.freeSquares(size: 5, regions: rowRegions(5), grid: grid)
        var spots = [Int]()
        for cell in 0..<25 {
            if free[cell] { spots.append(cell) }
        }
        // Row 0, column 4 and the square touching the star diagonally (8) are out.
        XCTAssertEqual(spots, [5, 6, 7, 10, 11, 12, 13, 15, 16, 17, 18, 20, 21, 22, 23])
    }

    func testOneFreeSquareIsLevelOne() {
        // An area of one square.
        let single = StarsReasoner.step(size: 5, regions: rowsWithSmallArea([0]), grid: empty(5), maxLevel: 1)
        XCTAssertEqual(single?.cells, [0])
        XCTAssertEqual(single?.values, [2])
        XCTAssertEqual(single?.level, 1)
        XCTAssertEqual(single?.dutch, "Dit gebied is maar één vak groot: daar komt de ster.")
        // Columns as areas, four marks in the first row: it has one square left.
        var grid = empty(5)
        for cell in 0..<4 { grid[cell] = 1 }
        let row = StarsReasoner.step(size: 5, regions: columnRegions(5), grid: grid, maxLevel: 1)
        XCTAssertEqual(row?.cells, [4])
        XCTAssertEqual(row?.values, [2])
        XCTAssertEqual(row?.because, [0, 1, 2, 3, 4])
        XCTAssertEqual(row?.english, "In row 1 only one square is still free: the star goes there.")
        XCTAssertEqual(row?.dutch, "In rij 1 is nog maar één vak vrij: daar komt de ster.")
        // A star on 16 rules out 10, 15 and 20 in the first column; with a mark on 5 only
        // square 0 is left there.
        grid = empty(5)
        grid[16] = 2
        XCTAssertNil(StarsReasoner.step(size: 5, regions: rowRegions(5), grid: grid, maxLevel: 1))
        grid[5] = 1
        let column = StarsReasoner.step(size: 5, regions: rowRegions(5), grid: grid, maxLevel: 1)
        XCTAssertEqual(column?.cells, [0])
        XCTAssertEqual(column?.english, "In column 1 only one square is still free: the star goes there.")
    }

    func testAreaInOneLineIsLevelTwo() {
        // Area 0 is the squares 0 and 1: its star is in row 1, the rest of row 1 is out.
        let regions = rowsWithSmallArea([0, 1])
        XCTAssertNil(StarsReasoner.step(size: 5, regions: regions, grid: empty(5), maxLevel: 1))
        let step = StarsReasoner.step(size: 5, regions: regions, grid: empty(5), maxLevel: 2, gentle: true)
        XCTAssertEqual(step?.cells, [2, 3, 4])
        XCTAssertEqual(step?.values, [1, 1, 1])
        XCTAssertEqual(step?.because, [0, 1])
        XCTAssertEqual(step?.level, 2)
        XCTAssertEqual(step?.dutch, "De ster van dit gebied kan alleen in rij 1 komen, dus de rest van rij 1 krijgt geen ster.")
        // A vertical pair clears the rest of its column.
        let upright = StarsReasoner.areaLineSteps(size: 5, regions: rowsWithSmallArea([0, 5]),
                                                  free: Array(repeating: true, count: 25),
                                                  spots: [[0, 5], [Int](), [Int](), [Int](), [Int]()])
        XCTAssertEqual(upright.first?.cells, [10, 15, 20])
        XCTAssertEqual(upright.first?.english, "The star of this area can only be in column 1, so the rest of column 1 gets no star.")
    }

    func testBlockingASmallAreaIsLevelTwo() {
        // Area 0 is the corner 0, 1, 5: a star on 6 touches all three.
        let regions = rowsWithSmallArea([0, 1, 5])
        XCTAssertNil(StarsReasoner.step(size: 5, regions: regions, grid: empty(5), maxLevel: 1))
        let step = StarsReasoner.step(size: 5, regions: regions, grid: empty(5), maxLevel: 2, gentle: true)
        XCTAssertEqual(step?.cells, [6])
        XCTAssertEqual(step?.values, [1])
        XCTAssertEqual(step?.because, [0, 1, 5])
        XCTAssertEqual(step?.level, 2)
        XCTAssertEqual(step?.dutch, "Een ster hier zou elk vrij vak van dit gebied blokkeren, dus hier geen ster.")
    }

    func testLineInOneAreaIsLevelTwo() {
        // Area 0 is row 0 and the squares 5 and 6: row 1 lies in it, so 5 and 6 are out.
        var regions = rowRegions(5)
        regions[5] = 0
        regions[6] = 0
        let free = Array(repeating: true, count: 25)
        let spots = StarsReasoner.units(size: 5, regions: regions)
        let line = StarsReasoner.lineAreaSteps(size: 5, regions: regions, free: free, spots: spots)
        XCTAssertEqual(line.first?.cells, [5, 6])
        XCTAssertEqual(line.first?.because, [0, 1, 2, 3, 4])
        XCTAssertEqual(line.first?.level, 2)
        XCTAssertEqual(line.first?.english, "The free squares of row 1 are all in one area. That area's star is in row 1, so the rest of the area gets none.")
    }

    func testBlockingALineIsLevelTwoButNotGentle() {
        // Columns as areas; marks leave row 2 the squares 5, 6 and 7. A star on 1 or 11
        // touches all three. No area is small, so a gentle solve finds nothing.
        var grid = empty(5)
        grid[8] = 1
        grid[9] = 1
        XCTAssertNil(StarsReasoner.step(size: 5, regions: columnRegions(5), grid: grid, maxLevel: 1))
        XCTAssertNil(StarsReasoner.step(size: 5, regions: columnRegions(5), grid: grid, maxLevel: 2, gentle: true))
        let step = StarsReasoner.step(size: 5, regions: columnRegions(5), grid: grid, maxLevel: 2)
        XCTAssertEqual(step?.cells, [1, 11])
        XCTAssertEqual(step?.values, [1, 1])
        XCTAssertEqual(step?.because, [5, 6, 7])
        XCTAssertEqual(step?.level, 2)
        XCTAssertEqual(step?.dutch, "Een ster op een van deze vakken zou elk vrij vak van rij 2 blokkeren, dus ze krijgen geen ster.")
    }

    /// 6 × 6: two blocks of 2 × 2 on the left (areas 0 and 1), the rest of rows 0–1 and 2–3
    /// (areas 2 and 3), then rows 4 and 5.
    private let blocks6 = [0, 0, 2, 2, 2, 2,
                           0, 0, 2, 2, 2, 2,
                           1, 1, 3, 3, 3, 3,
                           1, 1, 3, 3, 3, 3,
                           4, 4, 4, 4, 4, 4,
                           5, 5, 5, 5, 5, 5]

    func testTwoAreasInTwoLinesIsLevelThree() {
        XCTAssertNil(StarsReasoner.step(size: 6, regions: blocks6, grid: empty(6), maxLevel: 2))
        let step = StarsReasoner.step(size: 6, regions: blocks6, grid: empty(6), maxLevel: 3)
        XCTAssertEqual(step?.cells, [24, 25, 30, 31])
        XCTAssertEqual(step?.values, [1, 1, 1, 1])
        XCTAssertEqual(step?.because, [0, 1, 6, 7, 12, 13, 18, 19])
        XCTAssertEqual(step?.level, 3)
        XCTAssertEqual(step?.dutch, "Deze twee gebieden kunnen hun ster alleen in kolom 1 en 2 krijgen. Dan zijn die kolommen vol: de rest ervan krijgt geen ster.")
    }

    func testTwoLinesInTwoAreasIsLevelThree() {
        // Rows 0 and 1 lie in the areas 0 and 1, which also reach into row 2.
        let regions = [0, 0, 0, 1, 1, 1,
                       0, 0, 0, 1, 1, 1,
                       0, 0, 5, 5, 1, 1,
                       2, 2, 2, 2, 2, 2,
                       3, 3, 3, 3, 3, 3,
                       4, 4, 4, 4, 4, 4]
        let free = Array(repeating: true, count: 36)
        let spots = StarsReasoner.units(size: 6, regions: regions)
        var found: HintStep? = nil
        for step in StarsReasoner.pairSteps(size: 6, regions: regions, free: free, spots: spots) {
            if step.english.hasPrefix("The free squares of rows 1 and 2 ") { found = step }
        }
        XCTAssertEqual(found?.cells, [12, 13, 16, 17])
        XCTAssertEqual(found?.because, [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11])
        XCTAssertEqual(found?.level, 3)
    }

    func testAMarkThatLetsAStarFollowComesFirst() {
        // Two pairs: area 0 (squares 0 and 1) and area 2 (row 2 with all but 13 and 14
        // marked). The step for area 0 comes first in the list but leads to no star; the
        // one for 13 and 14 clears 8, 9, 18 and 19, which leaves the last column one square.
        var grid = empty(5)
        for cell in [10, 11, 12, 4, 24] { grid[cell] = 1 }
        let regions = rowsWithSmallArea([0, 1])
        let step = StarsReasoner.step(size: 5, regions: regions, grid: grid, maxLevel: 2)
        XCTAssertEqual(step?.because, [13, 14])
        XCTAssertEqual(step?.cells, [8, 9, 18, 19])
    }

    /// Area 0 is the squares 0 and 1, area 1 the rest of rows 0 and 1; rows 2 to 4 are
    /// areas. Not a real puzzle (many solutions); [0, 2, 4, 1, 3] is one of them.
    private func pairPuzzle() -> StarsPuzzle {
        return StarsPuzzle(size: 5, regions: rowsWithSmallArea([0, 1]), solution: [0, 2, 4, 1, 3])
    }

    func testAWrongStarThatBreaksARuleSaysWhichRule() {
        let puzzle = pairPuzzle()
        // A right star on 0 and a wrong one on 3, in the same row.
        var grid = empty(5)
        grid[0] = 2
        grid[3] = 2
        var step = StarsReasoner.next(puzzle, stars: grid)
        XCTAssertEqual(step?.isFix, true)
        XCTAssertEqual(step?.cells, [3])
        XCTAssertEqual(step?.values, [1])
        XCTAssertEqual(step?.because, [0])
        XCTAssertEqual(step?.english, "Row 1 already has a star, so this star cannot stay.")
        XCTAssertEqual(step?.dutch, "In rij 1 staat al een ster, dus deze ster kan niet blijven.")
        grid = empty(5)
        grid[0] = 2
        grid[20] = 2
        step = StarsReasoner.next(puzzle, stars: grid)
        XCTAssertEqual(step?.cells, [20])
        XCTAssertEqual(step?.because, [0])
        XCTAssertEqual(step?.dutch, "In kolom 1 staat al een ster, dus deze ster kan niet blijven.")
        grid = empty(5)
        grid[7] = 2
        grid[13] = 2
        step = StarsReasoner.next(puzzle, stars: grid)
        XCTAssertEqual(step?.cells, [13])
        XCTAssertEqual(step?.because, [7])
        XCTAssertEqual(step?.english, "This star touches another star, and that is not allowed.")
        grid = empty(5)
        grid[7] = 2
        grid[4] = 2
        step = StarsReasoner.next(puzzle, stars: grid)
        XCTAssertEqual(step?.cells, [4])
        XCTAssertEqual(step?.because, [7])
        XCTAssertEqual(step?.dutch, "In dit gebied staat al een ster, dus deze ster kan niet blijven.")
        // Two wrong stars: the one that clashes with a right star goes first.
        grid = empty(5)
        grid[5] = 2
        grid[14] = 2
        grid[24] = 2
        step = StarsReasoner.next(puzzle, stars: grid)
        XCTAssertEqual(step?.cells, [24])
        XCTAssertEqual(step?.because, [14])
    }

    func testAWrongStarWithNothingBrokenGetsAProof() {
        let puzzle = pairPuzzle()
        // A lone star on 6 touches both squares of area 0: it has no free square left.
        var grid = empty(5)
        grid[6] = 2
        var step = StarsReasoner.next(puzzle, stars: grid)
        XCTAssertEqual(step?.isFix, true)
        XCTAssertEqual(step?.cells, [6])
        XCTAssertEqual(step?.values, [1])
        XCTAssertEqual(step?.because, [0, 1])
        XCTAssertEqual(step?.english, "A star here leaves no free square in this area, so no star belongs here.")
        XCTAssertEqual(step?.dutch, "Een ster hier laat in dit gebied geen vrij vak over, dus hier hoort geen ster.")
        // A generated puzzle: every wrong single star gets a reason, a rule or a proof, and
        // the proof's unit really is dead after reasoning on.
        let real = StarsGenerator.generate(weekday: 3, seed: "stars|2026-12-03", edition: 2)
        let n = real.size
        var proofs = 0
        var later = 0
        for cell in 0..<(n * n) {
            if real.solution[cell / n] == cell % n { continue }
            grid = empty(n)
            grid[cell] = 2
            step = StarsReasoner.next(real, stars: grid)
            XCTAssertEqual(step?.isFix, true)
            XCTAssertEqual(step?.cells, [cell])
            XCTAssertEqual(step?.values, [1])
            XCTAssertFalse(step?.because.isEmpty ?? true, "cell \(cell)")
            XCTAssertTrue((step?.english.count ?? 999) <= 140 && (step?.dutch.count ?? 999) <= 140)
            if let end = StarsReasoner.deadEnd(size: n, regions: real.regions, grid: grid) {
                proofs += 1
                if end[1] > 0 { later += 1 }
                XCTAssertEqual(step?.because, StarsReasoner.units(size: n, regions: real.regions)[end[0]])
                XCTAssertEqual(step?.english.hasPrefix("With a star here it gets stuck"), end[1] > 0)
            }
        }
        XCTAssertEqual(proofs, n * n - n)
        XCTAssertTrue(later > 0)
    }

    func testAWrongMarkGetsAProof() {
        // Columns as areas; the solution has its star of row 0 on square 0. With 1 to 4
        // marked, a mark on 0 as well leaves row 1 without a free square.
        let puzzle = StarsPuzzle(size: 5, regions: columnRegions(5), solution: [0, 2, 4, 1, 3])
        var grid = empty(5)
        for cell in 0..<5 { grid[cell] = 1 }
        var step = StarsReasoner.next(puzzle, stars: grid)
        XCTAssertEqual(step?.isFix, true)
        XCTAssertEqual(step?.cells, [0])
        XCTAssertEqual(step?.values, [0])
        XCTAssertEqual(step?.because, [0, 1, 2, 3, 4])
        XCTAssertEqual(step?.english, "Without this square row 1 has no free square left, so this mark has to go.")
        XCTAssertEqual(step?.dutch, "Zonder dit vak heeft rij 1 geen vrij vak meer, dus deze stip moet weg.")
        // A generated puzzle: a lone mark on a star square is proven wrong by reasoning on.
        let real = StarsGenerator.generate(weekday: 3, seed: "stars|2026-12-03", edition: 2)
        let n = real.size
        for row in 0..<n {
            let cell = row * n + real.solution[row]
            grid = empty(n)
            grid[cell] = 1
            step = StarsReasoner.next(real, stars: grid)
            XCTAssertEqual(step?.isFix, true)
            XCTAssertEqual(step?.cells, [cell])
            XCTAssertEqual(step?.values, [0])
            XCTAssertEqual(step?.english.hasPrefix("With this mark it gets stuck"), true)
            XCTAssertFalse(step?.because.isEmpty ?? true)
        }
    }

    func testABareStatementOnlyWhenNoReasonIsFound() {
        // Rows as areas: nothing can be reasoned out, so there is no proof either.
        let puzzle = StarsPuzzle(size: 5, regions: rowRegions(5), solution: [0, 2, 4, 1, 3])
        var grid = empty(5)
        grid[1] = 2
        let star = StarsReasoner.next(puzzle, stars: grid)
        XCTAssertEqual(star?.isFix, true)
        XCTAssertEqual(star?.cells, [1])
        XCTAssertEqual(star?.because, [Int]())
        XCTAssertEqual(star?.dutch, "Deze ster klopt niet: op dit vak hoort geen ster.")
        grid = empty(5)
        grid[0] = 1
        let mark = StarsReasoner.next(puzzle, stars: grid)
        XCTAssertEqual(mark?.cells, [0])
        XCTAssertEqual(mark?.values, [0])
        XCTAssertEqual(mark?.dutch, "Deze stip klopt niet: op dit vak kan nog een ster komen.")
    }

    func testNextIsNilOnASolvedBoard() {
        let puzzle = StarsGenerator.generate(weekday: 3, seed: "stars|2026-12-03", edition: 2)
        let n = puzzle.size
        var grid = Array(repeating: 1, count: n * n)
        for row in 0..<n { grid[row * n + puzzle.solution[row]] = 2 }
        XCTAssertNil(StarsReasoner.next(puzzle, stars: grid))
        XCTAssertNil(StarsReasoner.next(puzzle, stars: [0, 0]))
    }

    func testNextRevealsWhenReasoningRunsOut() {
        // Rows as areas has many solutions: nothing can be reasoned out, so a star of the
        // stored solution is shown at level 3.
        let puzzle = StarsPuzzle(size: 5, regions: rowRegions(5), solution: [0, 2, 4, 1, 3])
        XCTAssertNil(StarsReasoner.step(size: 5, regions: puzzle.regions, grid: empty(5), maxLevel: 3))
        XCTAssertNil(StarsReasoner.grade(size: 5, regions: puzzle.regions, maxLevel: 3))
        let step = StarsReasoner.next(puzzle, stars: empty(5))
        XCTAssertEqual(step?.cells, [0])
        XCTAssertEqual(step?.values, [2])
        XCTAssertEqual(step?.level, 3)
        XCTAssertEqual(step?.isFix, false)
    }

    func testGrade() {
        let puzzle = StarsGenerator.generate(weekday: 0, seed: "stars|2026-11-30", edition: 2)
        let grade = StarsReasoner.grade(size: 5, regions: puzzle.regions, maxLevel: 2)
        XCTAssertEqual(grade?.level, 2)
        XCTAssertEqual(grade?.hardSteps, 1)
        XCTAssertEqual(grade?.steps, 6)
        XCTAssertNil(StarsReasoner.grade(size: 5, regions: puzzle.regions, maxLevel: 1))
        XCTAssertNil(StarsReasoner.grade(size: 5, regions: [0, 1], maxLevel: 3))
    }
}

final class StarsEditionTwoTests: XCTestCase {
    private let seeds = ["stars|2026-11-27", "stars|2026-12-01", "stars|2027-03-14", "x"]

    func testEditionOneIsUnchanged() {
        for weekday in 0..<7 {
            XCTAssertEqual(StarsGenerator.generate(weekday: weekday, seed: "stars|2026-11-23", edition: 1),
                           StarsGenerator.generate(weekday: weekday, seed: "stars|2026-11-23"))
        }
        // The day before edition 2 starts still has its old puzzle; the first day has a new one.
        let first = PuzzleEdition.logicalFromDay
        for day in [first - 1, first] {
            let weekday = PuzzleCalendar.weekday(day: day)
            let seed = PuzzleKind.stars.seed(dateKey: PuzzleCalendar.dateKey(day: day))
            XCTAssertEqual(Daily.stars(day: day),
                           StarsGenerator.generate(weekday: weekday, seed: seed, edition: PuzzleEdition.of(day: day)))
        }
        XCTAssertEqual(PuzzleEdition.of(day: first - 1), 1)
        XCTAssertEqual(PuzzleEdition.of(day: first), 2)
    }

    /// Recorded from a Swift run; the same test runs in Kotlin through Skip, so both agree.
    /// The week of Monday 30 November 2026.
    func testFingerprints() {
        let monday = PuzzleCalendar.dayNumber(year: 2026, month: 11, day: 30)
        var regions = [[Int]]()
        var solutions = [[Int]]()
        regions.append([1, 0, 0, 0, 0, 1, 1, 0, 0, 2, 3, 4, 0, 0, 2, 3, 4, 2, 2, 2, 3, 4, 4, 2, 2])
        solutions.append([3, 1, 4, 0, 2])
        regions.append([0, 0, 0, 0, 0, 1, 1, 2, 2, 0, 2, 2, 2, 2, 0, 3, 4, 4, 2, 0, 3, 4, 4, 4, 4])
        solutions.append([4, 1, 3, 0, 2])
        regions.append([3, 0, 0, 1, 1, 2, 3, 3, 1, 1, 2, 2, 3, 3, 3, 3, 2, 2, 3, 3, 3, 4, 4, 2, 5, 5, 3, 4,
                        4, 2, 5, 3, 3, 4, 2, 2])
        solutions.append([1, 3, 5, 2, 4, 0])
        regions.append([1, 1, 0, 0, 0, 2, 3, 1, 2, 2, 2, 2, 3, 2, 2, 2, 4, 4, 3, 3, 3, 2, 2, 4, 5, 5, 2, 2,
                        4, 4, 5, 5, 5, 4, 4, 4])
        solutions.append([4, 1, 3, 0, 5, 2])
        regions.append([1, 1, 1, 2, 0, 0, 1, 1, 1, 2, 2, 0, 1, 2, 2, 2, 2, 2, 1, 2, 2, 2, 3, 3, 5, 4, 4, 3,
                        3, 3, 5, 5, 5, 3, 3, 3])
        solutions.append([4, 1, 3, 5, 2, 0])
        regions.append([1, 1, 2, 2, 2, 0, 0, 1, 3, 2, 2, 2, 2, 2, 3, 3, 3, 2, 4, 2, 4, 5, 5, 3, 2, 4, 4, 4,
                        5, 3, 3, 6, 4, 4, 4, 5, 5, 6, 6, 6, 4, 4, 5, 6, 6, 6, 6, 6, 4])
        solutions.append([6, 0, 5, 2, 4, 1, 3])
        regions.append([2, 2, 2, 0, 0, 0, 1, 2, 2, 2, 2, 0, 3, 1, 2, 4, 4, 3, 3, 3, 3, 4, 4, 4, 4, 3, 5, 3,
                        4, 4, 6, 6, 6, 5, 5, 4, 6, 6, 5, 5, 5, 5, 6, 6, 6, 6, 5, 5, 5])
        solutions.append([3, 6, 0, 4, 1, 5, 2])
        for weekday in 0..<7 {
            let seed = PuzzleKind.stars.seed(dateKey: PuzzleCalendar.dateKey(day: monday + weekday))
            let puzzle = StarsGenerator.generate(weekday: weekday, seed: seed, edition: 2)
            XCTAssertEqual(puzzle.regions, regions[weekday], "weekday \(weekday)")
            XCTAssertEqual(puzzle.solution, solutions[weekday], "weekday \(weekday)")
        }
    }

    func testPuzzlesAreUniqueAndFitTheWeekday() {
        for weekday in 0..<7 {
            for seed in seeds {
                let generation = StarsGenerator.logicalGeneration(weekday: weekday, seed: seed)
                let puzzle = generation.puzzle
                let label = "\(weekday) \(seed)"
                let n = puzzle.size
                XCTAssertEqual(n, StarsGenerator.sizes[weekday], label)
                XCTAssertTrue(generation.attempts < StarsGenerator.logicalAttempts, label)
                XCTAssertEqual(puzzle, StarsGenerator.generate(weekday: weekday, seed: seed, edition: 2), label)
                XCTAssertEqual(StarsSolver.countSolutions(size: n, regions: puzzle.regions, limit: 2), 1, label)
                XCTAssertEqual(StarsSolver.firstSolution(size: n, regions: puzzle.regions) ?? [Int](), puzzle.solution, label)
                XCTAssertTrue(StarsGenerator.goodShapes(size: n, regions: StarsRegions(size: n, ids: puzzle.regions)), label)
                let counts = StarsReasoner.levelCounts(size: n, regions: puzzle.regions,
                                                       maxLevel: StarsGenerator.logicalLevels[weekday],
                                                       gentle: StarsGenerator.logicalGentle[weekday]) ?? [0, 99, 99]
                let hard = counts[1] + counts[2]
                XCTAssertTrue(hard >= StarsGenerator.logicalMinHard[weekday], label)
                XCTAssertTrue(hard <= StarsGenerator.logicalMaxHard[weekday], label)
                XCTAssertTrue(counts[2] <= StarsGenerator.logicalMaxThird[weekday], label)
                XCTAssertEqual(counts[0], n, label)
            }
        }
    }

    func testFollowingTheHintsSolvesEveryWeekday() {
        for weekday in 0..<7 {
            for seed in seeds {
                let puzzle = StarsGenerator.generate(weekday: weekday, seed: seed, edition: 2)
                let label = "\(weekday) \(seed)"
                let n = puzzle.size
                var grid = Array(repeating: 0, count: n * n)
                var hard = 0
                var third = 0
                var guardCount = 0
                while let step = StarsReasoner.next(puzzle, stars: grid), guardCount < 100 {
                    XCTAssertFalse(step.isFix, label)
                    XCTAssertTrue(step.level <= StarsGenerator.logicalLevels[weekday], label)
                    XCTAssertTrue(step.english.count <= 140 && step.dutch.count <= 140, step.dutch)
                    if step.level > 1 { hard += 1 }
                    if step.level > 2 { third += 1 }
                    // Only free squares change: never one a placed star already rules out.
                    let free = StarsReasoner.freeSquares(size: n, regions: puzzle.regions, grid: grid)
                    for k in 0..<step.cells.count {
                        let cell = step.cells[k]
                        XCTAssertTrue(free[cell], label)
                        let isStar = puzzle.solution[cell / n] == cell % n
                        XCTAssertEqual(step.values[k], isStar ? 2 : 1, label)
                        grid[cell] = step.values[k]
                    }
                    guardCount += 1
                }
                XCTAssertTrue(StarsRules.isSolved(puzzle, stars: grid), label)
                XCTAssertTrue(hard <= StarsGenerator.logicalMaxHard[weekday], label)
                XCTAssertTrue(third <= StarsGenerator.logicalMaxThird[weekday], label)
            }
        }
    }

    func testHintsFromAHalfPlayedBoardStillSolve() {
        // The player placed two right stars and a right mark of their own.
        let puzzle = StarsGenerator.generate(weekday: 5, seed: "stars|2026-12-05", edition: 2)
        let n = puzzle.size
        var grid = Array(repeating: 0, count: n * n)
        grid[puzzle.solution[0]] = 2
        grid[(n - 1) * n + puzzle.solution[n - 1]] = 2
        var mark = 2 * n
        if puzzle.solution[2] == 0 { mark += 1 }
        grid[mark] = 1
        var guardCount = 0
        while let step = StarsReasoner.next(puzzle, stars: grid), guardCount < 100 {
            XCTAssertTrue(step.level <= 2)
            for k in 0..<step.cells.count { grid[step.cells[k]] = step.values[k] }
            guardCount += 1
        }
        XCTAssertTrue(StarsRules.isSolved(puzzle, stars: grid))
    }

    func testFallbacksCanBeReasonedOut() {
        for size in [5, 6, 7] {
            let puzzle = StarsGenerator.fallback(size: size)
            XCTAssertNotNil(StarsReasoner.grade(size: size, regions: puzzle.regions, maxLevel: 3), "fallback \(size)")
        }
    }

    func testGenerationTime() {
        var weekday = 0
        while weekday < 7 {
            let start = Date()
            var round = 0
            var attempts = 0
            while round < 10 {
                attempts += StarsGenerator.logicalGeneration(weekday: weekday, seed: "time|\(round)").attempts
                round += 1
            }
            let milliseconds = Int(Date().timeIntervalSince(start) * 1000.0) / 10
            print("STARS2 TIMING weekday \(weekday) size \(StarsGenerator.sizes[weekday]): \(milliseconds) ms per puzzle, \(attempts / 10) attempts")
            XCTAssertLessThan(milliseconds, 5000)
            weekday += 1
        }
    }
}
