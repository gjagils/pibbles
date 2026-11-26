import Foundation
import XCTest
@testable import PibblesCore

final class SumsRulesTests: XCTestCase {
    /// 1 2 3 4
    /// 2 1 4 3
    /// 3 4 1 2
    /// 4 3 2 1
    /// Cages: {0,1}=3, {2,3}=7, {4,8,12}=9, {5,9}=5, {6,7,11}=9, {10,13,14}=6, {15}=1.
    private let solution = [1, 2, 3, 4, 2, 1, 4, 3, 3, 4, 1, 2, 4, 3, 2, 1]
    private let cages = [0, 0, 1, 1, 2, 3, 4, 4, 2, 3, 5, 4, 2, 5, 5, 6]
    private let sums = [3, 7, 9, 5, 9, 6, 1]

    private func puzzle() -> SumsPuzzle {
        return SumsPuzzle(size: 4, cages: cages, sums: sums, solution: solution)
    }

    private func empty() -> [Int] {
        return [Int](repeating: 0, count: 16)
    }

    func testSolvedGrid() {
        XCTAssertTrue(SumsRules.isSolved(puzzle(), values: solution))
        XCTAssertEqual(SumsRules.conflicts(puzzle(), values: solution), [Int]())
    }

    func testEmptyCellIsNotSolved() {
        var values = solution
        values[6] = 0
        XCTAssertFalse(SumsRules.isSolved(puzzle(), values: values))
        XCTAssertEqual(SumsRules.conflicts(puzzle(), values: values), [Int]())
        XCTAssertFalse(SumsRules.isSolved(puzzle(), values: [1, 2, 3]))
    }

    func testLatinSquareWithWrongSumsIsNotSolved() {
        // Rows 0 and 1 swapped: still a Latin square, but cages 2 and 3 add up to 8 and 6.
        let values = [2, 1, 4, 3, 1, 2, 3, 4, 3, 4, 1, 2, 4, 3, 2, 1]
        XCTAssertFalse(SumsRules.isSolved(puzzle(), values: values))
        XCTAssertEqual(SumsRules.conflicts(puzzle(), values: values), [4, 5, 8, 9, 12])
    }

    func testSolvedDoesNotCompareWithSolution() {
        // Same cages and sums, a wrong stored solution: the grid itself decides.
        let other = SumsPuzzle(size: 4, cages: cages, sums: sums, solution: empty())
        XCTAssertTrue(SumsRules.isSolved(other, values: solution))
    }

    func testDuplicatesInRowAndColumn() {
        var values = empty()
        values[0] = 1
        values[2] = 1
        XCTAssertEqual(SumsRules.conflicts(puzzle(), values: values), [0, 2])
        values = empty()
        values[1] = 2
        values[13] = 2
        XCTAssertEqual(SumsRules.conflicts(puzzle(), values: values), [1, 13])
    }

    func testPartialCageOverItsSum() {
        var values = empty()
        values[10] = 1
        XCTAssertEqual(SumsRules.conflicts(puzzle(), values: values), [Int]())
        values[13] = 4
        XCTAssertEqual(SumsRules.conflicts(puzzle(), values: values), [Int]())
        values[10] = 3
        // 3 + 4 > 6: both filled cells of cage 5 clash, the empty one does not.
        XCTAssertEqual(SumsRules.conflicts(puzzle(), values: values), [10, 13])
    }

    func testSameNumberTwiceInACage() {
        // Cells 6 and 11 share cage 4 but no row or column; 2 + 2 stays under 9.
        var values = empty()
        values[6] = 2
        values[11] = 2
        XCTAssertEqual(SumsRules.conflicts(puzzle(), values: values), [6, 11])
        values[11] = 3
        XCTAssertEqual(SumsRules.conflicts(puzzle(), values: values), [Int]())
    }

    func testFullCageWithWrongSum() {
        var values = empty()
        values[2] = 4
        values[3] = 2
        XCTAssertEqual(SumsRules.conflicts(puzzle(), values: values), [2, 3])
        values[3] = 3
        XCTAssertEqual(SumsRules.conflicts(puzzle(), values: values), [Int]())
    }

    func testCageLabelCells() {
        XCTAssertEqual(SumsRules.cageLabelCells(puzzle()), [0, 2, 4, 5, 6, 10, 15])
    }
}

final class SumsSolverTests: XCTestCase {
    private func count(_ size: Int, _ cages: [Int], _ sums: [Int]) -> Int {
        return SumsSolver.countSolutions(size: size, cages: cages, sums: sums, limit: 10)
    }

    func testRowCagesCountLatinSquares() {
        XCTAssertEqual(count(2, [0, 0, 1, 1], [3, 3]), 2)
        XCTAssertEqual(SumsSolver.countSolutions(size: 3, cages: [0, 0, 0, 1, 1, 1, 2, 2, 2], sums: [6, 6, 6], limit: 100), 12)
        XCTAssertEqual(SumsSolver.countSolutions(size: 4, cages: [0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 2, 2, 3, 3, 3, 3],
                                                 sums: [10, 10, 10, 10], limit: 1000), 576)
    }

    func testANumberAppearsOnceInACage() {
        // A cage needing the same number twice has no solution: more cells than numbers,
        // or the diagonal of a 2×2 square (1 + 1).
        XCTAssertEqual(count(2, [0, 0, 0, 0], [6]), 0)
        XCTAssertEqual(count(2, [0, 1, 1, 0], [2, 4]), 0)
        XCTAssertEqual(count(2, [0, 1, 1, 0], [4, 2]), 0)
    }

    func testSingleCellsAreUnique() {
        XCTAssertEqual(count(2, [0, 1, 2, 3], [1, 2, 2, 1]), 1)
        XCTAssertEqual(SumsSolver.firstSolution(size: 2, cages: [0, 1, 2, 3], sums: [1, 2, 2, 1]), [1, 2, 2, 1])
    }

    func testUniqueBySums() {
        // 1 2 3 / 2 3 1 / 3 1 2 with cages {0}=1, {1,2}=5, {3,4}=5, {5,8}=3, {6,7}=4.
        let cages = [0, 1, 1, 2, 2, 3, 4, 4, 3]
        let sums = [1, 5, 5, 3, 4]
        XCTAssertEqual(count(3, cages, sums), 1)
        XCTAssertEqual(SumsSolver.firstSolution(size: 3, cages: cages, sums: sums), [1, 2, 3, 2, 3, 1, 3, 1, 2])
    }

    func testAmbiguous() {
        // Two rows of 3: both 2×2 Latin squares fit.
        XCTAssertEqual(count(2, [0, 0, 1, 1], [3, 3]), 2)
        XCTAssertEqual(SumsSolver.countSolutions(size: 2, cages: [0, 0, 1, 1], sums: [3, 3], limit: 1), 1)
        // Order 3 with only the first cell fixed and the other cages whole rows.
        XCTAssertEqual(count(3, [0, 1, 1, 2, 2, 2, 3, 3, 3], [1, 5, 6, 6]), 4)
    }

    func testImpossible() {
        XCTAssertEqual(count(2, [0, 0, 1, 1], [3, 4]), 0)
        XCTAssertEqual(count(2, [0, 1, 2, 3], [1, 1, 2, 2]), 0)
        XCTAssertEqual(count(2, [0, 1, 2, 3], [5, 2, 2, 1]), 0)
        XCTAssertEqual(count(3, [0, 1, 1, 2, 2, 3, 4, 4, 3], [1, 5, 5, 3, 5]), 0)
    }

    func testMalformed() {
        XCTAssertEqual(count(0, [Int](), [Int]()), 0)
        XCTAssertEqual(count(2, [0, 0, 0], [6]), 0)
        XCTAssertEqual(count(2, [0, 0, 1, 1], [3]), 0)
        XCTAssertEqual(count(2, [0, 0, -1, 1], [3, 3]), 0)
        // Id 2 has no cells.
        XCTAssertEqual(count(2, [0, 0, 1, 1], [3, 3, 3]), 0)
        XCTAssertEqual(SumsSolver.countSolutions(size: 2, cages: [0, 1, 2, 3], sums: [1, 2, 2, 1], limit: 0), 0)
    }
}

final class SumsGeneratorTests: XCTestCase {
    private func check(_ weekday: Int, cages: [Int], sums: [Int]) {
        let seed = PuzzleKind.sums.seed(dateKey: PuzzleCalendar.dateKey(day: PuzzleCalendar.dayNumber(year: 2026, month: 11, day: 23 + weekday)))
        let puzzle = SumsGenerator.generate(weekday: weekday, seed: seed)
        XCTAssertEqual(puzzle.size, SumsGenerator.sizes[weekday], seed)
        XCTAssertEqual(puzzle.cages, cages, seed)
        XCTAssertEqual(puzzle.sums, sums, seed)
    }

    /// Recorded from a Swift run (with distinct numbers per cage, since 25 November 2026); the
    /// same test runs in Kotlin through Skip, so both agree.
    /// Seeds `sums|2026-11-23` (Monday) … `sums|2026-11-29` (Sunday).
    func testFingerprints() {
        check(0, cages: [0, 1, 2, 3, 0, 1, 4, 3, 5, 5, 4, 3, 6, 6, 6, 3],
              sums: [5, 4, 1, 10, 6, 5, 9])
        check(1, cages: [0, 0, 1, 1, 0, 2, 3, 3, 4, 2, 5, 6, 4, 7, 8, 9],
              sums: [9, 3, 3, 7, 4, 3, 4, 4, 2, 1])
        check(2, cages: [0, 1, 2, 3, 4, 0, 1, 1, 1, 5, 6, 6, 6, 5, 5, 7, 8, 9, 9, 10, 11, 11, 12, 10, 10],
              sums: [6, 11, 5, 1, 3, 7, 12, 5, 1, 7, 10, 5, 2])
        check(3, cages: [0, 1, 1, 2, 2, 0, 1, 3, 2, 4, 5, 1, 6, 4, 4, 5, 5, 7, 8, 9, 5, 10, 10, 10, 9],
              sums: [7, 12, 9, 2, 10, 11, 4, 5, 4, 5, 6])
        check(4, cages: [0, 0, 1, 1, 2, 3, 3, 1, 1, 2, 3, 3, 4, 5, 6, 7, 8, 8, 5, 6, 7, 9, 10, 6, 6],
              sums: [6, 10, 6, 14, 5, 8, 13, 5, 3, 3, 2])
        check(5, cages: [0, 1, 2, 3, 4, 5, 0, 0, 6, 3, 4, 4, 7, 8, 8, 3, 9, 9, 7, 10, 11, 12, 12, 13, 14, 10, 11, 15,
                         15, 13, 14, 10, 11, 16, 16, 17],
              sums: [14, 5, 4, 6, 7, 6, 2, 8, 6, 7, 9, 10, 6, 5, 5, 11, 10, 5])
        check(6, cages: [0, 1, 1, 2, 3, 3, 0, 1, 2, 2, 2, 4, 5, 6, 7, 8, 8, 4, 5, 7, 7, 8, 9, 9, 10, 10, 11, 8,
                         9, 12, 13, 13, 11, 11, 12, 12],
              sums: [7, 12, 14, 8, 4, 10, 6, 6, 12, 15, 4, 15, 10, 3])
    }

    func testSizes() {
        XCTAssertEqual(SumsGenerator.sizes, [4, 4, 5, 5, 5, 6, 6])
    }

    func testSameSeedGivesTheSamePuzzle() {
        XCTAssertEqual(SumsGenerator.generate(weekday: 5, seed: "abc"), SumsGenerator.generate(weekday: 5, seed: "abc"))
        XCTAssertNotEqual(SumsGenerator.generate(weekday: 5, seed: "abc"), SumsGenerator.generate(weekday: 5, seed: "abd"))
    }

    /// True when the cells of every cage form one orthogonally connected group.
    private func cagesConnected(_ puzzle: SumsPuzzle) -> Bool {
        let n = puzzle.size
        var id = 0
        while id < puzzle.sums.count {
            var members = [Int]()
            var cell = 0
            while cell < n * n {
                if puzzle.cages[cell] == id { members.append(cell) }
                cell += 1
            }
            if members.isEmpty { return false }
            var reached = [members[0]]
            var index = 0
            while index < reached.count {
                let current = reached[index]
                for other in members {
                    if reached.contains(other) { continue }
                    let sameRow = current / n == other / n
                    let distance = current > other ? current - other : other - current
                    if (sameRow && distance == 1) || distance == n {
                        reached.append(other)
                    }
                }
                index += 1
            }
            if reached.count != members.count { return false }
            id += 1
        }
        return true
    }

    private func assertValid(_ puzzle: SumsPuzzle, _ label: String) {
        let n = puzzle.size
        XCTAssertEqual(puzzle.cages.count, n * n, label)
        XCTAssertEqual(puzzle.solution.count, n * n, label)
        // Ids 0..k-1 in order of each cage's first cell.
        var nextId = 0
        for id in puzzle.cages {
            XCTAssertTrue(id >= 0 && id <= nextId, label)
            if id == nextId { nextId += 1 }
        }
        XCTAssertEqual(nextId, puzzle.sums.count, label)
        // No number twice in a cage.
        var a = 0
        while a < n * n {
            var b = a + 1
            while b < n * n {
                if puzzle.cages[a] == puzzle.cages[b] { XCTAssertNotEqual(puzzle.solution[a], puzzle.solution[b], label) }
                b += 1
            }
            a += 1
        }
        // Every cage has 1…4 cells and its sum matches the solution.
        var totals = [Int](repeating: 0, count: puzzle.sums.count)
        var counts = [Int](repeating: 0, count: puzzle.sums.count)
        var cell = 0
        while cell < n * n {
            totals[puzzle.cages[cell]] += puzzle.solution[cell]
            counts[puzzle.cages[cell]] += 1
            cell += 1
        }
        XCTAssertEqual(totals, puzzle.sums, label)
        for size in counts {
            XCTAssertTrue(size >= 1 && size <= 4, label)
        }
        XCTAssertTrue(cagesConnected(puzzle), label)
        XCTAssertTrue(SumsRules.isSolved(puzzle, values: puzzle.solution), label)
        XCTAssertEqual(SumsSolver.countSolutions(size: n, cages: puzzle.cages, sums: puzzle.sums, limit: 2), 1, label)
    }

    func testGeneratedPuzzlesAreValidAndUnique() {
        for weekday in 0..<7 {
            for seed in ["sums|2026-01-05", "sums|2027-03-14", "a", "b"] {
                let puzzle = SumsGenerator.generate(weekday: weekday, seed: seed)
                XCTAssertEqual(puzzle.size, SumsGenerator.sizes[weekday])
                assertValid(puzzle, "\(weekday) \(seed)")
            }
        }
    }

    func testGenerationTime() {
        var weekday = 0
        while weekday < 7 {
            let start = Date()
            var singles = 0
            var cageTotal = 0
            var round = 0
            while round < 5 {
                let puzzle = SumsGenerator.generate(weekday: weekday, seed: "time|\(round)")
                cageTotal += puzzle.sums.count
                var counts = [Int](repeating: 0, count: puzzle.sums.count)
                for id in puzzle.cages {
                    counts[id] += 1
                }
                for size in counts {
                    if size == 1 { singles += 1 }
                }
                round += 1
            }
            let milliseconds = Int(Date().timeIntervalSince(start) * 1000.0) / 5
            print("SUMS TIMING weekday \(weekday) size \(SumsGenerator.sizes[weekday]): \(milliseconds) ms per puzzle, \(cageTotal) cages, \(singles) single cells over 5")
            XCTAssertLessThan(milliseconds, 5000)
            weekday += 1
        }
    }

    func testJSONRoundTripWithExactKeys() throws {
        let puzzle = SumsPuzzle(size: 2, cages: [0, 0, 1, 2], sums: [3, 2, 1], solution: [1, 2, 2, 1])
        let data = try JSONEncoder().encode(puzzle)
        let decoded = try JSONDecoder().decode(SumsPuzzle.self, from: data)
        XCTAssertEqual(decoded, puzzle)

        let json = "{\"size\":2,\"cages\":[0,0,1,2],\"sums\":[3,2,1],\"solution\":[1,2,2,1]}"
        let parsed = try JSONDecoder().decode(SumsPuzzle.self, from: json.data(using: String.Encoding.utf8)!)
        XCTAssertEqual(parsed, puzzle)

        let text = String(data: data, encoding: String.Encoding.utf8) ?? ""
        for key in ["\"size\"", "\"cages\"", "\"sums\"", "\"solution\""] {
            XCTAssertTrue(text.contains(key), key)
        }
    }
}

final class SumsReasonerTests: XCTestCase {
    /// The 4 × 4 puzzle of `SumsRulesTests`.
    private let solution = [1, 2, 3, 4, 2, 1, 4, 3, 3, 4, 1, 2, 4, 3, 2, 1]
    private let cages = [0, 0, 1, 1, 2, 3, 4, 4, 2, 3, 5, 4, 2, 5, 5, 6]
    private let sums = [3, 7, 9, 5, 9, 6, 1]

    private func small() -> SumsPuzzle {
        return SumsPuzzle(size: 4, cages: cages, sums: sums, solution: solution)
    }

    /// 5 × 5, row r column c holds (r + c) % 5 + 1.
    private func cyclic() -> [Int] {
        var list = [Int]()
        for index in 0..<25 { list.append((index / 5 + index % 5) % 5 + 1) }
        return list
    }

    /// An empty board with the solution's numbers in `cells`.
    private func board(_ puzzle: SumsPuzzle, _ cells: [Int]) -> [Int] {
        var values = [Int](repeating: 0, count: puzzle.solution.count)
        for cell in cells { values[cell] = puzzle.solution[cell] }
        return values
    }

    private func expect(_ step: HintStep?, cell: Int, value: Int, level: Int, because: [Int], english: String, dutch: String) {
        guard let step else {
            XCTFail("no step")
            return
        }
        XCTAssertEqual(step.cells, [cell])
        XCTAssertEqual(step.values, [value])
        XCTAssertEqual(step.level, level)
        XCTAssertEqual(step.because, because)
        XCTAssertEqual(step.english, english)
        XCTAssertEqual(step.dutch, dutch)
        XCTAssertFalse(step.isFix)
    }

    func testBlockOfOneSquare() {
        expect(SumsReasoner.next(small(), values: board(small(), [Int]())),
               cell: 15, value: 1, level: 1, because: [15],
               english: "This block of one square has sum 1, so 1 goes here.",
               dutch: "Dit blok van één vak heeft som 1, dus hier staat 1.")
    }

    func testLastSquareOfABlock() {
        expect(SumsReasoner.next(small(), values: board(small(), [0])),
               cell: 1, value: 2, level: 1, because: [0, 1],
               english: "The block adds up to 3 and 1 is already there: 2 goes here.",
               dutch: "Het blok telt op tot 3 en er staat al 1: hier komt 2.")
        // Three squares, two filled: 9 - 2 - 3.
        expect(SumsReasoner.next(small(), values: board(small(), [4, 8, 15])),
               cell: 12, value: 4, level: 1, because: [4, 8, 12],
               english: "The block adds up to 9 and 2 + 3 is already there: 4 goes here.",
               dutch: "Het blok telt op tot 9 en er staat al 2 + 3: hier komt 4.")
    }

    func testLastSquareOfALine() {
        // Blocks {0,1,2}=6, {3,7}=7, {4,5,6}=7 and two whole rows.
        let puzzle = SumsPuzzle(size: 4, cages: [0, 0, 0, 1, 2, 2, 2, 1, 3, 3, 3, 3, 4, 4, 4, 4],
                                sums: [6, 7, 7, 10, 10], solution: solution)
        expect(SumsReasoner.next(puzzle, values: board(puzzle, [0, 1, 2])),
               cell: 3, value: 4, level: 1, because: [0, 1, 2, 3],
               english: "Row 1 already has 1, 2 and 3: only 4 is missing.",
               dutch: "In rij 1 staan 1, 2 en 3 al: alleen 4 ontbreekt nog.")
    }

    func testOneCombinationAndTheLines() {
        // Sum 3 is 1 + 2; the 2 of column 1 stands in row 2.
        expect(SumsReasoner.next(small(), values: board(small(), [4, 15])),
               cell: 0, value: 1, level: 1, because: [0, 1, 4],
               english: "Sum 3 in two squares: 1 + 2. The 2 is already in column 1, so 1 goes here.",
               dutch: "Som 3 in twee vakken: 1 + 2. De 2 staat al in kolom 1, dus hier 1.")
    }

    /// 5 × 5 with dominoes in columns 1–2 and 3–4 and column 5 as one block.
    private func dominoes() -> SumsPuzzle {
        return SumsPuzzle(size: 5,
                          cages: [0, 0, 1, 1, 2, 3, 3, 4, 4, 2, 5, 5, 6, 6, 2, 7, 7, 8, 8, 2, 9, 9, 10, 10, 2],
                          sums: [3, 7, 15, 5, 9, 7, 6, 9, 3, 6, 5], solution: cyclic())
    }

    func testCombinationsMinusTheLines() {
        let puzzle = dominoes()
        let values = board(puzzle, [0, 1, 10, 11, 15, 16])
        expect(SumsReasoner.next(puzzle, values: values),
               cell: 5, value: 2, level: 2, because: [5, 6, 0, 10, 15],
               english: "Sum 5 in two squares: 1 + 4 or 2 + 3. 1, 3 and 4 are already in column 1, so 2 goes here.",
               dutch: "Som 5 in twee vakken: 1 + 4 of 2 + 3. 1, 3 en 4 staan al in kolom 1, dus hier 2.")
        // Not a level 1 step.
        XCTAssertNil(SumsReasoner.step(size: 5, cages: puzzle.cages, sums: puzzle.sums,
                                       cageCells: SumsReasoner.cageLists(cages: puzzle.cages, count: puzzle.sums.count),
                                       grid: values, maxLevel: 1))
    }

    func testRowAndColumnLeaveOneNumber() {
        let puzzle = dominoes()
        expect(SumsReasoner.next(puzzle, values: board(puzzle, [0, 1, 10, 11, 15, 16, 7, 8])),
               cell: 5, value: 2, level: 2, because: [5, 0, 6, 7, 10, 8, 15, 9, 20],
               english: "Row 2 and column 1 together already have 1, 3, 4 and 5: only 2 fits here.",
               dutch: "Rij 2 en kolom 1 hebben samen al 1, 3, 4 en 5: hier past alleen 2.")
    }

    func testOnePlaceForANumberInARow() {
        // Single squares with a 5 in columns 1–4; the other blocks leave everything open.
        let puzzle = SumsPuzzle(size: 5,
                                cages: [0, 0, 0, 0, 0, 1, 1, 1, 2, 3, 4, 5, 6, 7, 3, 4, 8, 9, 7, 3, 10, 5, 9, 9, 3],
                                sums: [15, 9, 5, 10, 7, 5, 5, 3, 5, 6, 5], solution: cyclic())
        expect(SumsReasoner.next(puzzle, values: board(puzzle, [8, 12, 16, 20])),
               cell: 4, value: 5, level: 2, because: [0, 20, 1, 16, 2, 12, 3, 8, 4],
               english: "Row 1 still needs a 5. Every other open square has a 5 in its column, so it goes here.",
               dutch: "Rij 1 mist nog een 5. Bij elk ander leeg vak staat al een 5 in de kolom, dus hij komt hier.")
    }

    func testTwoSquaresTriedAgainstTheirLines() {
        // Squares 10 and 15 add up to 7 (2 + 5 or 3 + 4). Square 10 sees 4 and 5, square 15
        // sees 3 and 5: only 3 above 4 is left.
        let puzzle = SumsPuzzle(size: 5,
                                cages: [0, 0, 0, 0, 1, 2, 2, 2, 3, 1, 4, 5, 6, 3, 3, 4, 7, 8, 8, 9, 10, 10, 10, 8, 8],
                                sums: [10, 6, 9, 8, 7, 4, 5, 5, 10, 3, 8], solution: cyclic())
        expect(SumsReasoner.next(puzzle, values: board(puzzle, [11, 12, 16, 19])),
               cell: 10, value: 3, level: 2, because: [10, 15],
               english: "Sum 7 in two squares: 2 + 5 or 3 + 4. With the rows and columns of these squares, only 3 fits here.",
               dutch: "Som 7 in twee vakken: 2 + 5 of 3 + 4. Met de rijen en kolommen van deze vakken past hier alleen 3.")
    }

    /// Three boards from generated Sunday puzzles where only a level 3 step is left.
    func testLevelThree() {
        let blocks = SumsPuzzle(size: 6,
                                cages: [0, 0, 1, 1, 2, 3, 4, 0, 5, 6, 2, 3, 4, 7, 5, 5, 8, 8, 4, 7, 9, 9, 10, 10, 11, 12, 9, 9, 13, 10, 11, 12, 12, 14, 14, 10],
                                sums: [7, 9, 11, 4, 6, 8, 4, 10, 9, 14, 15, 11, 14, 1, 3],
                                solution: [4, 2, 3, 6, 5, 1, 2, 1, 5, 4, 6, 3, 3, 6, 1, 2, 4, 5, 1, 4, 2, 5, 3, 6, 6, 5, 4, 3, 1, 2, 5, 3, 6, 1, 2, 4])
        expect(SumsReasoner.next(blocks, values: board(blocks, [9, 28, 33, 34])),
               cell: 10, value: 6, level: 3, because: [6, 7, 8, 9, 10, 11],
               english: "Row 2 still needs a 6. In the other open squares it clashes with the column or does not fit the block, so it goes here.",
               dutch: "Rij 2 mist nog een 6. In de andere lege vakken botst hij met de kolom of past hij niet in het blok, dus hij komt hier.")

        let line = SumsPuzzle(size: 6,
                              cages: [0, 1, 2, 3, 3, 3, 0, 1, 2, 3, 4, 4, 0, 5, 2, 6, 6, 7, 8, 5, 9, 9, 10, 11, 8, 12, 13, 14, 10, 11, 8, 15, 13, 16, 16, 16],
                              sums: [12, 8, 12, 13, 3, 6, 9, 5, 9, 5, 5, 10, 3, 8, 6, 4, 8],
                              solution: [5, 2, 6, 1, 4, 3, 3, 6, 4, 5, 1, 2, 4, 1, 2, 3, 6, 5, 2, 5, 1, 4, 3, 6, 1, 3, 5, 6, 2, 4, 6, 4, 3, 2, 5, 1])
        expect(SumsReasoner.next(line, values: board(line, [13, 15, 16, 17, 19, 23, 25, 27, 29, 31])),
               cell: 7, value: 6, level: 3, because: [6, 7, 8, 9, 10, 11],
               english: "Row 2 still needs 1, 2, 3, 4, 5 and 6. Look at what each square's block allows: it only works with 6 here.",
               dutch: "Rij 2 mist nog 1, 2, 3, 4, 5 en 6. Kijk per vak wat het blok toelaat: het kan alleen met 6 hier.")

        let tried = SumsPuzzle(size: 6,
                               cages: [0, 1, 1, 1, 2, 2, 0, 3, 3, 4, 5, 5, 6, 6, 4, 4, 4, 5, 7, 7, 8, 9, 10, 11, 12, 13, 8, 9, 10, 14, 12, 13, 8, 9, 10, 15],
                               sums: [10, 9, 6, 11, 12, 9, 6, 7, 9, 15, 12, 6, 3, 5, 5, 1],
                               solution: [6, 5, 1, 3, 4, 2, 4, 6, 5, 1, 2, 3, 5, 1, 6, 2, 3, 4, 3, 4, 2, 5, 1, 6, 1, 2, 3, 4, 6, 5, 2, 3, 4, 6, 5, 1])
        let before = board(tried, [9, 12, 13, 18, 19, 21, 23, 24, 25, 29, 30, 31, 35])
        expect(SumsReasoner.next(tried, values: before),
               cell: 2, value: 1, level: 3, because: [1, 2, 3],
               english: "Sum 9 in three squares. Try what fits the rows and columns of these squares: only 1 is left here.",
               dutch: "Som 9 in drie vakken. Probeer wat past bij de rijen en kolommen van deze vakken: hier blijft alleen 1 over.")
        // Up to level 2 nothing is found on that board.
        XCTAssertNil(SumsReasoner.step(size: 6, cages: tried.cages, sums: tried.sums,
                                       cageCells: SumsReasoner.cageLists(cages: tried.cages, count: tried.sums.count),
                                       grid: before, maxLevel: 2))
    }

    func testCombinationsAndAssignments() {
        // Masks: bit v stands for the number v.
        XCTAssertEqual(SumsReasoner.combos(avail: 62, count: 2, target: 5, size: 5), [18, 12])
        XCTAssertEqual(SumsReasoner.combos(avail: 126, count: 3, target: 10, size: 6), [74, 50, 44])
        XCTAssertEqual(SumsReasoner.combos(avail: 60, count: 2, target: 5, size: 5), [12])
        XCTAssertEqual(SumsReasoner.combos(avail: 30, count: 2, target: 9, size: 4), [Int]())
        // Two squares adding up to 7: the first may be 2 or 3, the second 2 or 4.
        XCTAssertEqual(SumsReasoner.assignments(allowed: [12, 20], target: 7, size: 5), [8, 16])
        // The same number twice is not a way: 3 + 3.
        XCTAssertEqual(SumsReasoner.assignments(allowed: [8, 8], target: 6, size: 5), [0, 0])
        XCTAssertEqual(SumsReasoner.assignments(allowed: [6, 6, 14], target: 6, size: 4), [6, 6, 8])
    }

    /// A generated Monday puzzle.
    private func monday() -> SumsPuzzle {
        return SumsPuzzle(size: 4, cages: [0, 0, 1, 1, 2, 3, 4, 5, 2, 3, 6, 6, 2, 3, 7, 7], sums: [7, 3, 7, 6, 2, 4, 4, 7],
                          solution: [3, 4, 1, 2, 1, 3, 2, 4, 4, 2, 3, 1, 2, 1, 4, 3])
    }

    /// The hint for a board with the right numbers in `cells` and `value` in `cell`.
    private func repair(_ cells: [Int], _ cell: Int, _ value: Int, right: Int, because: [Int], english: String, dutch: String) {
        var values = board(monday(), cells)
        values[cell] = value
        guard let step = SumsReasoner.next(monday(), values: values) else {
            XCTFail("no step")
            return
        }
        XCTAssertTrue(step.isFix)
        XCTAssertEqual(step.cells, [cell])
        XCTAssertEqual(step.values, [right])
        XCTAssertEqual(step.because, because)
        XCTAssertEqual(step.english, english)
        XCTAssertEqual(step.dutch, dutch)
    }

    func testAMistakeThatBreaksARuleSaysWhich() {
        repair([0, 1, 2, 3, 4, 5, 6, 7], 8, 1, right: 4, because: [4],
               english: "With 1 here, column 1 has two 1s. Here goes 4.",
               dutch: "Met 1 hier staat er twee keer 1 in kolom 1. Hier komt 4.")
        repair([4, 5], 6, 3, right: 2, because: [5],
               english: "With 3 here, row 2 has two 3s. Here goes 2.",
               dutch: "Met 3 hier staat er twee keer 3 in rij 2. Hier komt 2.")
        repair([Int](), 2, 4, right: 1, because: [2, 3],
               english: "With 4 here the block goes over its sum of 3. Here goes 1.",
               dutch: "Met 4 hier komt het blok boven zijn som van 3. Hier komt 1.")
        repair([Int](), 2, 3, right: 1, because: [2, 3],
               english: "With 3 here the block is at its sum of 3 with a square still open. Here goes 1.",
               dutch: "Met 3 hier zit het blok al op zijn som van 3, met nog een vak leeg. Hier komt 1.")
        repair([Int](), 6, 1, right: 2, because: [6],
               english: "With 1 here the block adds up to 1, not 2. Here goes 2.",
               dutch: "Met 1 hier telt het blok op tot 1, niet 2. Hier komt 2.")
    }

    func testAMistakeWithoutABrokenRuleIsReasonedOut() {
        // At once: the block of 7 would need a 6; the single 2 below has no number left;
        // row 3 has no place for its 4.
        repair([Int](), 0, 1, right: 3, because: [0, 1],
               english: "With 1 here, the marked block cannot make its sum of 7 any more. Here goes 3.",
               dutch: "Met 1 hier kan het gemarkeerde blok zijn som van 7 niet meer halen. Hier komt 3.")
        repair([Int](), 2, 2, right: 1, because: [6],
               english: "With 2 here, no number fits in the marked square any more. Here goes 1.",
               dutch: "Met 2 hier past er in het gemarkeerde vak geen getal meer. Hier komt 1.")
        repair([Int](), 0, 4, right: 3, because: [8, 9, 10, 11],
               english: "With 4 here, the 4 has no place left in the marked row or column. Here goes 3.",
               dutch: "Met 4 hier kan de 4 nergens meer in de gemarkeerde rij of kolom. Hier komt 3.")
        // Only after following the reasoner for a few steps.
        repair([Int](), 10, 1, right: 3, because: [2],
               english: "With 1 here it gets stuck: a few steps on, no number fits in the marked square any more. Here goes 3.",
               dutch: "Met 1 hier loopt het vast: een paar stappen verder past er in het gemarkeerde vak geen getal meer. Hier komt 3.")
        repair([Int](), 9, 1, right: 2, because: [3, 7, 11, 15],
               english: "With 1 here it gets stuck: a few steps on, the 1 has no place left in the marked row or column. Here goes 2.",
               dutch: "Met 1 hier loopt het vast: een paar stappen verder kan de 1 nergens meer in de gemarkeerde rij of kolom. Hier komt 2.")
    }

    func testAPlainMistakeComesFirstAndOtherMistakesStayOutOfTheReason() {
        // Square 0 is wrong too, but square 2 breaks a rule in plain sight.
        var values = board(monday(), [Int]())
        values[0] = 1
        values[2] = 4
        guard let first = SumsReasoner.next(monday(), values: values) else {
            XCTFail("no step")
            return
        }
        XCTAssertEqual(first.cells, [2])
        XCTAssertTrue(first.english.contains("goes over its sum of 3"))
        // Two wrong 2s in row 1: neither is blamed on the other. Square 1 (right: 4) leaves
        // 5 for a block of 7; that is said about square 1 alone.
        values = board(monday(), [Int]())
        values[1] = 2
        values[3] = 1
        guard let second = SumsReasoner.next(monday(), values: values) else {
            XCTFail("no step")
            return
        }
        XCTAssertTrue(second.isFix)
        XCTAssertFalse(second.english.contains("two"))
        XCTAssertEqual(second.values, [monday().solution[second.cells[0]]])
    }

    func testEveryMistakeOnAGeneratedPuzzleGetsAReason() {
        for weekday in [0, 3, 6] {
            let puzzle = SumsGenerator.generate(weekday: weekday, seed: "fix", edition: 2)
            let count = puzzle.size * puzzle.size
            for cell in 0..<count {
                for wrong in 1...puzzle.size {
                    if wrong == puzzle.solution[cell] { continue }
                    var values = [Int](repeating: 0, count: count)
                    values[cell] = wrong
                    guard let step = SumsReasoner.next(puzzle, values: values) else {
                        XCTFail("no step")
                        continue
                    }
                    XCTAssertTrue(step.isFix)
                    XCTAssertEqual(step.cells, [cell])
                    XCTAssertEqual(step.values, [puzzle.solution[cell]])
                    XCTAssertTrue(step.english.hasPrefix("With \(wrong) here"), step.english)
                    XCTAssertTrue(step.dutch.hasPrefix("Met \(wrong) hier"), step.dutch)
                    XCTAssertFalse(step.because.isEmpty)
                    XCTAssertTrue(step.english.count <= 140 && step.dutch.count <= 140, step.dutch)
                }
            }
        }
    }

    func testABareRepairWhenNoReasonIsFound() {
        // Two solutions: the "wrong" number breaks nothing and leads nowhere.
        let puzzle = SumsPuzzle(size: 2, cages: [0, 0, 1, 1], sums: [3, 3], solution: [1, 2, 2, 1])
        guard let step = SumsReasoner.next(puzzle, values: [2, 0, 0, 0]) else {
            XCTFail("no step")
            return
        }
        XCTAssertTrue(step.isFix)
        XCTAssertEqual(step.cells, [0])
        XCTAssertEqual(step.values, [1])
        XCTAssertEqual(step.english, "This square is not right: it has to be 1.")
        XCTAssertEqual(step.dutch, "Dit vak klopt niet: hier hoort 1.")
    }

    func testNothingLeftOnAFullBoardAndMalformedInput() {
        XCTAssertNil(SumsReasoner.next(small(), values: solution))
        XCTAssertNil(SumsReasoner.next(small(), values: [1, 2, 3]))
        XCTAssertNil(SumsReasoner.next(SumsPuzzle(size: 4, cages: [0, 1], sums: [1], solution: solution), values: solution))
        XCTAssertNil(SumsReasoner.grade(size: 2, cages: [0, 0, 1, 5], sums: [3, 3], maxLevel: 3))
    }

    func testARevealWhenReasoningStops() {
        // Two rows of 3 in a 2 × 2: two solutions, so nothing to reason; the hint still gives
        // a square.
        let puzzle = SumsPuzzle(size: 2, cages: [0, 0, 1, 1], sums: [3, 3], solution: [1, 2, 2, 1])
        XCTAssertNil(SumsReasoner.grade(puzzle, maxLevel: 3))
        guard let step = SumsReasoner.next(puzzle, values: [0, 0, 0, 0]) else {
            XCTFail("no step")
            return
        }
        XCTAssertEqual(step.cells, [0])
        XCTAssertEqual(step.values, [1])
        XCTAssertEqual(step.level, 3)
        XCTAssertEqual(step.english, "With the rest of the board, only 1 fits here.")
        XCTAssertEqual(step.dutch, "Met de rest van het bord past hier alleen 1.")
    }

    func testGrade() {
        // Every square its own block: sixteen level 1 steps.
        var own = [Int]()
        for index in 0..<16 { own.append(index) }
        XCTAssertEqual(SumsReasoner.grade(size: 4, cages: own, sums: solution, maxLevel: 1),
                       PuzzleGrade(level: 1, steps: 16, hardSteps: 0))
    }
}

/// Edition 2: puzzles the reasoner solves within the weekday's level.
final class SumsLogicalGeneratorTests: XCTestCase {
    func testOlderEditionsAreUnchanged() {
        for weekday in 0..<7 {
            XCTAssertEqual(SumsGenerator.generate(weekday: weekday, seed: "sums|2026-11-2\(3 + weekday)", edition: 1),
                           SumsGenerator.generate(weekday: weekday, seed: "sums|2026-11-2\(3 + weekday)"))
        }
    }

    func testDailyTakesTheEditionOfTheDay() {
        for date in [[2026, 11, 2], [2026, 11, 20], [2026, 12, 1], [2027, 2, 14]] {
            let day = PuzzleCalendar.dayNumber(year: date[0], month: date[1], day: date[2])
            XCTAssertEqual(Daily.sums(day: day),
                           SumsGenerator.generate(weekday: PuzzleCalendar.weekday(day: day),
                                                  seed: PuzzleKind.sums.seed(dateKey: PuzzleCalendar.dateKey(day: day)),
                                                  edition: PuzzleEdition.of(day: day)))
        }
    }

    /// Following the hints from the empty board solves the puzzle, never above the weekday's
    /// level and within its number of harder steps; the solver agrees there is one solution.
    func testHintsSolveEveryWeekdayWithinItsLevel() {
        for weekday in 0..<7 {
            for seed in ["sums|2026-11-30", "sums|2027-03-14", "a", "b", "c"] {
                let label = "\(weekday) \(seed)"
                let puzzle = SumsGenerator.generate(weekday: weekday, seed: seed, edition: 2)
                XCTAssertEqual(puzzle.size, SumsGenerator.sizes[weekday], label)
                XCTAssertEqual(puzzle, SumsGenerator.generate(weekday: weekday, seed: seed, edition: 2), label)
                XCTAssertEqual(SumsSolver.countSolutions(size: puzzle.size, cages: puzzle.cages, sums: puzzle.sums, limit: 2), 1, label)
                XCTAssertEqual(SumsGenerator.cageSums(puzzle.cages, puzzle.solution), puzzle.sums, label)
                var values = [Int](repeating: 0, count: puzzle.size * puzzle.size)
                var steps = 0
                var hard = 0
                var top = 0
                var highest = 0
                while let step = SumsReasoner.next(puzzle, values: values) {
                    XCTAssertEqual(step.cells.count, 1, label)
                    XCTAssertEqual(values[step.cells[0]], 0, label)
                    XCTAssertEqual(step.values[0], puzzle.solution[step.cells[0]], label)
                    XCTAssertTrue(step.level <= SumsGenerator.logicalLevels[weekday], "\(label): \(step.english)")
                    XCTAssertTrue(step.english.count <= 140 && step.dutch.count <= 140, step.english)
                    XCTAssertFalse(step.isFix, label)
                    values[step.cells[0]] = step.values[0]
                    steps += 1
                    if step.level > 1 { hard += 1 }
                    if step.level > 2 { top += 1 }
                    if step.level > highest { highest = step.level }
                }
                XCTAssertEqual(steps, puzzle.size * puzzle.size, label)
                XCTAssertTrue(SumsRules.isSolved(puzzle, values: values), label)
                XCTAssertTrue(hard <= SumsGenerator.logicalHardSteps[weekday], label)
                XCTAssertTrue(top <= SumsGenerator.logicalTopSteps[weekday], label)
                XCTAssertEqual(SumsReasoner.grade(puzzle, maxLevel: SumsGenerator.logicalLevels[weekday]),
                               PuzzleGrade(level: highest, steps: steps, hardSteps: hard), label)
            }
        }
    }

    /// From another right board on the way the hints stay within the level: here the player
    /// fills in a square of their own, from the last one back, after every second hint.
    func testHintsFromAnotherOrderStayWithinTheLevel() {
        for weekday in 0..<7 {
            let puzzle = SumsGenerator.generate(weekday: weekday, seed: "order", edition: 2)
            let count = puzzle.size * puzzle.size
            var values = [Int](repeating: 0, count: count)
            var turn = 0
            while let step = SumsReasoner.next(puzzle, values: values) {
                XCTAssertTrue(step.level <= SumsGenerator.logicalLevels[weekday], "\(weekday): \(step.english)")
                values[step.cells[0]] = step.values[0]
                var cell = count - 1
                while cell >= 0 && values[cell] != 0 { cell -= 1 }
                if cell >= 0 && turn % 2 == 0 { values[cell] = puzzle.solution[cell] }
                turn += 1
            }
            XCTAssertEqual(values, puzzle.solution)
        }
    }

    func testEasyDaysNeedNoHarderSteps() {
        for weekday in 0..<2 {
            for round in 0..<10 {
                let puzzle = SumsGenerator.generate(weekday: weekday, seed: "easy|\(round)", edition: 2)
                XCTAssertEqual(SumsReasoner.grade(puzzle, maxLevel: 1), PuzzleGrade(level: 1, steps: 16, hardSteps: 0))
            }
        }
    }

    /// Per weekday over 20 seeds: time, steps, harder steps, blocks. Printed for the record.
    func testMeasureEditionTwo() {
        for weekday in 0..<7 {
            var steps = 0
            var hard = 0
            var top = 0
            var singles = 0
            var cageTotal = 0
            var worst = 0.0
            let rounds = 20
            let start = Date()
            for round in 0..<rounds {
                let before = Date()
                let puzzle = SumsGenerator.generate(weekday: weekday, seed: "measure|\(round)", edition: 2)
                let seconds = Date().timeIntervalSince(before)
                if seconds > worst { worst = seconds }
                let trace = SumsReasoner.solve(size: puzzle.size, cages: puzzle.cages, sums: puzzle.sums, maxLevel: 3)
                XCTAssertTrue(trace.solved)
                steps += trace.levels.count
                for level in trace.levels {
                    if level > 1 { hard += 1 }
                    if level > 2 { top += 1 }
                }
                cageTotal += puzzle.sums.count
                var counts = [Int](repeating: 0, count: puzzle.sums.count)
                for id in puzzle.cages { counts[id] += 1 }
                for size in counts {
                    if size == 1 { singles += 1 }
                }
            }
            let average = Date().timeIntervalSince(start) * 1000.0 / Double(rounds)
            let per = Double(rounds)
            print("SUMS2 weekday \(weekday): \(Double(steps) / per) steps, \(Double(hard) / per) above level 1, \(Double(top) / per) level 3, \(Double(cageTotal) / per) blocks, \(Double(singles) / per) single squares, \(average) ms average, \(worst * 1000.0) ms worst")
            XCTAssertLessThan(worst, 5.0)
        }
    }

    private func check(_ weekday: Int, cages: [Int], sums: [Int]) {
        let seed = PuzzleKind.sums.seed(dateKey: PuzzleCalendar.dateKey(day: PuzzleCalendar.dayNumber(year: 2026, month: 11, day: 30) + weekday))
        let puzzle = SumsGenerator.generate(weekday: weekday, seed: seed, edition: 2)
        XCTAssertEqual(puzzle.cages, cages, seed)
        XCTAssertEqual(puzzle.sums, sums, seed)
    }

    /// Recorded from a Swift run; the same test runs in Kotlin through Skip, so both agree.
    /// Seeds `sums|2026-11-30` (Monday) … `sums|2026-12-06` (Sunday). Changing the edition 2
    /// generator or the reasoner's steps changes these values.
    func testFingerprintsEditionTwo() {
        check(0, cages: [0, 0, 0, 0, 1, 2, 3, 4, 5, 6, 7, 4, 8, 8, 9, 4],
              sums: [10, 4, 3, 2, 8, 2, 1, 4, 3, 3])
        check(1, cages: [0, 0, 0, 0, 1, 2, 3, 3, 1, 4, 5, 6, 1, 7, 7, 6],
              sums: [10, 7, 1, 7, 3, 2, 3, 7])
        check(2, cages: [0, 1, 2, 3, 4, 0, 5, 6, 3, 3, 7, 7, 8, 9, 3, 10, 11, 11, 9, 12, 10, 10, 13, 14, 14],
              sums: [8, 5, 1, 12, 4, 3, 2, 6, 3, 4, 7, 6, 2, 4, 8])
        check(3, cages: [0, 1, 1, 2, 2, 0, 0, 3, 3, 4, 5, 6, 6, 7, 4, 5, 5, 8, 9, 9, 10, 10, 8, 11, 9],
              sums: [9, 9, 3, 6, 4, 11, 5, 4, 4, 12, 3, 5])
        check(4, cages: [0, 0, 1, 1, 1, 0, 2, 3, 3, 3, 4, 5, 6, 7, 8, 9, 10, 10, 11, 8, 9, 10, 11, 11, 12],
              sums: [12, 8, 1, 9, 4, 3, 5, 1, 5, 3, 11, 12, 1])
        check(5, cages: [0, 0, 0, 1, 1, 1, 2, 2, 2, 3, 3, 3, 4, 5, 6, 7, 8, 8, 4, 9, 9, 7, 10, 11, 12, 13, 14, 15, 16, 17, 13, 13, 14, 15, 16, 18],
              sums: [8, 13, 12, 9, 9, 1, 2, 6, 9, 9, 5, 1, 3, 11, 8, 11, 3, 2, 4])
        check(6, cages: [0, 1, 1, 2, 3, 3, 0, 0, 2, 2, 2, 4, 5, 5, 6, 6, 7, 4, 8, 9, 10, 10, 7, 4, 11, 9, 12, 13, 7, 14, 12, 12, 12, 13, 14, 14],
              sums: [13, 8, 16, 3, 9, 6, 6, 14, 5, 8, 3, 1, 10, 9, 15])
    }
}
