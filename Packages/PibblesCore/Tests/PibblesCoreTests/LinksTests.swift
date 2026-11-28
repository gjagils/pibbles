import Foundation
import XCTest
@testable import PibblesCore

/// 3 × 3, one colour per row:   0 . 0
///                              1 . 1
///                              2 . 2
private let rowsPuzzle = LinksPuzzle(size: 3, ends: [0, -1, 0, 1, -1, 1, 2, -1, 2],
                                     solution: [[0, 1, 2], [3, 4, 5], [6, 7, 8]])

final class LinksRulesTests: XCTestCase {
    func testSolutionSolvesThePuzzle() {
        XCTAssertTrue(LinksRules.isSolved(rowsPuzzle, paths: rowsPuzzle.solution))
        // A path may start at either dot.
        XCTAssertTrue(LinksRules.isSolved(rowsPuzzle, paths: [[2, 1, 0], [3, 4, 5], [8, 7, 6]]))
        XCTAssertEqual(rowsPuzzle.colourCount, 3)
    }

    func testIncompleteOrWrongPathsDoNotSolve() {
        // A path that stops early.
        XCTAssertFalse(LinksRules.isSolved(rowsPuzzle, paths: [[0, 1], [3, 4, 5], [6, 7, 8]]))
        // An empty path.
        XCTAssertFalse(LinksRules.isSolved(rowsPuzzle, paths: [[0, 1, 2], [Int](), [6, 7, 8]]))
        // Too few or too many paths.
        XCTAssertFalse(LinksRules.isSolved(rowsPuzzle, paths: [[0, 1, 2], [3, 4, 5]]))
        XCTAssertFalse(LinksRules.isSolved(rowsPuzzle, paths: [[0, 1, 2], [3, 4, 5], [6, 7, 8], [Int]()]))
        // A jump between cells that are not neighbours.
        XCTAssertFalse(LinksRules.isSolved(rowsPuzzle, paths: [[0, 4, 2], [3, 1, 5], [6, 7, 8]]))
        // Overlapping paths.
        XCTAssertFalse(LinksRules.isSolved(rowsPuzzle, paths: [[0, 1, 2], [3, 4, 5], [6, 7, 4, 5, 8]]))
        // A path that ends on another colour's dot.
        XCTAssertFalse(LinksRules.isSolved(rowsPuzzle, paths: [[0, 1, 4, 3], [5, 2], [6, 7, 8]]))
        // Cells outside the grid.
        XCTAssertFalse(LinksRules.isSolved(rowsPuzzle, paths: [[0, 1, 2], [3, 4, 5], [6, 7, 8, 9]]))
    }

    func testAllCellsMustBeUsed() {
        // 0 . 0 / . . . / 1 . 1: the straight paths leave the middle row empty.
        let puzzle = LinksPuzzle(size: 3, ends: [0, -1, 0, -1, -1, -1, 1, -1, 1], solution: [[Int]]())
        XCTAssertFalse(LinksRules.isSolved(puzzle, paths: [[0, 1, 2], [6, 7, 8]]))
    }

    func testPathThatTouchesItselfDoesNotSolve() {
        // One colour, dots in the top corners: the snake 0 3 6 7 8 5 4 1 2 fills every cell,
        // but 1 lies next to 0 (and 4 next to 1 and 3): not allowed by the convention.
        let puzzle = LinksPuzzle(size: 3, ends: [0, -1, 0, -1, -1, -1, -1, -1, -1], solution: [[Int]]())
        XCTAssertFalse(LinksRules.isSolved(puzzle, paths: [[0, 3, 6, 7, 8, 5, 4, 1, 2]]))
        XCTAssertEqual(LinksSolver.countSolutions(size: 3, ends: puzzle.ends, limit: 10), 0)
    }

    func testExtendStartsOnlyOnOwnDot() {
        let empty = [[Int](), [Int](), [Int]()]
        XCTAssertEqual(LinksRules.extend(rowsPuzzle, paths: empty, colour: 0, to: 2), [[2], [Int](), [Int]()])
        XCTAssertEqual(LinksRules.extend(rowsPuzzle, paths: empty, colour: 0, to: 1), empty)
        XCTAssertEqual(LinksRules.extend(rowsPuzzle, paths: empty, colour: 0, to: 3), empty)
    }

    func testExtendAppendsNeighboursUntilComplete() {
        var paths = [[0], [Int](), [Int]()]
        paths = LinksRules.extend(rowsPuzzle, paths: paths, colour: 0, to: 1)
        XCTAssertEqual(paths[0], [0, 1])
        // Not a neighbour of the last cell.
        XCTAssertEqual(LinksRules.extend(rowsPuzzle, paths: paths, colour: 0, to: 5), paths)
        // Another colour's dot.
        let down = LinksRules.extend(rowsPuzzle, paths: paths, colour: 0, to: 4)
        XCTAssertEqual(down[0], [0, 1, 4])
        XCTAssertEqual(LinksRules.extend(rowsPuzzle, paths: down, colour: 0, to: 3), down)
        XCTAssertEqual(LinksRules.extend(rowsPuzzle, paths: down, colour: 0, to: 5), down)
        // Reaching the other dot completes the path; nothing goes past it.
        paths = LinksRules.extend(rowsPuzzle, paths: paths, colour: 0, to: 2)
        XCTAssertEqual(paths[0], [0, 1, 2])
        XCTAssertEqual(LinksRules.extend(rowsPuzzle, paths: [[0, 1, 4, 7, 8, 5, 2], [Int](), [Int]()], colour: 0, to: 1),
                       [[0, 1], [Int](), [Int]()])
    }

    func testExtendIsBlockedAfterCompletion() {
        // 0 1 2 is complete; 5 is a neighbour of 2 (and colour 1's dot), 4 is a free neighbour
        // of nothing at the end: both refused.
        let paths = [[0, 1, 2], [Int](), [Int]()]
        XCTAssertEqual(LinksRules.extend(rowsPuzzle, paths: paths, colour: 0, to: 5), paths)
        // A puzzle where the cell past the end is free: 0 . 0 / . . . / 1 . 1.
        let open = LinksPuzzle(size: 3, ends: [0, -1, 0, -1, -1, -1, 1, -1, 1], solution: [[Int]]())
        XCTAssertEqual(LinksRules.extend(open, paths: [[0, 1, 2], [Int]()], colour: 0, to: 5), [[0, 1, 2], [Int]()])
        // A path of one dot is not complete.
        XCTAssertEqual(LinksRules.extend(open, paths: [[2], [Int]()], colour: 0, to: 5), [[2, 5], [Int]()])
    }

    func testExtendCutsBackOwnPath() {
        let paths = [[0, 1, 4, 7], [Int](), [Int]()]
        XCTAssertEqual(LinksRules.extend(rowsPuzzle, paths: paths, colour: 0, to: 1), [[0, 1], [Int](), [Int]()])
        XCTAssertEqual(LinksRules.extend(rowsPuzzle, paths: paths, colour: 0, to: 0), [[0], [Int](), [Int]()])
        XCTAssertEqual(LinksRules.extend(rowsPuzzle, paths: paths, colour: 0, to: 7), paths)
    }

    func testExtendCutsTheCrossedPath() {
        let paths = [[0, 1], [3, 4, 5], [6, 7]]
        XCTAssertEqual(LinksRules.extend(rowsPuzzle, paths: paths, colour: 0, to: 4), [[0, 1, 4], [3], [6, 7]])
        // Crossing the path at its second cell from the other side.
        XCTAssertEqual(LinksRules.extend(rowsPuzzle, paths: [[0, 1, 4], [5], [6, 7, 8]], colour: 0, to: 7),
                       [[0, 1, 4, 7], [5], [6]])
    }

    func testExtendIgnoresBadInput() {
        let paths = [[0], [Int](), [Int]()]
        XCTAssertEqual(LinksRules.extend(rowsPuzzle, paths: paths, colour: 3, to: 1), paths)
        XCTAssertEqual(LinksRules.extend(rowsPuzzle, paths: paths, colour: -1, to: 1), paths)
        XCTAssertEqual(LinksRules.extend(rowsPuzzle, paths: paths, colour: 0, to: 9), paths)
        XCTAssertEqual(LinksRules.extend(rowsPuzzle, paths: paths, colour: 0, to: -1), paths)
        // Missing paths are filled in as empty ones.
        XCTAssertEqual(LinksRules.extend(rowsPuzzle, paths: [[Int]](), colour: 1, to: 3), [[Int](), [3], [Int]()])
    }

    func testStartOnDotRestartsThatColour() {
        let paths = [[0, 1], [3, 4, 5], [Int]()]
        let fromOtherDot = LinksRules.start(rowsPuzzle, paths: paths, at: 5)
        XCTAssertEqual(fromOtherDot, StartResult(colour: 1, paths: [[0, 1], [5], [Int]()]))
        let fresh = LinksRules.start(rowsPuzzle, paths: paths, at: 6)
        XCTAssertEqual(fresh?.colour, 2)
        XCTAssertEqual(fresh?.paths, [[0, 1], [3, 4, 5], [6]])
    }

    func testStartOnPathCutsBack() {
        let paths = [[0, 1, 4, 7], [3], [Int]()]
        XCTAssertEqual(LinksRules.start(rowsPuzzle, paths: paths, at: 4), StartResult(colour: 0, paths: [[0, 1, 4], [3], [Int]()]))
        XCTAssertEqual(LinksRules.start(rowsPuzzle, paths: paths, at: 7), StartResult(colour: 0, paths: paths))
    }

    func testStartElsewhereIsNil() {
        let paths = [[0, 1], [3], [Int]()]
        XCTAssertNil(LinksRules.start(rowsPuzzle, paths: paths, at: 4))
        XCTAssertNil(LinksRules.start(rowsPuzzle, paths: paths, at: 9))
        XCTAssertNil(LinksRules.start(rowsPuzzle, paths: paths, at: -1))
    }
}

/// Counts solutions by trying every colour in every cell, row by row, checking each cell's
/// number of same-coloured neighbours as soon as they are all known, and at the end that
/// every colour is one connected piece. Slow, but obviously right: the check for the solver.
private final class LinksBruteForce {
    let size: Int
    let cells: Int
    let ends: [Int]
    let colours: Int
    var colouring: [Int]
    var count = 0

    init(size: Int, ends: [Int]) {
        self.size = size
        self.cells = size * size
        self.ends = ends
        var largest = -1
        for value in ends {
            if value > largest { largest = value }
        }
        self.colours = largest + 1
        self.colouring = ends
    }

    func run() -> Int {
        place(0)
        return count
    }

    private func place(_ cell: Int) {
        if cell == cells {
            var all = 0
            var ok = true
            while all < cells && ok {
                ok = degreeFits(all)
                all += 1
            }
            if ok && connected() { count += 1 }
            return
        }
        var colour = ends[cell] >= 0 ? ends[cell] : 0
        let last = ends[cell] >= 0 ? ends[cell] : colours - 1
        while colour <= last {
            colouring[cell] = colour
            if cell < size || degreeFits(cell - size) { place(cell + 1) }
            colour += 1
        }
        colouring[cell] = ends[cell]
    }

    /// A dot has one neighbour of its colour, any other cell two.
    private func degreeFits(_ cell: Int) -> Bool {
        var same = 0
        for next in LinksGenerator.neighbourCells(size, cell) {
            if colouring[next] == colouring[cell] { same += 1 }
        }
        return same == (ends[cell] >= 0 ? 1 : 2)
    }

    /// Every colour is one piece (so no separate loops).
    private func connected() -> Bool {
        var colour = 0
        while colour < colours {
            var start = -1
            var total = 0
            var cell = 0
            while cell < cells {
                if colouring[cell] == colour {
                    total += 1
                    if start < 0 { start = cell }
                }
                cell += 1
            }
            var seen = Array(repeating: false, count: cells)
            var stack = [start]
            seen[start] = true
            var reached = 1
            while !stack.isEmpty {
                let current = stack.removeLast()
                for next in LinksGenerator.neighbourCells(size, current) {
                    if !seen[next] && colouring[next] == colour {
                        seen[next] = true
                        reached += 1
                        stack.append(next)
                    }
                }
            }
            if reached != total { return false }
            colour += 1
        }
        return true
    }
}

final class LinksSolverTests: XCTestCase {
    private func count(_ size: Int, _ ends: [Int]) -> Int {
        return LinksSolver.countSolutions(size: size, ends: ends, limit: 10)
    }

    func testUnique() {
        XCTAssertEqual(count(3, rowsPuzzle.ends), 1)
        // Neighbouring dots are joined directly: 0 . . / 2 2 . / 1 1 0 has only 0 1 2 5 8.
        XCTAssertEqual(count(3, [0, -1, -1, 2, 2, -1, 1, 1, 0]), 1)
        // A generated-looking 5 × 5.
        XCTAssertEqual(count(5, [0, 1, 2, -1, 2, -1, -1, 3, -1, 3, -1, -1, 4, 5, -1, -1, -1, -1, 4, -1, 0, -1, -1, 1, 5]), 1)
    }

    func testAmbiguous() {
        // 0 . . .     Either 0 runs along the top, down the right and back along the bottom
        // . 1 2 .     to its dot in the middle while 1 takes 4 8 to the corner, or 1 takes
        // . 0 2 .     that long way round and 0 goes down 4 8.
        // 1 . . .
        let ends = [0, -1, -1, -1, -1, 1, 2, -1, -1, 0, 2, -1, 1, -1, -1, -1]
        XCTAssertEqual(count(4, ends), 2)
        XCTAssertEqual(LinksSolver.countSolutions(size: 4, ends: ends, limit: 1), 1)
        XCTAssertEqual(LinksBruteForce(size: 4, ends: ends).run(), 2)
    }

    func testImpossible() {
        // Crossing pairs: 0 . 1 / . . . / 1 . 0.
        XCTAssertEqual(count(3, [0, -1, 1, -1, -1, -1, 1, -1, 0]), 0)
        // The middle row cannot be filled: 0 . 0 / . . . / 1 . 1.
        XCTAssertEqual(count(3, [0, -1, 0, -1, -1, -1, 1, -1, 1]), 0)
        // One colour cannot fill a 2 × 2 without touching itself.
        XCTAssertEqual(count(2, [0, -1, 0, -1]), 0)
    }

    func testMalformed() {
        XCTAssertEqual(count(3, [0, -1, 0]), 0)
        XCTAssertEqual(count(0, [Int]()), 0)
        // A colour once, three times, or a gap in the colours.
        XCTAssertEqual(count(3, [0, -1, 0, 1, -1, -1, 2, -1, 2]), 0)
        XCTAssertEqual(count(3, [0, 0, 0, 1, -1, 1, 2, -1, 2]), 0)
        XCTAssertEqual(count(3, [0, -1, 0, 2, -1, 2, 3, -1, 3]), 0)
        // A value below -1, no dots at all, a limit of 0.
        XCTAssertEqual(count(3, [0, -1, 0, 1, -2, 1, 2, -1, 2]), 0)
        XCTAssertEqual(count(2, [-1, -1, -1, -1]), 0)
        XCTAssertEqual(LinksSolver.countSolutions(size: 3, ends: rowsPuzzle.ends, limit: 0), 0)
    }

    /// The solver agrees with brute force on random small layouts: random dots (mostly
    /// impossible), and dots from random path covers with one dot moved.
    func testAgreesWithBruteForce() {
        let random = SeededRandom(seed: 2026)
        var round = 0
        var solvable = 0
        while round < 60 {
            let size = 3 + round % 2
            var ends = [Int]()
            if round % 3 == 0 {
                let colours = 2 + random.nextInt(2)
                ends = Array(repeating: -1, count: size * size)
                var placed = 0
                while placed < 2 * colours {
                    let cell = random.nextInt(size * size)
                    if ends[cell] < 0 {
                        ends[cell] = placed / 2
                        placed += 1
                    }
                }
            } else if let paths = LinksGenerator.cover(size: size, average: 3 + random.nextInt(3), random: random) {
                ends = LinksGenerator.puzzleFrom(size: size, paths: paths).ends
                if round % 3 == 2 {
                    let to = random.nextInt(size * size)
                    if ends[to] < 0 {
                        var from = 0
                        while ends[from] != 0 { from += 1 }
                        ends[from] = -1
                        ends[to] = 0
                    }
                }
            } else {
                round += 1
                continue
            }
            let expected = LinksBruteForce(size: size, ends: ends).run()
            XCTAssertEqual(LinksSolver.countSolutions(size: size, ends: ends, limit: 100), expected, "\(ends)")
            if expected > 0 { solvable += 1 }
            round += 1
        }
        XCTAssertTrue(solvable > 10)
    }
}

/// The same seed must give the same puzzle in Swift and in Skip's Kotlin; these values were
/// recorded from a Swift run and this test also runs in Kotlin. Changing the generator (cover,
/// joining, colour ranges, order of random draws) changes every puzzle: record anew.
final class LinksGeneratorTests: XCTestCase {
    private func check(_ weekday: Int, ends: [Int]) {
        let dateKey = PuzzleCalendar.dateKey(day: PuzzleCalendar.dayNumber(year: 2026, month: 11, day: 23 + weekday))
        let seed = PuzzleKind.links.seed(dateKey: dateKey)
        let puzzle = LinksGenerator.generate(weekday: weekday, seed: seed)
        XCTAssertEqual(puzzle.size, LinksGenerator.sizes[weekday], seed)
        XCTAssertEqual(puzzle.ends, ends, seed)
        assertValid(puzzle, weekday: weekday, label: seed)
    }

    func testFingerprintMonday() {
        check(0, ends: [0, 1, 2, -1, 2, -1, -1, 3, -1, 3, -1, -1, 4, 5, -1, -1, -1, -1, 4, -1, 0, -1, -1, 1,
                        5])
    }

    func testFingerprintTuesday() {
        check(1, ends: [-1, 0, -1, -1, -1, -1, 1, -1, 2, 1, -1, -1, 0, -1, 2, -1, -1, -1, -1, -1, 3, 4, -1, 4,
                        3])
    }

    func testFingerprintWednesday() {
        check(2, ends: [-1, -1, -1, -1, -1, 0, -1, 1, -1, -1, -1, -1, -1, 0, 2, -1, 3, -1, 4, -1, -1, 3, 5, -1,
                        -1, 2, 5, -1, -1, 1, -1, -1, -1, -1, -1, 4])
    }

    func testFingerprintThursday() {
        check(3, ends: [-1, 0, -1, -1, -1, -1, -1, 1, -1, 2, -1, -1, -1, -1, -1, 3, -1, -1, -1, -1, 1, 2, -1, -1,
                        -1, 0, 4, -1, -1, 3, 5, -1, -1, 5, -1, 4])
    }

    func testFingerprintFriday() {
        check(4, ends: [-1, 0, 1, -1, -1, 2, -1, -1, -1, 3, -1, -1, -1, 3, -1, -1, -1, -1, -1, -1, 1, 4, -1, -1,
                        4, -1, -1, 0, -1, -1, -1, -1, -1, -1, -1, 2])
    }

    func testFingerprintSaturday() {
        check(5, ends: [-1, -1, -1, 0, -1, 1, -1, -1, 2, -1, -1, -1, 0, -1, 3, -1, -1, -1, 4, -1, -1, 5, -1, -1,
                        -1, -1, -1, -1, 6, -1, -1, 6, -1, -1, -1, -1, 5, 2, -1, 3, 4, -1, -1, -1, -1, -1, 1, -1,
                        -1])
    }

    func testFingerprintSunday() {
        check(6, ends: [0, -1, -1, -1, 0, -1, 1, 2, -1, -1, 1, -1, -1, 2, -1, 3, -1, -1, -1, -1, -1, -1, -1, -1,
                        -1, -1, -1, -1, -1, -1, 4, -1, -1, -1, -1, -1, -1, -1, -1, 5, -1, -1, -1, -1, -1, 3, 4, -1,
                        5])
    }

    func testSizesRunFromMondayToSunday() {
        XCTAssertEqual(LinksGenerator.sizes, [5, 5, 6, 6, 6, 7, 7])
    }

    func testSameSeedGivesTheSamePuzzle() {
        XCTAssertEqual(LinksGenerator.generate(weekday: 3, seed: "abc"), LinksGenerator.generate(weekday: 3, seed: "abc"))
        XCTAssertNotEqual(LinksGenerator.generate(weekday: 3, seed: "abc"), LinksGenerator.generate(weekday: 3, seed: "abd"))
    }

    func testWeekdayOutsideTheWeekIsClamped() {
        XCTAssertEqual(LinksGenerator.generate(weekday: -2, seed: "x").size, 5)
        XCTAssertEqual(LinksGenerator.generate(weekday: 11, seed: "x").size, 7)
    }

    func testFallbackIsUnique() {
        for size in [5, 6, 7, 8] {
            let puzzle = LinksGenerator.fallback(size: size)
            XCTAssertTrue(LinksRules.isSolved(puzzle, paths: puzzle.solution))
            XCTAssertEqual(LinksSolver.countSolutions(size: size, ends: puzzle.ends, limit: 2), 1)
        }
    }

    private func assertValid(_ puzzle: LinksPuzzle, weekday: Int, label: String) {
        let size = puzzle.size
        XCTAssertEqual(puzzle.ends.count, size * size, label)
        let colours = puzzle.colourCount
        XCTAssertTrue(colours >= LinksGenerator.minColours[weekday] && colours <= LinksGenerator.maxColours[weekday], label)
        XCTAssertEqual(puzzle.solution.count, colours, label)
        var dots = Array(repeating: 0, count: colours)
        for value in puzzle.ends {
            XCTAssertTrue(value >= -1 && value < colours, label)
            if value >= 0 { dots[value] += 1 }
        }
        for n in dots {
            XCTAssertEqual(n, 2, label)
        }
        var colour = 0
        while colour < colours {
            let path = puzzle.solution[colour]
            XCTAssertTrue(path.count >= 3, label)
            // From the first dot (lower cell index) to the other.
            XCTAssertTrue(path[0] < path[path.count - 1], label)
            XCTAssertTrue(LinksGenerator.isInduced(size, path), label)
            colour += 1
        }
        // Colours are numbered by their first dot.
        colour = 1
        while colour < colours {
            XCTAssertTrue(puzzle.solution[colour - 1][0] < puzzle.solution[colour][0], label)
            colour += 1
        }
        XCTAssertTrue(LinksRules.isSolved(puzzle, paths: puzzle.solution), label)
        XCTAssertEqual(LinksSolver.countSolutions(size: size, ends: puzzle.ends, limit: 2), 1, label)
        XCTAssertNotEqual(puzzle, LinksGenerator.fallback(size: size), label)
    }

    func testGeneratedPuzzlesAreValidAndUnique() {
        for weekday in 0..<7 {
            for seed in ["links|2026-01-05", "links|2027-03-14", "a"] {
                let puzzle = LinksGenerator.generate(weekday: weekday, seed: seed)
                XCTAssertEqual(puzzle.size, LinksGenerator.sizes[weekday])
                assertValid(puzzle, weekday: weekday, label: "\(weekday) \(seed)")
            }
        }
    }

    func testGenerationTime() {
        var weekday = 0
        while weekday < 7 {
            let start = Date()
            var round = 0
            while round < 5 {
                _ = LinksGenerator.generate(weekday: weekday, seed: "time|\(round)")
                round += 1
            }
            let milliseconds = Int(Date().timeIntervalSince(start) * 1000.0) / 5
            print("LINKS TIMING weekday \(weekday) size \(LinksGenerator.sizes[weekday]): \(milliseconds) ms per puzzle")
            XCTAssertLessThan(milliseconds, 5000)
            weekday += 1
        }
    }

    func testJSONRoundTripWithExactKeys() throws {
        let data = try JSONEncoder().encode(rowsPuzzle)
        let decoded = try JSONDecoder().decode(LinksPuzzle.self, from: data)
        XCTAssertEqual(decoded, rowsPuzzle)

        let json = "{\"size\":3,\"ends\":[0,-1,0,1,-1,1,2,-1,2],\"solution\":[[0,1,2],[3,4,5],[6,7,8]]}"
        let parsed = try JSONDecoder().decode(LinksPuzzle.self, from: json.data(using: String.Encoding.utf8)!)
        XCTAssertEqual(parsed, rowsPuzzle)

        let text = String(data: data, encoding: String.Encoding.utf8) ?? ""
        for key in ["\"size\"", "\"ends\"", "\"solution\""] {
            XCTAssertTrue(text.contains(key), key)
        }
        XCTAssertFalse(text.contains("colourCount"))
    }
}

final class LinksReasonerTests: XCTestCase {
    private func emptyLines(_ puzzle: LinksPuzzle) -> [[Int]] {
        var lines = [[Int]]()
        for _ in puzzle.solution { lines.append([Int]()) }
        return lines
    }

    /// Follows `next` from the given lines to the end; returns the steps taken.
    private func follow(_ puzzle: LinksPuzzle, from start: [[Int]], label: String) -> [HintStep] {
        var lines = start
        var steps = [HintStep]()
        while steps.count < 200 {
            guard let step = LinksReasoner.next(puzzle, lines: lines) else { break }
            steps.append(step)
            lines = LinksReasoner.apply(step, to: lines)
        }
        XCTAssertTrue(LinksRules.isSolved(puzzle, paths: lines), label)
        return steps
    }

    func testJoinsALineEndNextToItsDot() {
        guard let step = LinksReasoner.next(rowsPuzzle, lines: [[0, 1], [Int](), [Int]()]) else {
            XCTFail("no step")
            return
        }
        XCTAssertEqual(step.values, [0, 2])
        XCTAssertEqual(step.cells, [2])
        XCTAssertEqual(step.level, 1)
        XCTAssertFalse(step.isFix)
        XCTAssertTrue(step.english.contains("next to its own dot"))
        XCTAssertEqual(LinksReasoner.apply(step, to: [[0, 1], [Int](), [Int]()]), [[0, 1, 2], [Int](), [Int]()])
        // A line drawn from the other dot grows at its own end.
        let other = LinksReasoner.next(rowsPuzzle, lines: [[2, 1], [Int](), [Int]()])
        XCTAssertEqual(other?.values, [0, 2])
        XCTAssertEqual(other?.cells, [0])
    }

    func testJoinsDotsThatAreNeighbours() {
        let puzzle = LinksPuzzle(size: 2, ends: [0, 0, 1, 1], solution: [[0, 1], [2, 3]])
        let step = LinksReasoner.next(puzzle, lines: [[Int](), [Int]()])
        XCTAssertEqual(step?.values, [0, 0])
        XCTAssertEqual(step?.cells, [0, 1])
        XCTAssertEqual(step?.level, 1)
        XCTAssertTrue(step?.dutch.contains("naast elkaar") ?? false)
    }

    func testOneWayRunsOnWhileThereIsOneWay() {
        // The dot at 0 has the square 1 only (3 is another dot); from 1 the line meets its dot.
        let step = LinksReasoner.next(rowsPuzzle, lines: [[Int](), [Int](), [Int]()])
        XCTAssertEqual(step?.values, [0, 0])
        XCTAssertEqual(step?.cells, [0, 1, 2])
        XCTAssertEqual(step?.because, [0])
        XCTAssertEqual(step?.level, 1)
        XCTAssertEqual(step?.dutch, "Vanaf deze stip kan de lijn maar één kant op.")
        // A line that only holds its dot counts as not started.
        XCTAssertEqual(LinksReasoner.next(rowsPuzzle, lines: [[2], [Int](), [Int]()])?.cells, [0, 1, 2])
    }

    func testOneWayBecauseALineNeverRunsAlongsideItself() {
        // 0 0 0      The line 0-1-2-5 could go to 4 or 8, but 4 lies next to 1.
        // . . 0
        // 0 . .
        let ends = [0, -1, -1, -1, -1, -1, 0, -1, -1]
        guard let board = LinksReasoner.board(size: 3, ends: ends, lines: [[0, 1, 2, 5]]) else {
            XCTFail("no board")
            return
        }
        let nb = LinksReasoner.table(3)
        let raw = LinksReasoner.easy(nb, 3, board)
        XCTAssertEqual(raw, [2, 0, 5, 8, 7, 6])
        let step = LinksReasoner.describe(nb, 3, board, raw)
        XCTAssertEqual(step.cells, [8, 7, 6])
        XCTAssertEqual(step.level, 1)
        XCTAssertTrue(step.english.contains("never runs alongside itself"))
    }

    func testPassageThroughACorner() {
        // . 0 . .     The corner 0 has two neighbours: the dot at 1 and the square 4.
        // . . . .
        // . . . .
        // . . 0 .
        var ends = Array(repeating: -1, count: 16)
        ends[1] = 0
        ends[14] = 0
        guard let board = LinksReasoner.board(size: 4, ends: ends, lines: [[Int]()]) else {
            XCTFail("no board")
            return
        }
        let nb = LinksReasoner.table(4)
        let raw = LinksReasoner.easy(nb, 4, board)
        XCTAssertEqual(raw, [3, 0, 1, 0])
        let step = LinksReasoner.describe(nb, 4, board, raw)
        XCTAssertEqual(step.cells, [0])
        XCTAssertEqual(step.because, [0])
        XCTAssertEqual(step.level, 1)
        XCTAssertTrue(step.dutch.contains("hoekvak"))
    }

    func testPassageThroughASquareWithTwoOpenNeighbours() {
        // 1 1 . .     Square 4 has the finished line above it: left are the dot at 5 and
        // . 0 . .     the square 8, so the line from 5 enters it.
        // . . . .
        // . . . 0
        var ends = Array(repeating: -1, count: 16)
        ends[0] = 1
        ends[1] = 1
        ends[5] = 0
        ends[15] = 0
        guard let board = LinksReasoner.board(size: 4, ends: ends, lines: [[Int](), [0, 1]]) else {
            XCTFail("no board")
            return
        }
        let nb = LinksReasoner.table(4)
        let raw = LinksReasoner.easy(nb, 4, board)
        XCTAssertEqual(raw, [3, 0, 5, 4])
        let step = LinksReasoner.describe(nb, 4, board, raw)
        XCTAssertEqual(step.because, [4])
        XCTAssertTrue(step.english.contains("two open neighbours"))
    }

    func testLookAheadSquareClosedIn() {
        // 0 0 .     The line 0-1 can go right or down. Down leaves the corner 2 with one
        // . . .     open neighbour.
        // . . 0
        let ends = [0, -1, -1, -1, -1, -1, -1, -1, 0]
        guard let board = LinksReasoner.board(size: 3, ends: ends, lines: [[0, 1]]) else {
            XCTFail("no board")
            return
        }
        let nb = LinksReasoner.table(3)
        XCTAssertEqual(LinksReasoner.tried(nb, 3, board, 0, 1, 4, false), [1, 2])
        XCTAssertEqual(LinksReasoner.tried(nb, 3, board, 0, 1, 2, false), [Int]())
        guard let step = LinksReasoner.look(nb, 3, board, 2) else {
            XCTFail("no step")
            return
        }
        XCTAssertEqual(step.values, [0, 1])
        XCTAssertEqual(step.cells, [2])
        XCTAssertEqual(step.because, [2])
        XCTAssertEqual(step.level, 2)
        XCTAssertEqual(step.english, "If this line goes down, this square gets closed in. So it goes right.")
        XCTAssertEqual(step.dutch, "Gaat deze lijn omlaag, dan raakt dit vak ingesloten. Dus gaat hij naar rechts.")
    }

    func testLookAheadPocketNoLineCanFill() {
        // 0 . 0     From the dot at 0: right joins the other dot at once and leaves the
        // . . .     rest of the board to no line.
        // . . .
        let ends = [0, -1, 0, -1, -1, -1, -1, -1, -1]
        guard let board = LinksReasoner.board(size: 3, ends: ends, lines: [[Int]()]) else {
            XCTFail("no board")
            return
        }
        let nb = LinksReasoner.table(3)
        XCTAssertEqual(LinksReasoner.tried(nb, 3, board, 0, 0, 1, false), [4, 3, 4, 5, 6, 7, 8])
        guard let step = LinksReasoner.look(nb, 3, board, 2) else {
            XCTFail("no step")
            return
        }
        XCTAssertEqual(step.values, [0, 0])
        XCTAssertEqual(step.cells, [3])
        XCTAssertEqual(step.because, [3, 4, 5, 6, 7, 8])
        XCTAssertEqual(step.level, 2)
        XCTAssertEqual(step.english, "If this line goes right, these squares are cut off and no line can fill them. So it goes down.")
    }

    func testProblemsSeenAtAGlance() {
        let nb = LinksReasoner.table(3)
        // 0 . 1     Nothing wrong: the dots of 1 are neighbours and join each other.
        // . . 1
        // . . 0
        let fine = LinksReasoner.board(size: 3, ends: [0, -1, 1, -1, -1, 1, -1, -1, 0], lines: [[Int](), [Int]()])
        XCTAssertEqual(LinksReasoner.problem(nb, fine ?? [Int](), 9), [Int]())
        // 1 0 2     The dot of 1 in the corner has no way out behind the line 1-4-3.
        // 0 0 .
        // 2 . 1
        let stuck = LinksReasoner.board(size: 3, ends: [1, 0, 2, 0, -1, -1, 2, -1, 1], lines: [[1, 4, 3], [Int](), [Int]()])
        XCTAssertEqual(LinksReasoner.problem(nb, stuck ?? [Int](), 9), [2, 0])
        // 1 0 1 .     The line down the second column cuts the two dots of 1 off from
        // . 0 . .     each other.
        // . 0 . .
        // 2 0 2 .
        var ends = Array(repeating: -1, count: 16)
        ends[0] = 1
        ends[2] = 1
        ends[12] = 2
        ends[14] = 2
        ends[1] = 0
        ends[13] = 0
        let cut = LinksReasoner.board(size: 4, ends: ends, lines: [[1, 5, 9, 13], [Int](), [Int]()])
        XCTAssertEqual(LinksReasoner.problem(LinksReasoner.table(4), cut ?? [Int](), 16), [3, 0, 2])
    }

    func testRepairsALineThatLeavesTheSolution() {
        // The line 0-1 lies next to its dot at 2 and went down instead.
        let lines = [[0, 1, 4], [Int](), [Int]()]
        guard let step = LinksReasoner.next(rowsPuzzle, lines: lines) else {
            XCTFail("no step")
            return
        }
        XCTAssertTrue(step.isFix)
        XCTAssertEqual(step.values, [0, 1])
        XCTAssertEqual(step.cells, [1])
        XCTAssertEqual(step.because, [2])
        XCTAssertTrue(step.dutch.contains("naast zijn eigen stip"))
        XCTAssertEqual(LinksReasoner.apply(step, to: lines), [[0, 1], [Int](), [Int]()])
        // Nothing to reason from (a line over another colour's dot): the bare statement, back
        // to the dot.
        let early = [[Int](), [5, 2], [Int]()]
        let second = LinksReasoner.next(rowsPuzzle, lines: early)
        XCTAssertEqual(second?.isFix, true)
        XCTAssertEqual(second?.values, [1, 0])
        XCTAssertEqual(second?.because, [2])
        if let second {
            XCTAssertEqual(LinksReasoner.apply(second, to: early), [[Int](), [5], [Int]()])
        }
        // A right line from the second dot is left alone.
        XCTAssertEqual(LinksReasoner.next(rowsPuzzle, lines: [[2, 1, 0], [5, 4], [Int]()])?.isFix, false)
        // Nothing to do on a solved board.
        XCTAssertNil(LinksReasoner.next(rowsPuzzle, lines: [[2, 1, 0], [3, 4, 5], [8, 7, 6]]))
    }

    private func has(_ list: [Int], _ cell: Int) -> Bool {
        for value in list {
            if value == cell { return true }
        }
        return false
    }

    /// 4 × 4, one colour per row.
    private func rows4() -> LinksPuzzle {
        var ends = Array(repeating: -1, count: 16)
        var solution = [[Int]]()
        for row in 0..<4 {
            ends[row * 4] = row
            ends[row * 4 + 3] = row
            solution.append([row * 4, row * 4 + 1, row * 4 + 2, row * 4 + 3])
        }
        return LinksPuzzle(size: 4, ends: ends, solution: solution)
    }

    func testRepairSaysWhyTheWrongTurnFails() {
        let puzzle = rows4()
        // 0 0 . 0     The line of the top row turns down: the dot at 4 is walled in.
        // 1 0 . 1
        let lines = [[0, 1, 5], [Int](), [Int](), [Int]()]
        guard let step = LinksReasoner.next(puzzle, lines: lines) else {
            XCTFail("no step")
            return
        }
        XCTAssertTrue(step.isFix)
        XCTAssertEqual(step.values, [0, 1])
        XCTAssertEqual(step.cells, [1])
        XCTAssertEqual(step.because, [4])
        XCTAssertEqual(step.english, "If this line goes down here, this line end has no way out. So it is cut back.")
        XCTAssertEqual(step.dutch, "Gaat deze lijn hier omlaag, dan kan dit uiteinde geen kant meer op. Daarom is hij ingekort.")
        XCTAssertEqual(LinksReasoner.apply(step, to: lines), [[0, 1], [Int](), [Int](), [Int]()])
        // The wrong turn itself shows nothing yet, the line as drawn does: 9 . . 8 → the
        // line 4-5-9-13 leaves the dots of the third row apart.
        let later = [[Int](), [4, 5, 9, 13], [Int](), [Int]()]
        guard let whole = LinksReasoner.next(puzzle, lines: later) else {
            XCTFail("no step")
            return
        }
        XCTAssertTrue(whole.isFix)
        XCTAssertEqual(whole.values, [1, 1])
        XCTAssertFalse(whole.because.isEmpty)
        XCTAssertFalse(whole.english.contains("does not lead to its dot"), whole.english)
    }

    /// Every wrong turn from a right piece of line is repaired, nearly always with a reason
    /// and the squares that show it.
    func testRepairsOnGeneratedPuzzlesAreExplained() {
        var turns = 0
        var explained = 0
        for weekday in [1, 3, 6] {
            let puzzle = LinksGenerator.generate(weekday: weekday, seed: "links|repair", edition: 2)
            let size = puzzle.size
            let nb = LinksReasoner.table(size)
            var colour = 0
            while colour < puzzle.solution.count {
                let wanted = puzzle.solution[colour]
                var length = 1
                while length < wanted.count {
                    var d = 0
                    while d < 4 {
                        let wrong = nb[wanted[length - 1] * 4 + d]
                        d += 1
                        var free = wrong >= 0 && puzzle.ends[max(wrong, 0)] < 0
                        // Other lines are finished on every second try.
                        var lines = [[Int]]()
                        var other = 0
                        while other < puzzle.solution.count {
                            if other == colour {
                                var line = [Int]()
                                for index in 0..<length { line.append(wanted[index]) }
                                line.append(wrong)
                                lines.append(line)
                            } else if (length + d) % 2 == 0 && !has(puzzle.solution[other], wrong) {
                                lines.append(puzzle.solution[other])
                            } else {
                                lines.append([Int]())
                            }
                            other += 1
                        }
                        if has(wanted, wrong) { free = false }
                        if !free { continue }
                        turns += 1
                        guard let step = LinksReasoner.next(puzzle, lines: lines) else {
                            XCTFail("no step")
                            continue
                        }
                        XCTAssertTrue(step.isFix)
                        XCTAssertEqual(step.values, [colour, length - 1])
                        XCTAssertEqual(LinksReasoner.apply(step, to: lines)[colour].count, length)
                        XCTAssertTrue(step.english.count <= 140 && step.dutch.count <= 140, step.dutch)
                        XCTAssertFalse(step.because.isEmpty)
                        if !step.english.contains("does not lead to its dot") { explained += 1 }
                    }
                    length += 1
                }
                colour += 1
            }
        }
        print("LINKS REPAIRS explained \(explained) of \(turns)")
        XCTAssertTrue(turns > 50)
        XCTAssertTrue(explained * 10 >= turns * 8)
    }

    func testApplyCutsAnotherLineOnTheNewSquares() {
        let step = HintStep(cells: [1, 2], values: [0, 1], because: [Int](), english: "", dutch: "", level: 1)
        XCTAssertEqual(LinksReasoner.apply(step, to: [[0, 3], [5, 4, 1], [Int]()]), [[0, 1, 2], [5, 4], [Int]()])
    }

    func testGrade() {
        let grade = LinksReasoner.grade(size: 3, ends: rowsPuzzle.ends, maxLevel: 1)
        XCTAssertEqual(grade?.level, 1)
        XCTAssertEqual(grade?.steps, 3)
        XCTAssertEqual(grade?.hardSteps, 0)
        // Malformed dots.
        XCTAssertNil(LinksReasoner.grade(size: 3, ends: [0, -1, -1, -1, -1, -1, -1, -1, -1], maxLevel: 3))
    }

    /// Unique, level 3: the reasoner needs the moves that follow a try.
    func testLevelThreeFollowsTheForcedMoves() {
        let ends = [0, 1, -1, -1, 1, -1, -1, -1, -1, -1, 2, -1, -1, -1, -1, -1, 3, 2, -1, 0, -1, -1, -1, -1, 3]
        let puzzle = LinksPuzzle(size: 5, ends: ends,
                                 solution: [[0, 5, 6, 7, 8, 9, 14, 19], [1, 2, 3, 4], [10, 15, 20, 21, 22, 17],
                                            [16, 11, 12, 13, 18, 23, 24]])
        XCTAssertEqual(LinksSolver.countSolutions(size: 5, ends: ends, limit: 2), 1)
        XCTAssertNil(LinksReasoner.grade(size: 5, ends: ends, maxLevel: 2))
        XCTAssertEqual(LinksReasoner.grade(size: 5, ends: ends, maxLevel: 3)?.level, 3)
        var followed = 0
        for step in follow(puzzle, from: emptyLines(puzzle), label: "level 3") {
            XCTAssertFalse(step.isFix)
            if step.level == 3 {
                followed += 1
                XCTAssertTrue(step.english.contains("moves that must follow"), step.english)
            }
        }
        XCTAssertTrue(followed > 0)
    }

    /// Unique, but beyond the reasoner: the last resort gives the solution's next square.
    func testLastResortNeverLeavesAnUnfinishedBoardWithoutAStep() {
        let ends = [-1, -1, -1, -1, 0, -1, 1, -1, -1, -1, -1, -1, 0, 2, -1, -1, -1, -1, -1, -1, 2, 1, -1, -1, -1]
        let puzzle = LinksPuzzle(size: 5, ends: ends,
                                 solution: [[4, 3, 2, 1, 0, 5, 10, 11, 12], [6, 7, 8, 9, 14, 19, 24, 23, 22, 21],
                                            [13, 18, 17, 16, 15, 20]])
        XCTAssertEqual(LinksSolver.countSolutions(size: 5, ends: ends, limit: 2), 1)
        XCTAssertNil(LinksReasoner.grade(size: 5, ends: ends, maxLevel: 3))
        var resorts = 0
        for step in follow(puzzle, from: emptyLines(puzzle), label: "last resort") {
            XCTAssertFalse(step.isFix)
            if step.english.contains("With the rest of the board") {
                resorts += 1
                XCTAssertEqual(step.level, 3)
            }
        }
        XCTAssertTrue(resorts > 0)
        // Also from lines the player drew from the other dots.
        for step in follow(puzzle, from: [[12, 11], [21, 22, 23], [20, 15]], label: "other dots") {
            XCTAssertFalse(step.isFix)
        }
    }

    /// Every step the reasoner takes on any puzzle is forced: when it solves a random cover,
    /// that is the cover, and the solver finds no second solution.
    func testReasonerIsSound() {
        let random = SeededRandom(seed: StringHash.fnv1a("links-sound"))
        var solved = 0
        var round = 0
        while round < 120 {
            round += 1
            let size = 5 + round % 2
            guard let paths = LinksGenerator.cover(size: size, average: 6, random: random) else { continue }
            let puzzle = LinksGenerator.puzzleFrom(size: size, paths: paths)
            let result = LinksReasoner.solve(size: size, ends: puzzle.ends, maxLevel: 3, maxHard: size * size)
            if result.isEmpty { continue }
            solved += 1
            var owner = Array(repeating: -1, count: size * size)
            var colour = 0
            while colour < puzzle.solution.count {
                for cell in puzzle.solution[colour] { owner[cell] = colour }
                colour += 1
            }
            var index = 0
            while index < owner.count {
                XCTAssertEqual(result[3 + index], owner[index], "\(puzzle.ends)")
                index += 1
            }
            XCTAssertEqual(LinksSolver.countSolutions(size: size, ends: puzzle.ends, limit: 2), 1, "\(puzzle.ends)")
        }
        XCTAssertTrue(solved > 20)
    }
}

/// Edition 2: puzzles that can be reasoned out within the weekday's limits.
final class LinksLogicalGeneratorTests: XCTestCase {
    func testOlderEditionIsUnchanged() {
        for weekday in [0, 3, 6] {
            XCTAssertEqual(LinksGenerator.generate(weekday: weekday, seed: "links|2026-11-25", edition: 1),
                           LinksGenerator.generate(weekday: weekday, seed: "links|2026-11-25"))
        }
    }

    func testDailyTakesTheEditionOfTheDay() {
        let first = PuzzleEdition.logicalFromDay
        for day in [first - 1, first, first + 3] {
            let seed = PuzzleKind.links.seed(dateKey: PuzzleCalendar.dateKey(day: day))
            let weekday = PuzzleCalendar.weekday(day: day)
            XCTAssertEqual(Daily.links(day: day),
                           LinksGenerator.generate(weekday: weekday, seed: seed, edition: PuzzleEdition.of(day: day)))
        }
        XCTAssertEqual(PuzzleEdition.of(day: first - 1), 1)
        XCTAssertEqual(PuzzleEdition.of(day: first), 2)
    }

    /// Following `next` from the bare dots solves every weekday's puzzle, with steps within
    /// the weekday's level and number of harder steps; the solver confirms one solution.
    func testEveryWeekdayIsReasonedOutWithinItsLimits() {
        for weekday in 0..<7 {
            for seed in ["links|2026-11-30", "links|2027-03-14", "a", "b"] {
                let label = "\(weekday) \(seed)"
                let puzzle = LinksGenerator.generate(weekday: weekday, seed: seed, edition: 2)
                let size = LinksGenerator.sizes[weekday]
                XCTAssertEqual(puzzle.size, size, label)
                XCTAssertNotEqual(puzzle, LinksGenerator.fallback(size: size), label)
                let colours = puzzle.colourCount
                XCTAssertTrue(colours >= LinksGenerator.logicalMinColours[weekday], label)
                XCTAssertTrue(colours <= LinksGenerator.logicalMaxColours[weekday] && colours <= 8, label)
                XCTAssertTrue(LinksRules.isSolved(puzzle, paths: puzzle.solution), label)
                XCTAssertEqual(LinksSolver.countSolutions(size: size, ends: puzzle.ends, limit: 2), 1, label)

                var lines = [[Int]]()
                for _ in puzzle.solution { lines.append([Int]()) }
                var steps = 0
                var hard = 0
                while steps < 200 {
                    guard let step = LinksReasoner.next(puzzle, lines: lines) else { break }
                    XCTAssertFalse(step.isFix, label)
                    XCTAssertTrue(step.level <= LinksGenerator.logicalLevels[weekday], label)
                    XCTAssertTrue(step.english.count <= 140 && step.dutch.count <= 140, step.english)
                    if step.level > 1 { hard += 1 }
                    lines = LinksReasoner.apply(step, to: lines)
                    steps += 1
                }
                XCTAssertTrue(LinksRules.isSolved(puzzle, paths: lines), label)
                XCTAssertTrue(hard >= LinksGenerator.logicalMinHard[weekday], label)
                XCTAssertTrue(hard <= LinksGenerator.logicalMaxHard[weekday], label)
                let grade = LinksReasoner.grade(size: size, ends: puzzle.ends, maxLevel: 2)
                XCTAssertEqual(grade?.steps, steps, label)
                XCTAssertEqual(grade?.hardSteps, hard, label)
            }
        }
    }

    func testSameSeedGivesTheSamePuzzle() {
        XCTAssertEqual(LinksGenerator.generate(weekday: 4, seed: "abc", edition: 2),
                       LinksGenerator.generate(weekday: 4, seed: "abc", edition: 2))
        XCTAssertNotEqual(LinksGenerator.generate(weekday: 4, seed: "abc", edition: 2),
                          LinksGenerator.generate(weekday: 4, seed: "abd", edition: 2))
        XCTAssertEqual(LinksGenerator.generate(weekday: 9, seed: "x", edition: 2).size, 7)
    }

    /// Recorded from a Swift run; the same test runs in Kotlin through Skip. Monday 30
    /// November … Sunday 6 December 2026. Changing the generator, the reasoner's techniques
    /// or their order changes these puzzles: record anew.
    func testFingerprintPerWeekday() {
        let expected: [[Int]] = [
            [-1, 0, -1, -1, -1, -1, 1, -1, 2, 1, -1, -1, 0, -1, 2, 3, -1, -1, -1, -1, 4, -1, -1, 4, 3],
            [-1, -1, -1, 0, 1, 0, -1, -1, -1, -1, 2, 1, 3, -1, -1, -1, -1, -1, 4, -1, 2, 4, 3, -1, -1],
            [0, 1, -1, 2, 3, -1, -1, -1, 1, -1, 4, -1, 5, -1, -1, 2, -1, 3, -1, 6, 0, 6, -1, -1, -1, -1, -1, -1, 7, -1, -1, 5, 7, -1, -1, 4],
            [-1, -1, -1, -1, 0, -1, -1, 1, -1, 2, 3, -1, -1, -1, -1, 1, -1, -1, 4, -1, -1, 5, -1, 0, -1, 2, -1, 3, -1, 5, -1, 4, -1, -1, -1, -1],
            [0, -1, -1, -1, -1, 1, 2, -1, -1, -1, -1, -1, -1, -1, -1, 3, 4, 3, -1, 0, -1, -1, -1, 5, -1, 1, -1, -1, 5, -1, -1, -1, 2, -1, -1, 4],
            [-1, -1, -1, -1, -1, -1, -1, -1, -1, 0, 1, -1, 2, -1, -1, -1, 3, -1, -1, -1, -1, -1, -1, -1, 4, -1, -1, 4, -1, -1, 3, 0, 2, -1, 5, 1, -1, -1, -1, 5, -1, 6, 6, -1, -1, -1, -1, -1, -1],
            [-1, -1, 0, 1, -1, 2, -1, -1, -1, -1, 3, -1, -1, -1, -1, -1, -1, 4, 5, 1, -1, -1, -1, -1, 6, -1, 5, -1, -1, 3, -1, -1, 6, 7, -1, -1, 4, -1, 7, -1, -1, -1, -1, 0, 2, -1, -1, -1, -1]
        ]
        let monday = PuzzleCalendar.dayNumber(year: 2026, month: 11, day: 30)
        for weekday in 0..<7 {
            let seed = PuzzleKind.links.seed(dateKey: PuzzleCalendar.dateKey(day: monday + weekday))
            XCTAssertEqual(LinksGenerator.generate(weekday: weekday, seed: seed, edition: 2).ends, expected[weekday], "weekday \(weekday)")
        }
    }

    func testGenerationTime() {
        var weekday = 0
        while weekday < 7 {
            let start = Date()
            var round = 0
            while round < 20 {
                _ = LinksGenerator.generate(weekday: weekday, seed: "time|\(round)", edition: 2)
                round += 1
            }
            let microseconds = Int(Date().timeIntervalSince(start) * 1000000.0) / 20
            print("LINKS2 TIMING weekday \(weekday) size \(LinksGenerator.sizes[weekday]): \(microseconds) us per puzzle")
            XCTAssertLessThan(microseconds, 5000000)
            weekday += 1
        }
    }
}
