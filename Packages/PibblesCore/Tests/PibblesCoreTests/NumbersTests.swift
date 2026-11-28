import Foundation
import XCTest
@testable import PibblesCore

final class NumbersRulesTests: XCTestCase {
    /// 3×3 for brevity:
    /// 1 2 3
    /// 2 3 1
    /// 3 1 2
    private let solution = [1, 2, 3, 2, 3, 1, 3, 1, 2]

    private func puzzle(givens: [Int], relations: [NumbersRelation]) -> NumbersPuzzle {
        return NumbersPuzzle(size: 3, givens: givens, relations: relations, solution: solution)
    }

    func testSolvedGrid() {
        let p = puzzle(givens: [1, 0, 0, 0, 0, 0, 0, 0, 0], relations: [NumbersRelation(lo: 0, hi: 1)])
        XCTAssertTrue(NumbersRules.isSolved(p, values: solution))
        XCTAssertEqual(NumbersRules.conflicts(p, values: solution), [Int]())
    }

    func testEmptyCellIsNotSolved() {
        let p = puzzle(givens: [Int](repeating: 0, count: 9), relations: [NumbersRelation]())
        var values = solution
        values[4] = 0
        XCTAssertFalse(NumbersRules.isSolved(p, values: values))
        XCTAssertEqual(NumbersRules.conflicts(p, values: values), [Int]())
    }

    func testGivenMustBeKept() {
        // Another valid Latin square that changes the given in cell 0.
        let other = [2, 3, 1, 3, 1, 2, 1, 2, 3]
        let p = puzzle(givens: [1, 0, 0, 0, 0, 0, 0, 0, 0], relations: [NumbersRelation]())
        XCTAssertFalse(NumbersRules.isSolved(p, values: other))
        XCTAssertFalse(NumbersRules.isSolved(p, values: [1, 2, 3]))
    }

    func testBrokenSignIsNotSolved() {
        let p = puzzle(givens: [Int](repeating: 0, count: 9), relations: [NumbersRelation(lo: 1, hi: 0)])
        XCTAssertFalse(NumbersRules.isSolved(p, values: solution))
        XCTAssertEqual(NumbersRules.conflicts(p, values: solution), [0, 1])
    }

    func testConflictsInRowsAndColumns() {
        let p = puzzle(givens: [Int](repeating: 0, count: 9), relations: [NumbersRelation]())
        // Row 0 has two 1s (cells 0 and 2); column 1 has two 3s (cells 4 and 7).
        let values = [1, 0, 1, 0, 3, 0, 0, 3, 0]
        XCTAssertEqual(NumbersRules.conflicts(p, values: values), [0, 2, 4, 7])
    }

    func testSignOnlyClashesWhenBothFilled() {
        let p = puzzle(givens: [Int](repeating: 0, count: 9), relations: [NumbersRelation(lo: 3, hi: 0)])
        XCTAssertEqual(NumbersRules.conflicts(p, values: [2, 0, 0, 0, 0, 0, 0, 0, 0]), [Int]())
        XCTAssertEqual(NumbersRules.conflicts(p, values: [2, 0, 0, 2, 0, 0, 0, 0, 0]), [0, 3])
        XCTAssertEqual(NumbersRules.conflicts(p, values: [2, 0, 0, 3, 0, 0, 0, 0, 0]), [0, 3])
        XCTAssertEqual(NumbersRules.conflicts(p, values: [3, 0, 0, 2, 0, 0, 0, 0, 0]), [Int]())
    }
}

final class NumbersSolverTests: XCTestCase {
    private func count(_ size: Int, _ givens: [Int], _ relations: [NumbersRelation]) -> Int {
        return NumbersSolver.countSolutions(size: size, givens: givens, relations: relations, limit: 10)
    }

    func testEmptyGridsHaveManySolutions() {
        // 2 Latin squares of order 2, 12 of order 3.
        XCTAssertEqual(count(2, [0, 0, 0, 0], [NumbersRelation]()), 2)
        XCTAssertEqual(NumbersSolver.countSolutions(size: 3, givens: [Int](repeating: 0, count: 9),
                                                    relations: [NumbersRelation](), limit: 100), 12)
        XCTAssertEqual(NumbersSolver.countSolutions(size: 4, givens: [Int](repeating: 0, count: 16),
                                                    relations: [NumbersRelation](), limit: 1000), 576)
    }

    func testOneSignMakesOrderTwoUnique() {
        XCTAssertEqual(count(2, [0, 0, 0, 0], [NumbersRelation(lo: 0, hi: 1)]), 1)
        XCTAssertEqual(NumbersSolver.firstSolution(size: 2, givens: [0, 0, 0, 0],
                                                   relations: [NumbersRelation(lo: 0, hi: 1)]), [1, 2, 2, 1])
    }

    func testUniqueBySignsOnly() {
        // 1 2 3 / 2 3 1 / 3 1 2 with signs along the first row and column and one inside.
        let relations = [NumbersRelation(lo: 0, hi: 1), NumbersRelation(lo: 1, hi: 2),
                         NumbersRelation(lo: 0, hi: 3), NumbersRelation(lo: 3, hi: 6),
                         NumbersRelation(lo: 5, hi: 4)]
        XCTAssertEqual(count(3, [Int](repeating: 0, count: 9), relations), 1)
        XCTAssertEqual(NumbersSolver.firstSolution(size: 3, givens: [Int](repeating: 0, count: 9), relations: relations),
                       [1, 2, 3, 2, 3, 1, 3, 1, 2])
    }

    func testAmbiguous() {
        // Only the first row is fixed: two ways to finish an order-3 square.
        XCTAssertEqual(count(3, [1, 2, 3, 0, 0, 0, 0, 0, 0], [NumbersRelation]()), 2)
        XCTAssertEqual(NumbersSolver.countSolutions(size: 3, givens: [1, 2, 3, 0, 0, 0, 0, 0, 0],
                                                    relations: [NumbersRelation](), limit: 1), 1)
    }

    func testImpossible() {
        // Two equal givens in a row.
        XCTAssertEqual(count(3, [1, 1, 0, 0, 0, 0, 0, 0, 0], [NumbersRelation]()), 0)
        // A cycle of signs.
        XCTAssertEqual(count(2, [0, 0, 0, 0], [NumbersRelation(lo: 0, hi: 1), NumbersRelation(lo: 1, hi: 0)]), 0)
        // The largest value below a neighbour.
        XCTAssertEqual(count(3, [3, 0, 0, 0, 0, 0, 0, 0, 0], [NumbersRelation(lo: 0, hi: 1)]), 0)
        // Malformed input.
        XCTAssertEqual(count(3, [4, 0, 0, 0, 0, 0, 0, 0, 0], [NumbersRelation]()), 0)
        XCTAssertEqual(count(3, [0, 0, 0], [NumbersRelation]()), 0)
        XCTAssertEqual(count(2, [0, 0, 0, 0], [NumbersRelation(lo: 0, hi: 9)]), 0)
    }
}

final class NumbersGeneratorTests: XCTestCase {
    private func check(_ weekday: Int, givens: [Int], relations: [Int]) {
        let seed = PuzzleKind.numbers.seed(dateKey: PuzzleCalendar.dateKey(day: PuzzleCalendar.dayNumber(year: 2026, month: 11, day: 23 + weekday)))
        let puzzle = NumbersGenerator.generate(weekday: weekday, seed: seed)
        XCTAssertEqual(puzzle.size, NumbersGenerator.sizes[weekday], seed)
        XCTAssertEqual(puzzle.givens, givens, seed)
        var flat = [Int]()
        for relation in puzzle.relations {
            flat.append(relation.lo)
            flat.append(relation.hi)
        }
        XCTAssertEqual(flat, relations, seed)
    }

    /// Recorded from a Swift run; the same test runs in Kotlin through Skip, so both agree.
    /// Seeds `numbers|2026-11-23` (Monday) … `numbers|2026-11-29` (Sunday). Relations are
    /// flattened as lo, hi, lo, hi, …
    func testFingerprints() {
        check(0, givens: [0, 0, 0, 0, 3, 1, 0, 0, 0, 0, 0, 0, 0, 0, 3, 2],
              relations: [1, 2, 6, 2, 12, 8, 15, 14])
        check(1, givens: [0, 0, 3, 0, 0, 0, 0, 3, 0, 0, 0, 0, 0, 0, 0, 0],
              relations: [4, 8, 6, 10, 8, 9, 13, 9])
        check(2, givens: [0, 4, 0, 2, 3, 0, 0, 0, 0, 0, 0, 0, 0, 0, 5, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
              relations: [10, 5, 11, 10, 11, 12, 12, 13, 12, 17, 18, 13, 16, 17, 19, 18, 21, 20])
        check(3, givens: [0, 3, 0, 0, 0, 0, 0, 0, 0, 5, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 5, 0, 0],
              relations: [1, 0, 6, 7, 7, 12, 15, 10, 13, 14, 20, 15, 23, 18, 19, 24, 20, 21, 24, 23])
        check(4, givens: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 2, 0],
              relations: [0, 1, 2, 1, 1, 6, 14, 9, 15, 20, 20, 21, 23, 24])
        check(5, givens: [0, 0, 0, 0, 0, 0, 0, 0, 3, 0, 0, 0, 0, 0, 0, 0, 0, 0,
                          0, 0, 0, 0, 0, 1, 4, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
              relations: [1, 0, 3, 9, 5, 11, 7, 6, 8, 7, 7, 13, 11, 17, 19, 13, 19, 18, 21, 27, 28, 27, 27, 33,
                          30, 31, 34, 35])
        check(6, givens: [0, 0, 0, 0, 0, 0, 0, 0, 6, 0, 0, 0, 0, 0, 0, 0, 0, 0,
                          0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
              relations: [7, 1, 3, 9, 4, 5, 10, 9, 12, 13, 18, 12, 23, 17, 18, 24, 19, 25, 20, 26, 22, 28, 32, 26,
                          28, 29, 33, 34])
    }

    func testSizes() {
        XCTAssertEqual(NumbersGenerator.sizes, [4, 4, 5, 5, 5, 6, 6])
    }

    func testSameSeedGivesTheSamePuzzle() {
        XCTAssertEqual(NumbersGenerator.generate(weekday: 5, seed: "abc"), NumbersGenerator.generate(weekday: 5, seed: "abc"))
        XCTAssertNotEqual(NumbersGenerator.generate(weekday: 5, seed: "abc"), NumbersGenerator.generate(weekday: 5, seed: "abd"))
    }

    private func assertValid(_ puzzle: NumbersPuzzle, _ label: String) {
        let n = puzzle.size
        XCTAssertEqual(puzzle.givens.count, n * n, label)
        XCTAssertEqual(puzzle.solution.count, n * n, label)
        // The solution is a Latin square that keeps the givens and obeys the signs.
        XCTAssertTrue(NumbersRules.isSolved(puzzle, values: puzzle.solution), label)
        for relation in puzzle.relations {
            let rowLo = relation.lo / n
            let rowHi = relation.hi / n
            let distance = relation.lo > relation.hi ? relation.lo - relation.hi : relation.hi - relation.lo
            let neighbours = (rowLo == rowHi && distance == 1) || distance == n
            XCTAssertTrue(neighbours, label)
        }
        XCTAssertEqual(NumbersGenerator.sortedRelations(puzzle.relations), puzzle.relations, label)
        XCTAssertEqual(NumbersSolver.countSolutions(size: n, givens: puzzle.givens, relations: puzzle.relations, limit: 2), 1, label)
        // The signs are needed: the givens alone leave more than one Latin square.
        XCTAssertEqual(NumbersSolver.countSolutions(size: n, givens: puzzle.givens, relations: [NumbersRelation](), limit: 2), 2, label)
        XCTAssertFalse(puzzle.relations.isEmpty, label)
    }

    func testGeneratedPuzzlesAreValidAndUnique() {
        for weekday in 0..<7 {
            for seed in ["numbers|2026-01-05", "numbers|2027-03-14", "a", "b"] {
                let puzzle = NumbersGenerator.generate(weekday: weekday, seed: seed)
                XCTAssertEqual(puzzle.size, NumbersGenerator.sizes[weekday])
                assertValid(puzzle, "\(weekday) \(seed)")
            }
        }
    }

    func testGenerationTime() {
        var weekday = 0
        while weekday < 7 {
            let start = Date()
            var round = 0
            while round < 5 {
                _ = NumbersGenerator.generate(weekday: weekday, seed: "time|\(round)")
                round += 1
            }
            let milliseconds = Int(Date().timeIntervalSince(start) * 1000.0) / 5
            print("NUMBERS TIMING weekday \(weekday) size \(NumbersGenerator.sizes[weekday]): \(milliseconds) ms per puzzle")
            XCTAssertLessThan(milliseconds, 5000)
            weekday += 1
        }
    }

    func testJSONRoundTripWithExactKeys() throws {
        let puzzle = NumbersPuzzle(size: 2, givens: [0, 2, 0, 0], relations: [NumbersRelation(lo: 0, hi: 1)],
                                   solution: [1, 2, 2, 1])
        let data = try JSONEncoder().encode(puzzle)
        let decoded = try JSONDecoder().decode(NumbersPuzzle.self, from: data)
        XCTAssertEqual(decoded, puzzle)

        let json = "{\"size\":2,\"givens\":[0,2,0,0],\"relations\":[{\"lo\":0,\"hi\":1}],\"solution\":[1,2,2,1]}"
        let parsed = try JSONDecoder().decode(NumbersPuzzle.self, from: json.data(using: String.Encoding.utf8)!)
        XCTAssertEqual(parsed, puzzle)

        let text = String(data: data, encoding: String.Encoding.utf8) ?? ""
        for key in ["\"size\"", "\"givens\"", "\"relations\"", "\"solution\"", "\"lo\"", "\"hi\""] {
            XCTAssertTrue(text.contains(key), key)
        }
    }
}

final class NumbersReasonerTests: XCTestCase {
    private func step(_ size: Int, _ grid: [Int], _ relations: [NumbersRelation], _ maxLevel: Int) -> HintStep? {
        return NumbersReasoner.step(size: size, relations: relations, grid: grid, maxLevel: maxLevel)
    }

    func testOnlyOneNumberFitsIsLevelOne() {
        // Row 2 is 1 2 _ _ with the third square smaller than the fourth: 4 is too big.
        var grid = Array(repeating: 0, count: 16)
        grid[4] = 1
        grid[5] = 2
        let found = step(4, grid, [NumbersRelation(lo: 6, hi: 7)], 1)
        XCTAssertEqual(found?.cells, [6])
        XCTAssertEqual(found?.values, [3])
        XCTAssertEqual(found?.because, [4, 5, 7])
        XCTAssertEqual(found?.level, 1)
        XCTAssertEqual(found?.isFix, false)
        XCTAssertEqual(found?.english, "Only 3 fits here: 1 and 2 are already in row 2 and 4 is too big for the sign.")
        XCTAssertEqual(found?.dutch, "Hier past alleen 3: 1 en 2 staan al in rij 2 en 4 is te groot door het teken.")
    }

    func testSignNextToAPlacedNumberIsLevelOne() {
        // The second square is smaller than the 3 on its left; 1 stands below it.
        var grid = Array(repeating: 0, count: 16)
        grid[0] = 3
        grid[5] = 1
        let found = step(4, grid, [NumbersRelation(lo: 1, hi: 0)], 1)
        XCTAssertEqual(found?.cells, [1])
        XCTAssertEqual(found?.values, [2])
        XCTAssertEqual(found?.because, [5, 0])
        XCTAssertEqual(found?.level, 1)
        XCTAssertEqual(found?.english, "Only 2 fits here: 3 is already in row 1, 1 in column 2 and 4 is too big for the sign.")
        XCTAssertEqual(found?.dutch, "Hier past alleen 2: 3 staat al in rij 1, 1 in kolom 2 en 4 is te groot door het teken.")
    }

    func testOnePlaceForANumberIsLevelOne() {
        // Row 1: columns 2 and 3 have a 4 already, the last square is smaller than the one below.
        var grid = Array(repeating: 0, count: 16)
        grid[5] = 4
        grid[10] = 4
        let found = step(4, grid, [NumbersRelation(lo: 3, hi: 7)], 1)
        XCTAssertEqual(found?.cells, [0])
        XCTAssertEqual(found?.values, [4])
        XCTAssertEqual(found?.because, [5, 10, 7])
        XCTAssertEqual(found?.level, 1)
        XCTAssertEqual(found?.english, "In row 1, 4 can only go here: in the other open squares the column already has a 4 or 4 is too big for a sign.")
        XCTAssertEqual(found?.dutch, "In rij 1 kan 4 alleen hier: in de andere open vakken staat al een 4 in de kolom of is 4 te groot door een teken.")
    }

    func testTheEndsOfAChainAreLevelOne() {
        // Four squares in a row, each smaller than the next: 1 can only be the first one.
        let chain = [NumbersRelation(lo: 0, hi: 1), NumbersRelation(lo: 1, hi: 2), NumbersRelation(lo: 2, hi: 3)]
        var grid = Array(repeating: 0, count: 16)
        let first = step(4, grid, chain, 1)
        XCTAssertEqual(first?.cells, [0])
        XCTAssertEqual(first?.values, [1])
        XCTAssertEqual(first?.level, 1)
        XCTAssertEqual(first?.because, [1, 2])
        XCTAssertEqual(first?.dutch, "In rij 1 kan 1 alleen hier: in de andere open vakken is 1 te klein door een teken.")
        // And 4 only the last one.
        grid[0] = 1
        let last = step(4, grid, chain, 1)
        XCTAssertEqual(last?.cells, [3])
        XCTAssertEqual(last?.values, [4])
        XCTAssertEqual(last?.english, "In row 1, 4 can only go here: in the other open squares 4 is too big for a sign.")
        // The middle two (2 and 3) take following the signs.
        grid[3] = 4
        XCTAssertNil(step(4, grid, chain, 1))
        let middle = step(4, grid, chain, 2)
        XCTAssertEqual(middle?.cells, [1])
        XCTAssertEqual(middle?.values, [2])
        XCTAssertEqual(middle?.level, 2)
        XCTAssertEqual(middle?.because, [2, 0])
        XCTAssertEqual(middle?.english, "The square on the right is at most 3 (follow the signs), so this one is at most 2. 1 is already in row 1: only 2 fits here.")
        XCTAssertEqual(middle?.dutch, "Het vak rechts is hoogstens 3 (volg de tekens), dus dit vak is hoogstens 2. 1 staat al in rij 1: hier past alleen 2.")
    }

    func testFollowingTheSignsIsLevelTwo() {
        // 5 wide, a chain down column 1: a < b < c, and 5 and 4 already in the row of c.
        // So c is at most 3, b at most 2 and a is 1.
        var grid = Array(repeating: 0, count: 25)
        grid[11] = 5
        grid[12] = 4
        let relations = [NumbersRelation(lo: 0, hi: 5), NumbersRelation(lo: 5, hi: 10)]
        XCTAssertNil(step(5, grid, relations, 1))
        let found = step(5, grid, relations, 2)
        XCTAssertEqual(found?.cells, [0])
        XCTAssertEqual(found?.values, [1])
        XCTAssertEqual(found?.level, 2)
        XCTAssertEqual(found?.because, [5])
        XCTAssertEqual(found?.english, "The square below is at most 2 (signs, row and column), so this one must be 1.")
        XCTAssertEqual(found?.dutch, "Het vak eronder is hoogstens 2 (tekens, rij en kolom), dus hier komt 1.")
    }

    func testANeighbourHeldUpByItsRowIsLevelTwo() {
        // 5 wide. The square below is 3 or 4 (1 and 2 stand in its row, a sign rules out 5),
        // this square is larger, and 5 stands in its own row: 4.
        var grid = Array(repeating: 0, count: 25)
        grid[6] = 5
        grid[11] = 1
        grid[12] = 2
        let relations = [NumbersRelation(lo: 10, hi: 5)]
        XCTAssertNil(step(5, grid, relations, 1))
        let found = step(5, grid, relations, 2)
        XCTAssertEqual(found?.cells, [5])
        XCTAssertEqual(found?.values, [4])
        XCTAssertEqual(found?.level, 2)
        XCTAssertEqual(found?.because, [10, 6])
        XCTAssertEqual(found?.english, "The square below is at least 3 (see its row and column), so this one is at least 4. 5 is already in row 2: only 4 fits here.")
        XCTAssertEqual(found?.dutch, "Het vak eronder is minstens 3 (zie zijn rij en kolom), dus dit vak is minstens 4. 5 staat al in rij 2: hier past alleen 4.")
    }

    func testOnePlaceAfterFollowingTheSignsIsLevelTwo() {
        // Row 1, the number 3: column 1 has one, column 3 has one, and the second square is
        // smaller than the one below it, which is at most 3 (a 4 stands in its row).
        var grid = Array(repeating: 0, count: 16)
        grid[4] = 4
        grid[8] = 3
        grid[14] = 3
        let relations = [NumbersRelation(lo: 1, hi: 5)]
        XCTAssertNil(step(4, grid, relations, 1))
        let found = step(4, grid, relations, 2)
        XCTAssertEqual(found?.cells, [3])
        XCTAssertEqual(found?.values, [3])
        XCTAssertEqual(found?.level, 2)
        XCTAssertEqual(found?.because, [8, 5, 1, 14])
        XCTAssertEqual(found?.english, "In row 1, 3 can only go here: in the other open squares the column already has a 3 or 3 is too big if you follow the signs.")
        XCTAssertEqual(found?.dutch, "In rij 1 kan 3 alleen hier: in de andere open vakken staat al een 3 in de kolom of is 3 te groot als je de tekens volgt.")
    }

    private let small = NumbersPuzzle(size: 3, givens: [0, 0, 0, 0, 3, 0, 0, 0, 0],
                                      relations: [NumbersRelation(lo: 0, hi: 1), NumbersRelation(lo: 1, hi: 2)],
                                      solution: [1, 2, 3, 2, 3, 1, 3, 1, 2])

    func testAMistakeThatBreaksARuleIsExplained() {
        // 3 in the square under the given 3... no: next to it, in row 2.
        var values = small.givens
        values[3] = 3
        let twice = NumbersReasoner.next(small, values: values)
        XCTAssertEqual(twice?.isFix, true)
        XCTAssertEqual(twice?.cells, [3])
        XCTAssertEqual(twice?.values, [2])
        XCTAssertEqual(twice?.because, [4])
        XCTAssertEqual(twice?.english, "With 3 here, row 2 has two 3s. It has to be 2 here.")
        XCTAssertEqual(twice?.dutch, "Met 3 hier staat er twee keer 3 in rij 2. Hier hoort 2.")
        // 3 above the given 3.
        values = small.givens
        values[1] = 3
        let column = NumbersReasoner.next(small, values: values)
        XCTAssertEqual(column?.english, "With 3 here, column 2 has two 3s. It has to be 2 here.")
        // The first square is smaller than the second: 3 is too big, also with the second open.
        values = small.givens
        values[0] = 3
        let sign = NumbersReasoner.next(small, values: values)
        XCTAssertEqual(sign?.isFix, true)
        XCTAssertEqual(sign?.cells, [0])
        XCTAssertEqual(sign?.values, [1])
        XCTAssertEqual(sign?.because, [1])
        XCTAssertEqual(sign?.english, "3 is too big here: the sign makes this square smaller than the square on the right. It has to be 1 here.")
        XCTAssertEqual(sign?.dutch, "3 is hier te groot: door het teken is dit vak kleiner dan het vak rechts. Hier hoort 1.")
        // A broken sign between two numbers.
        values = small.givens
        values[0] = 2
        values[1] = 2
        XCTAssertEqual(NumbersReasoner.next(small, values: values)?.because, [1])
        XCTAssertNil(NumbersReasoner.next(small, values: small.solution))
    }

    func testAMistakeThatBreaksNothingYetIsShownToGetStuck() {
        // 2 in the first square breaks no rule, but the second must then be 3 and the third
        // larger still.
        var values = small.givens
        values[0] = 2
        let found = NumbersReasoner.next(small, values: values)
        XCTAssertEqual(found?.isFix, true)
        XCTAssertEqual(found?.cells, [0])
        XCTAssertEqual(found?.values, [1])
        XCTAssertEqual(found?.because, [1])
        XCTAssertEqual(found?.english, "With 2 here, no number fits in the marked square any more. It has to be 1 here.")
        XCTAssertEqual(found?.dutch, "Met 2 hier past er in het gemarkeerde vak geen getal meer. Hier hoort 1.")
        // 1 in the last square of row 3: then row 1 has no place for 1 (its signs keep 1 in
        // the first square, and... ) — a number without a place.
        values = small.givens
        values[6] = 1
        let place = NumbersReasoner.next(small, values: values)
        XCTAssertEqual(place?.isFix, true)
        XCTAssertEqual(place?.cells, [6])
        XCTAssertEqual(place?.values, [3])
        XCTAssertEqual(place?.because, [0, 1, 2])
        XCTAssertEqual(place?.english, "With 1 here, 1 has no place left in row 1. It has to be 3 here.")
        XCTAssertEqual(place?.dutch, "Met 1 hier is er in rij 1 geen plek meer voor 1. Hier hoort 3.")
    }

    /// On the daily puzzles: every single wrong number on the opening board gets a repair
    /// with the right number; nearly all with a reason, some only after a few forced steps.
    func testMistakesOnDailyPuzzles() {
        var explained = 0
        var afterSteps = 0
        var bare = 0
        for weekday in 0..<7 {
            let puzzle = NumbersGenerator.generate(weekday: weekday, seed: "numbers|2026-11-27", edition: 2)
            for cell in 0..<puzzle.givens.count {
                if puzzle.givens[cell] != 0 { continue }
                for wrong in 1...puzzle.size {
                    if wrong == puzzle.solution[cell] { continue }
                    var values = puzzle.givens
                    values[cell] = wrong
                    let found = NumbersReasoner.next(puzzle, values: values)
                    XCTAssertEqual(found?.isFix, true)
                    XCTAssertEqual(found?.cells, [cell])
                    XCTAssertEqual(found?.values, [puzzle.solution[cell]])
                    XCTAssertTrue((found?.dutch.count ?? 999) <= 150, found?.dutch ?? "")
                    if found?.because.isEmpty ?? true { bare += 1 } else { explained += 1 }
                    if found?.english.contains("gets stuck") ?? false { afterSteps += 1 }
                }
            }
        }
        print("NUMBERS2 mistakes: explained \(explained), of which after forced steps \(afterSteps), bare \(bare)")
        XCTAssertTrue(afterSteps > 0)
        XCTAssertTrue(bare * 10 < explained)
    }

    func testNextNeverGivesUpOnAnOpenBoard() {
        // No signs, no givens: nothing to reason from, so the solution's number is shown.
        let solution = [1, 2, 3, 2, 3, 1, 3, 1, 2]
        let puzzle = NumbersPuzzle(size: 3, givens: Array(repeating: 0, count: 9), relations: [NumbersRelation](), solution: solution)
        let found = NumbersReasoner.next(puzzle, values: puzzle.givens)
        XCTAssertEqual(found?.cells, [0])
        XCTAssertEqual(found?.values, [1])
        XCTAssertEqual(found?.level, 3)
        XCTAssertEqual(found?.isFix, false)
        XCTAssertNil(NumbersReasoner.grade(size: 3, givens: puzzle.givens, relations: puzzle.relations, maxLevel: 2))
    }

    func testGradeRejectsAContradiction() {
        // Two equal givens in a row; and a square that would have to be below 1.
        XCTAssertNil(NumbersReasoner.grade(size: 2, givens: [1, 1, 0, 0], relations: [NumbersRelation](), maxLevel: 2))
        XCTAssertNil(NumbersReasoner.grade(size: 2, givens: [0, 1, 0, 0], relations: [NumbersRelation(lo: 0, hi: 1)], maxLevel: 2))
        let grade = NumbersReasoner.grade(size: 2, givens: [0, 0, 0, 0], relations: [NumbersRelation(lo: 0, hi: 1)], maxLevel: 1)
        XCTAssertEqual(grade, PuzzleGrade(level: 1, steps: 4, hardSteps: 0))
    }

    /// Every step the reasoner finds is forced, also on the older, harder puzzles: its number
    /// is the solution's. Where it is stuck, the test fills in a square itself.
    func testEveryStepIsRight() {
        for weekday in 0..<7 {
            for seed in ["numbers|2026-11-23", "numbers|2026-07-01", "q"] {
                let puzzle = NumbersGenerator.generate(weekday: weekday, seed: seed)
                var values = puzzle.givens
                var open = 0
                for value in values { if value == 0 { open += 1 } }
                while open > 0 {
                    if let found = NumbersReasoner.step(size: puzzle.size, relations: puzzle.relations, grid: values, maxLevel: 2) {
                        XCTAssertEqual(found.values[0], puzzle.solution[found.cells[0]], "\(weekday) \(seed) \(found.english)")
                        XCTAssertEqual(values[found.cells[0]], 0)
                        values[found.cells[0]] = puzzle.solution[found.cells[0]]
                    } else {
                        var index = 0
                        while values[index] != 0 { index += 1 }
                        values[index] = puzzle.solution[index]
                    }
                    open -= 1
                }
                XCTAssertEqual(values, puzzle.solution)
            }
        }
    }
}

final class NumbersEditionTwoTests: XCTestCase {
    func testOlderEditionsAreUnchanged() {
        for weekday in 0..<7 {
            XCTAssertEqual(NumbersGenerator.generate(weekday: weekday, seed: "numbers|2026-11-25", edition: 1),
                           NumbersGenerator.generate(weekday: weekday, seed: "numbers|2026-11-25"))
        }
    }

    func testDailyUsesTheEditionOfTheDay() {
        for day in [200, 400] {
            XCTAssertEqual(Daily.numbers(day: day),
                           NumbersGenerator.generate(weekday: PuzzleCalendar.weekday(day: day),
                                                     seed: PuzzleKind.numbers.seed(dateKey: PuzzleCalendar.dateKey(day: day)),
                                                     edition: PuzzleEdition.of(day: day)))
        }
        XCTAssertEqual(PuzzleEdition.of(day: 200), 1)
        XCTAssertEqual(PuzzleEdition.of(day: PuzzleEdition.logicalFromDay), 2)
    }

    func testLimitsPerWeekday() {
        XCTAssertEqual(Array(NumbersGenerator.logicalLevels[0..<7]), [1, 1, 2, 2, 2, 2, 2])
        XCTAssertEqual(Array(NumbersGenerator.logicalHard[0..<7]), [0, 0, 1, 2, 3, 6, 12])
    }

    /// Unique, and solved by following the hints from the givens, with no step above the
    /// weekday's level and no more hard steps than the weekday allows.
    func testReasonedOutAtTheWeekdayLevel() {
        for weekday in 0..<7 {
            for seed in ["numbers|2026-11-27", "numbers|2026-12-01", "numbers|2027-02-14", "x"] {
                let label = "\(weekday) \(seed)"
                let puzzle = NumbersGenerator.generate(weekday: weekday, seed: seed, edition: 2)
                let size = puzzle.size
                XCTAssertEqual(size, NumbersGenerator.sizes[weekday], label)
                XCTAssertTrue(NumbersRules.isSolved(puzzle, values: puzzle.solution), label)
                XCTAssertEqual(NumbersGenerator.sortedRelations(puzzle.relations), puzzle.relations, label)
                XCTAssertEqual(NumbersSolver.countSolutions(size: size, givens: puzzle.givens, relations: puzzle.relations, limit: 2), 1, label)
                let grade = NumbersReasoner.grade(size: size, givens: puzzle.givens, relations: puzzle.relations,
                                                  maxLevel: NumbersGenerator.logicalLevels[weekday])
                XCTAssertNotNil(grade, label)
                XCTAssertTrue((grade?.hardSteps ?? 99) <= NumbersGenerator.logicalHard[weekday], label)
                XCTAssertTrue((grade?.steps ?? 0) > size * size / 2, label)

                var values = puzzle.givens
                var hard = 0
                var guardCount = 0
                while let found = NumbersReasoner.next(puzzle, values: values), guardCount < 100 {
                    XCTAssertTrue(found.level <= NumbersGenerator.logicalLevels[weekday], label)
                    XCTAssertFalse(found.isFix, label)
                    XCTAssertEqual(found.cells.count, 1, label)
                    XCTAssertEqual(values[found.cells[0]], 0, label)
                    XCTAssertTrue(found.english.count > 20 && found.english.count <= 160, found.english)
                    XCTAssertTrue(found.dutch.count > 20 && found.dutch.count <= 160, found.dutch)
                    XCTAssertFalse(found.because.isEmpty, label)
                    XCTAssertFalse(found.because.contains(found.cells[0]), label)
                    if found.level > 1 { hard += 1 }
                    values[found.cells[0]] = found.values[0]
                    guardCount += 1
                }
                XCTAssertEqual(values, puzzle.solution, label)
                XCTAssertTrue(hard <= NumbersGenerator.logicalHard[weekday], label)
            }
        }
    }

    func testSameSeedGivesTheSamePuzzle() {
        XCTAssertEqual(NumbersGenerator.generate(weekday: 5, seed: "abc", edition: 2), NumbersGenerator.generate(weekday: 5, seed: "abc", edition: 2))
        XCTAssertNotEqual(NumbersGenerator.generate(weekday: 5, seed: "abc", edition: 2), NumbersGenerator.generate(weekday: 5, seed: "abd", edition: 2))
        XCTAssertNotEqual(NumbersGenerator.generate(weekday: 5, seed: "abc", edition: 2), NumbersGenerator.generate(weekday: 5, seed: "abc"))
    }

    /// Steps, steps above level 1 and time per weekday, over 20 seeds: printed, for the notes.
    func testStatsAndTime() {
        for weekday in 0..<7 {
            var steps = 0
            var hard = 0
            var givens = 0
            var signs = 0
            var worst = 0
            let start = Date()
            for round in 0..<20 {
                let one = Date()
                let puzzle = NumbersGenerator.generate(weekday: weekday, seed: "stats|\(round)", edition: 2)
                let micro = Int(Date().timeIntervalSince(one) * 1000000.0)
                if micro > worst { worst = micro }
                if let grade = NumbersReasoner.grade(size: puzzle.size, givens: puzzle.givens, relations: puzzle.relations, maxLevel: 2) {
                    steps += grade.steps
                    hard += grade.hardSteps
                }
                for value in puzzle.givens { if value != 0 { givens += 1 } }
                signs += puzzle.relations.count
            }
            let micro = Int(Date().timeIntervalSince(start) * 1000000.0) / 20
            print("NUMBERS2 weekday \(weekday): givens \(Double(givens) / 20.0) signs \(Double(signs) / 20.0) steps \(Double(steps) / 20.0) hard \(Double(hard) / 20.0) time \(micro) us worst \(worst) us")
            XCTAssertLessThan(micro, 2000000)
        }
    }

    private func check(_ weekday: Int, givens: [Int], relations: [Int]) {
        let seed = "numbers|2026-11-\(27 + weekday % 4)"
        let puzzle = NumbersGenerator.generate(weekday: weekday, seed: seed, edition: 2)
        XCTAssertEqual(puzzle.givens, givens, "\(weekday)")
        var flat = [Int]()
        for relation in puzzle.relations {
            flat.append(relation.lo)
            flat.append(relation.hi)
        }
        XCTAssertEqual(flat, relations, "\(weekday)")
    }

    /// Recorded from a Swift run; the same test runs in Kotlin through Skip, so both agree.
    /// Seeds `numbers|2026-11-27` … `-30`, by weekday mod 4. Relations as lo, hi, lo, hi, …
    /// Changing the generator or the reasoner's order of steps changes these values.
    func testFingerprints() {
        check(0, givens: [0, 0, 0, 0, 0, 0, 0, 0, 4, 0, 0, 0, 1, 0, 0, 3],
              relations: [0, 4, 1, 2, 2, 3, 2, 6, 5, 4, 10, 6, 12, 8, 12, 13])
        check(1, givens: [0, 0, 0, 3, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 2, 4],
              relations: [4, 0, 4, 8, 10, 6, 8, 9])
        check(2, givens: [0, 0, 0, 0, 3, 0, 4, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0],
              relations: [3, 4, 3, 8, 6, 5, 6, 11, 12, 7, 10, 11, 16, 11, 13, 14, 19, 24, 20, 21])
        check(3, givens: [0, 0, 0, 5, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
              relations: [1, 0, 7, 2, 7, 12, 9, 8, 12, 11, 16, 15, 18, 17, 18, 19, 18, 23, 21, 20, 22, 21, 23, 22])
        check(4, givens: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
              relations: [2, 7, 8, 3, 6, 5, 7, 8, 13, 8, 11, 10, 10, 15, 11, 12, 11, 16, 12, 17, 21, 22])
        check(5, givens: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
                          0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 5, 0, 0, 0, 0, 0],
              relations: [2, 1, 1, 7, 3, 9, 5, 4, 5, 11, 19, 13, 14, 15, 20, 14, 16, 17, 18, 24, 20, 21, 24, 25,
                          27, 26, 28, 27, 27, 33, 35, 29, 31, 30, 32, 31])
        check(6, givens: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
                          0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
              relations: [0, 6, 3, 9, 5, 4, 4, 10, 6, 12, 13, 7, 16, 15, 17, 16, 19, 20, 20, 21, 21, 22, 21, 27,
                          22, 23, 23, 29, 24, 30, 32, 26, 28, 34])
    }
}
