import XCTest
@testable import PibblesCore

final class BlocksReasonerTests: XCTestCase {
    private func empty(_ puzzle: Puzzle) -> [Int?] {
        var positions = [Int?]()
        for _ in puzzle.pieces { positions.append(nil) }
        return positions
    }

    /// The step the reasoner takes on an empty board with these numbers.
    private func first(size: Int, pieces: [String], rows: [Int], cols: [Int], maxLevel: Int) -> BlocksFound? {
        let tables = BlocksTables(size: size, pieces: pieces)
        let state = BlocksState(occupied: 0, rowsLeft: BlocksReasoner.pack(rows), colsLeft: BlocksReasoner.pack(cols),
                                copies: tables.total)
        return BlocksReasoner.step(tables, state, maxLevel: maxLevel)
    }

    // MARK: Techniques

    func testOnlySpot() {
        // The long block only fits in row 1.
        let puzzle = Puzzle(size: 4, pieces: ["I4"], rows: [0, 4, 0, 0], cols: [1, 1, 1, 1], solution: [4], attempts: 0, nodes: 0)
        let step = BlocksReasoner.next(puzzle, positions: empty(puzzle))
        XCTAssertEqual(step?.cells, [0])
        XCTAssertEqual(step?.values, [4])
        XCTAssertEqual(step?.level, 1)
        XCTAssertEqual(step?.isFix, false)
        XCTAssertEqual(step?.dutch, "Dit blok past nog maar op één plek zonder een rij of kolom te vol te maken.")
    }

    func testTwoEqualBlocksWithTwoSpots() {
        // Two I2 in rows 0 and 2, columns 0-1: two spots for two blocks.
        let puzzle = Puzzle(size: 4, pieces: ["I2", "I2"], rows: [2, 0, 2, 0], cols: [2, 2, 0, 0], solution: [0, 8], attempts: 0, nodes: 0)
        let step = BlocksReasoner.next(puzzle, positions: empty(puzzle))
        XCTAssertEqual(step?.cells, [0])
        XCTAssertEqual(step?.values, [0])
        XCTAssertEqual(step?.level, 1)
        // The second one follows, on the other spot.
        let second = BlocksReasoner.next(puzzle, positions: [0, nil])
        XCTAssertEqual(second?.cells, [1])
        XCTAssertEqual(second?.values, [8])
        // A piece on the spot of its twin is right too.
        let swapped = BlocksReasoner.next(puzzle, positions: [8, nil])
        XCTAssertEqual(swapped?.isFix, false)
        XCTAssertEqual(swapped?.cells, [1])
        XCTAssertEqual(swapped?.values, [0])
    }

    func testOnlyBlock() {
        // Numbers for one step only. The I2 has three spots in row 0, the I3v two in
        // column 3 (rows 0-2 or 1-3). Row 3 needs 1 and only the I3v reaches it, from rows 1-3.
        let found = first(size: 4, pieces: ["I2", "I3v"], rows: [2, 1, 1, 1], cols: [1, 1, 1, 3], maxLevel: 1)
        XCTAssertEqual(found?.technique, BlocksReasoner.onlyBlock)
        XCTAssertEqual(found?.shape, 1)
        XCTAssertEqual(found?.line, 3)
        XCTAssertEqual(found?.need, 1)
        guard let found else { return }
        let tables = BlocksTables(size: 4, pieces: ["I2", "I3v"])
        XCTAssertEqual(tables.tables[1].positions[found.option], 7)
        let step = BlocksReasoner.hintStep(tables, found, piece: 1)
        XCTAssertEqual(step.cells, [1])
        XCTAssertEqual(step.values, [7])
        XCTAssertEqual(step.because, [12, 13, 14, 15])
        XCTAssertEqual(step.level, 1)
        XCTAssertEqual(step.dutch, "Rij 4 heeft nog 1 vak nodig en alleen dit blok kan daar nog komen. Dat lukt alleen op deze plek.")
    }

    func testCount() {
        // Row 0 needs 3. The I2v can give it 1 at most, so the I3 gives at least 2: of its
        // spots (row 0 fills 3, rows 1 and 2 fill none) only row 0, columns 0-2, does.
        let found = first(size: 4, pieces: ["I3", "I2v"], rows: [3, 3, 3, 0], cols: [2, 2, 2, 0], maxLevel: 1)
        XCTAssertEqual(found?.technique, BlocksReasoner.lineCount)
        XCTAssertEqual(found?.shape, 0)
        XCTAssertEqual(found?.line, 0)
        XCTAssertEqual(found?.need, 3)
        XCTAssertEqual(found?.others, 1)
    }

    func testLookAheadIsLevelTwo() {
        // Wednesday of edition 2 opens with a look ahead on a block with few spots.
        guard let puzzle = PuzzleGenerator.generate(weekday: 2, seed: "2026-12-02", edition: 2) else {
            XCTFail("no puzzle")
            return
        }
        XCTAssertNil(BlocksReasoner.grade(size: puzzle.size, pieces: puzzle.pieces, rows: puzzle.rows, cols: puzzle.cols, maxLevel: 1))
        let grade = BlocksReasoner.grade(size: puzzle.size, pieces: puzzle.pieces, rows: puzzle.rows, cols: puzzle.cols, maxLevel: 2, widest: 6)
        XCTAssertEqual(grade?.level, 2)
        XCTAssertEqual(grade?.hardSteps, 1)
        XCTAssertNil(BlocksReasoner.grade(size: puzzle.size, pieces: puzzle.pieces, rows: puzzle.rows, cols: puzzle.cols, maxLevel: 2, widest: 1))
    }

    #if !SKIP
    /// Every technique shows up on generated boards, and what its words claim is true when
    /// counted again here, square by square. Swift only: the check leans on collection
    /// calls Skip does not have, and the reasoner itself runs in Kotlin in the other tests.
    func testEveryTechniqueIsHonest() {
        var seen = Array(repeating: 0, count: 8)
        for weekday in 0..<7 {
            for number in 0..<12 {
                guard let puzzle = PuzzleGenerator.generate(weekday: weekday, seed: "honest-\(number)", edition: 2) else {
                    XCTFail("no puzzle")
                    continue
                }
                let size = puzzle.size
                let tables = BlocksTables(size: size, pieces: puzzle.pieces)
                var state = BlocksState(occupied: 0, rowsLeft: BlocksReasoner.pack(puzzle.rows),
                                        colsLeft: BlocksReasoner.pack(puzzle.cols), copies: tables.total)
                var filled = Array(repeating: false, count: size * size)
                var rowsLeft = puzzle.rows
                var colsLeft = puzzle.cols
                var left = puzzle.pieces
                while !left.isEmpty {
                    guard let found = BlocksReasoner.step(tables, state, maxLevel: 2) else {
                        XCTFail("stuck on \(puzzle)")
                        break
                    }
                    seen[found.technique] += 1
                    let key = tables.keys[found.shape]
                    let position = tables.tables[found.shape].positions[found.option]
                    // The move is the one of the solution.
                    var inSolution = false
                    for index in 0..<puzzle.pieces.count {
                        if puzzle.pieces[index] == key && puzzle.solution[index] == position { inSolution = true }
                    }
                    XCTAssertTrue(inSolution)

                    // Spots per block that is still to place, counted the slow way.
                    var keys = [String]()
                    for other in left { if !keys.contains(other) { keys.append(other) } }
                    var spots = [String: [Int]]()
                    for other in keys {
                        var list = [Int]()
                        for spot in 0..<(size * size) {
                            let cells = PuzzleRules.cells(shapeKey: other, position: spot, size: size)
                            if cells.isEmpty { continue }
                            var rows = rowsLeft
                            var cols = colsLeft
                            var fits = true
                            for square in cells {
                                if filled[square] { fits = false }
                                rows[square / size] -= 1
                                cols[square % size] -= 1
                            }
                            if rows.contains(where: { value in value < 0 }) || cols.contains(where: { value in value < 0 }) { fits = false }
                            if fits { list.append(spot) }
                        }
                        spots[other] = list
                    }
                    let mine = spots[key] ?? [Int]()
                    let copies = left.filter { other in other == key }.count
                    XCTAssertTrue(mine.contains(position))
                    let line = BlocksReasoner.lineSquares(size: size, line: max(0, found.line < size * 2 ? found.line : 0))
                    func fills(_ shapeKey: String, _ spot: Int) -> Int {
                        return PuzzleRules.cells(shapeKey: shapeKey, position: spot, size: size).filter { square in line.contains(square) }.count
                    }
                    if found.technique == BlocksReasoner.onlySpot {
                        XCTAssertEqual(mine.count, copies)
                    } else if found.technique == BlocksReasoner.onlyBlock {
                        for other in left where other != key {
                            for spot in spots[other] ?? [Int]() { XCTAssertEqual(fills(other, spot), 0) }
                        }
                        XCTAssertEqual(mine.filter { spot in fills(key, spot) >= found.need }, [position])
                    } else if found.technique == BlocksReasoner.lineCount {
                        var others = 0
                        var skipped = false
                        for other in left {
                            if other == key && !skipped {
                                skipped = true
                                continue
                            }
                            others += (spots[other] ?? [Int]()).map { spot in fills(other, spot) }.max() ?? 0
                        }
                        XCTAssertEqual(others, found.others)
                        XCTAssertTrue(others > 0 && others < found.need)
                        XCTAssertEqual(mine.filter { spot in fills(key, spot) >= found.need - others }, [position])
                    } else if found.technique == BlocksReasoner.fullLine {
                        var reachable = [Int]()
                        for square in line {
                            var reached = false
                            for other in keys {
                                for spot in spots[other] ?? [Int]() {
                                    if PuzzleRules.cells(shapeKey: other, position: spot, size: size).contains(square) {
                                        reached = true
                                        if square == found.square { XCTAssertEqual(other, key) }
                                    }
                                }
                            }
                            if reached { reachable.append(square) }
                        }
                        XCTAssertEqual(reachable.count, found.need)
                        XCTAssertTrue(reachable.contains(found.square))
                        XCTAssertEqual(mine.filter { spot in PuzzleRules.cells(shapeKey: key, position: spot, size: size).contains(found.square) }, [position])
                    } else if found.technique == BlocksReasoner.lookAhead {
                        XCTAssertEqual(found.spots, mine.count)
                        XCTAssertTrue(mine.count > copies)
                    }
                    let lineNeed = found.line >= 0 && found.line < size ? rowsLeft[found.line]
                        : (found.line >= size && found.line < size * 2 ? colsLeft[found.line - size] : 0)
                    if found.technique >= BlocksReasoner.onlyBlock && found.technique <= BlocksReasoner.lineSum {
                        XCTAssertEqual(found.need, lineNeed)
                    }

                    // The words fit a hint box.
                    let words = BlocksReasoner.hintStep(tables, found, piece: 0)
                    XCTAssertTrue(words.english.count <= 150, words.english)
                    XCTAssertTrue(words.dutch.count <= 150, words.dutch)

                    for square in PuzzleRules.cells(shapeKey: key, position: position, size: size) {
                        filled[square] = true
                        rowsLeft[square / size] -= 1
                        colsLeft[square % size] -= 1
                    }
                    if let index = left.firstIndex(of: key) { left.remove(at: index) }
                    state = BlocksReasoner.place(tables, state, shape: found.shape, option: found.option)
                }
            }
        }
        for technique in BlocksReasoner.onlySpot...BlocksReasoner.lookAhead {
            XCTAssertTrue(seen[technique] > 0, "technique \(technique) never used")
        }
    }
    #endif

    func testBlockedSeesALineThatCannotBeMade() {
        // One I2 left; row 0 needs 1: the block would always fill 2 or 0 of it.
        let tables = BlocksTables(size: 4, pieces: ["I2"])
        let state = BlocksState(occupied: 0, rowsLeft: BlocksReasoner.pack([1, 0, 0, 0]),
                                colsLeft: BlocksReasoner.pack([1, 0, 0, 0]), copies: [1])
        XCTAssertEqual(BlocksReasoner.blocked(tables, state), BlocksReasoner.blockedPiece)
        // Row 1 needs 3 and a single I2 never gives that.
        let short = BlocksState(occupied: 0, rowsLeft: BlocksReasoner.pack([0, 3, 0, 0]),
                                colsLeft: BlocksReasoner.pack([1, 1, 1, 0]), copies: [1])
        XCTAssertEqual(BlocksReasoner.blocked(tables, short), 1)
        // Two I2v next to each other give row 0 its 2.
        let pair = BlocksTables(size: 4, pieces: ["I2v", "I2v"])
        let fine = BlocksState(occupied: 0, rowsLeft: BlocksReasoner.pack([2, 2, 0, 0]),
                               colsLeft: BlocksReasoner.pack([2, 2, 0, 0]), copies: [2])
        XCTAssertEqual(BlocksReasoner.blocked(pair, fine), -1)
    }

    // MARK: Mistakes

    func testAWrongBlockInAFullLineIsNamedWithTheNumbers() {
        // Monday "d0": I4v at 0, I4 at 21, I4v at 2, L3d at 8 on a 5 × 5 board.
        let puzzle = Puzzle(size: 5, pieces: ["I4v", "I4", "I4v", "L3d"], rows: [2, 3, 4, 2, 4], cols: [4, 1, 5, 2, 3],
                            solution: [0, 21, 2, 8], attempts: 1, nodes: 9)
        // The I4 in row 0 gives that row 4 squares where 2 are allowed.
        let step = BlocksReasoner.next(puzzle, positions: [nil, 0, nil, nil])
        XCTAssertEqual(step?.isFix, true)
        XCTAssertEqual(step?.cells, [1])
        XCTAssertEqual(step?.values, [-1])
        XCTAssertEqual(step?.because, [0, 1, 2, 3, 4])
        XCTAssertEqual(step?.english, "Row 1 now has 4 filled squares but may have only 2. This block has to move.")
        XCTAssertEqual(step?.dutch, "Rij 1 heeft nu 4 gevulde vakken, maar mag er maar 2 hebben. Dit blok moet weg.")
    }

    func testAWrongBlockThatBreaksNothingYetGetsAProof() {
        let puzzle = Puzzle(size: 5, pieces: ["I4v", "I4", "I4v", "L3d"], rows: [2, 3, 4, 2, 4], cols: [4, 1, 5, 2, 3],
                            solution: [0, 21, 2, 8], attempts: 1, nodes: 9)
        // An I4v in column 0 one row too low (rows 1-4): no number is passed yet.
        let positions: [Int?] = [5, nil, nil, nil]
        XCTAssertEqual(PuzzleRules.counts(puzzle, positions: positions).cols, [4, 0, 0, 0, 0])
        XCTAssertEqual(PuzzleRules.counts(puzzle, positions: positions).rows, [0, 1, 1, 1, 1])
        let step = BlocksReasoner.next(puzzle, positions: positions)
        XCTAssertEqual(step?.isFix, true)
        XCTAssertEqual(step?.cells, [0])
        XCTAssertEqual(step?.values, [-1])
        XCTAssertTrue((step?.level ?? 3) < 3)
        XCTAssertTrue(step?.english.hasPrefix("With this block here") ?? false, step?.english ?? "")
        XCTAssertTrue(step?.dutch.hasPrefix("Met dit blok hier") ?? false, step?.dutch ?? "")
    }

    /// Every wrong single placement on generated puzzles gets a reason; the bare "not
    /// right" is the rare exception.
    func testWrongPlacementsAreExplained() {
        var explained = 0
        var bare = 0
        var lines = 0
        for weekday in 0..<7 {
            guard let puzzle = PuzzleGenerator.generate(weekday: weekday, seed: "wrong", edition: 2) else { continue }
            for piece in 0..<puzzle.pieces.count {
                for spot in 0..<(puzzle.size * puzzle.size) {
                    if !PuzzleRules.fits(shapeKey: puzzle.pieces[piece], position: spot, size: puzzle.size) { continue }
                    var right = false
                    for index in 0..<puzzle.pieces.count {
                        if puzzle.pieces[index] == puzzle.pieces[piece] && puzzle.solution[index] == spot { right = true }
                    }
                    if right { continue }
                    var positions = empty(puzzle)
                    positions[piece] = spot
                    let step = BlocksReasoner.next(puzzle, positions: positions)
                    XCTAssertEqual(step?.isFix, true)
                    XCTAssertEqual(step?.cells, [piece])
                    XCTAssertEqual(step?.values, [-1])
                    if step?.level == 3 { bare += 1 } else { explained += 1 }
                    // A proof that ends at a row or column marks its squares.
                    if step?.because.count == puzzle.size && (step?.english.hasPrefix("With this block here") ?? false) { lines += 1 }
                    XCTAssertTrue((step?.dutch.count ?? 0) <= 150)
                }
            }
        }
        XCTAssertTrue(explained > 0)
        XCTAssertTrue(lines > 0)
        XCTAssertTrue(bare * 20 <= explained, "\(bare) bare against \(explained) explained")
    }

    // MARK: Whole puzzles

    private func follow(_ puzzle: Puzzle, from start: [Int?], maxLevel: Int) -> Int {
        var positions = start
        var hard = 0
        var count = 0
        while let step = BlocksReasoner.next(puzzle, positions: positions), count < 40 {
            XCTAssertFalse(step.isFix)
            XCTAssertTrue(step.level <= maxLevel, "level \(step.level) on \(puzzle)")
            XCTAssertTrue(PuzzleRules.canPlace(puzzle, piece: step.cells[0], position: step.values[0], positions: positions))
            positions[step.cells[0]] = step.values[0]
            if step.level > 1 { hard += 1 }
            count += 1
        }
        XCTAssertTrue(PuzzleRules.isSolved(puzzle, positions: positions))
        return hard
    }

    func testEditionTwoIsReasonedOutAtTheWeekdayLevel() {
        for weekday in 0..<7 {
            let level = WeekSchedule.level(weekday: weekday)
            for seed in ["2026-11-27", "2026-12-01", "x", "y", "z"] {
                guard let puzzle = PuzzleGenerator.generate(weekday: weekday, seed: seed, edition: 2) else {
                    XCTFail("no puzzle for weekday \(weekday), seed \(seed)")
                    continue
                }
                XCTAssertEqual(puzzle.size, level.size)
                XCTAssertEqual(puzzle.pieces.count, level.pieceCount)
                // The rules of HANDOFF.md still hold.
                for key in puzzle.pieces {
                    XCTAssertTrue(puzzle.pieces.filter { other in other == key }.count <= 2)
                }
                let emptyLines = (puzzle.rows + puzzle.cols).filter { value in value == 0 }.count
                XCTAssertTrue(emptyLines <= (level.pieceCount < 5 ? 1 : 0))
                var solution = [Int?]()
                for position in puzzle.solution { solution.append(position) }
                XCTAssertTrue(PuzzleRules.isSolved(puzzle, positions: solution))
                // Exactly one solution.
                let result = Solver.countSolutions(size: puzzle.size, shapeKeys: puzzle.pieces, rows: puzzle.rows,
                                                   cols: puzzle.cols, limit: 2, budget: 5000000)
                XCTAssertEqual(result.count, 1)
                XCTAssertFalse(result.exhausted)
                // The grade is within the weekday's limits.
                let grade = BlocksReasoner.grade(size: puzzle.size, pieces: puzzle.pieces, rows: puzzle.rows, cols: puzzle.cols,
                                                 maxLevel: PuzzleGenerator.logicalLevels[weekday],
                                                 widest: PuzzleGenerator.logicalWidest[weekday])
                XCTAssertNotNil(grade)
                XCTAssertTrue((grade?.hardSteps ?? 99) <= PuzzleGenerator.logicalMaxHard[weekday])
                XCTAssertTrue((grade?.hardSteps ?? -1) >= PuzzleGenerator.logicalMinHard[weekday])
                // Following the hints from the empty board solves it, never above the level.
                let hard = follow(puzzle, from: empty(puzzle), maxLevel: PuzzleGenerator.logicalLevels[weekday])
                XCTAssertTrue(hard <= PuzzleGenerator.logicalMaxHard[weekday])
            }
        }
    }

    /// With some right blocks already down, in any order, the hints still never guess.
    func testHintsFromAPartialBoardNeverGuess() {
        let random = SeededRandom(seed: 7)
        for weekday in 0..<7 {
            for seed in ["p1", "p2", "p3"] {
                guard let puzzle = PuzzleGenerator.generate(weekday: weekday, seed: seed, edition: 2) else { continue }
                for _ in 0..<6 {
                    var positions = empty(puzzle)
                    for piece in 0..<puzzle.pieces.count {
                        if random.nextInt(2) == 0 { positions[piece] = puzzle.solution[piece] }
                    }
                    _ = follow(puzzle, from: positions, maxLevel: 2)
                }
            }
        }
    }

    func testEditionOneStillGetsAHintForEveryMove() {
        // Sunday "d0" of the first edition: not made for the reasoner, so level 3 may come.
        guard let puzzle = PuzzleGenerator.generate(weekday: 6, seed: "d0", edition: 1) else {
            XCTFail("no puzzle")
            return
        }
        XCTAssertEqual(puzzle.pieces, ["J4c", "I4v", "T4d", "L3d", "S4a", "I3", "S4a", "I3"])
        _ = follow(puzzle, from: empty(puzzle), maxLevel: 3)
    }

    func testSolvedBoardHasNoNextStep() {
        let puzzle = Puzzle(size: 4, pieces: ["I4"], rows: [0, 4, 0, 0], cols: [1, 1, 1, 1], solution: [4], attempts: 0, nodes: 0)
        let done: [Int?] = [4]
        XCTAssertNil(BlocksReasoner.next(puzzle, positions: done))
        XCTAssertNil(BlocksReasoner.next(puzzle, positions: [Int?]()))
    }

    func testGradeRefusesWhatItCannotReason() {
        // Two solutions: the I2 fits in row 0 and in row 1.
        XCTAssertNil(BlocksReasoner.grade(size: 2, pieces: ["I2"], rows: [1, 1], cols: [1, 1], maxLevel: 2))
        XCTAssertNil(BlocksReasoner.grade(size: 9, pieces: ["I2"], rows: [2], cols: [1, 1], maxLevel: 2))
        let grade = BlocksReasoner.grade(size: 4, pieces: ["I4"], rows: [0, 4, 0, 0], cols: [1, 1, 1, 1], maxLevel: 1)
        XCTAssertEqual(grade, PuzzleGrade(level: 1, steps: 1, hardSteps: 0))
    }

    // MARK: Generator

    func testEditionOneIsThePrototypePuzzle() {
        let level = WeekSchedule.level(weekday: 3)
        XCTAssertEqual(PuzzleGenerator.generate(weekday: 3, seed: "d0", edition: 1),
                       PuzzleGenerator.generate(level: level, seed: "d0"))
    }

    private func fingerprint(_ weekday: Int, pieces: [String], rows: [Int], cols: [Int], solution: [Int]) {
        let puzzle = PuzzleGenerator.generate(weekday: weekday, seed: "2026-11-27", edition: 2)
        XCTAssertEqual(puzzle?.pieces, pieces)
        XCTAssertEqual(puzzle?.rows, rows)
        XCTAssertEqual(puzzle?.cols, cols)
        XCTAssertEqual(puzzle?.solution, solution)
    }

    /// Recorded on 26 November 2026; the Kotlin translation must give the same.
    func testEditionTwoFingerprint() {
        fingerprint(0, pieces: ["O4", "L4c", "J4b", "I3"], rows: [1, 3, 4, 3, 4], cols: [1, 3, 5, 2, 4],
                    solution: [11, 13, 2, 20])
        fingerprint(1, pieces: ["L4a", "T4a", "L4d", "I2v", "L3d"], rows: [2, 5, 4, 4, 2], cols: [4, 4, 4, 4, 1],
                    solution: [0, 7, 10, 1, 17])
        fingerprint(2, pieces: ["O4", "I4", "L4d", "L3d", "I3v"], rows: [1, 3, 5, 3, 3, 3], cols: [1, 5, 4, 3, 4, 1],
                    solution: [25, 14, 1, 12, 22])
        fingerprint(3, pieces: ["Z4a", "L3d", "I4v", "L3c", "I3v", "I4"], rows: [3, 3, 4, 4, 1, 6], cols: [5, 5, 2, 4, 4, 1],
                    solution: [14, 24, 0, 3, 7, 32])
        fingerprint(4, pieces: ["L3b", "J4d", "O4", "L4b", "O4", "J4b", "I2"], rows: [5, 5, 4, 1, 5, 5], cols: [4, 4, 4, 2, 5, 6],
                    solution: [7, 15, 4, 0, 28, 24, 26])
        fingerprint(5, pieces: ["I3v", "L4d", "L3a", "I2v", "J4b", "I2", "I2v"], rows: [3, 4, 2, 3, 6, 2], cols: [2, 5, 2, 1, 4, 6],
                    solution: [5, 21, 1, 13, 18, 34, 4])
        fingerprint(6, pieces: ["J4a", "L3d", "J4a", "I2v", "I4v", "I2v", "L3c", "J4d"], rows: [4, 4, 1, 6, 5, 6], cols: [6, 5, 2, 5, 3, 5],
                    solution: [18, 26, 22, 5, 6, 3, 0, 20])
    }

    func testDailyUsesTheEditionOfTheDay() {
        let start = PuzzleEdition.logicalFromDay
        XCTAssertEqual(PuzzleEdition.of(day: start), 2)
        let key = PuzzleKind.blocks.seed(dateKey: PuzzleCalendar.dateKey(day: start))
        XCTAssertEqual(Daily.blocks(day: start), PuzzleGenerator.generate(weekday: PuzzleCalendar.weekday(day: start), seed: key, edition: 2))
        let before = start - 1
        let keyBefore = PuzzleKind.blocks.seed(dateKey: PuzzleCalendar.dateKey(day: before))
        XCTAssertEqual(Daily.blocks(day: before),
                       PuzzleGenerator.generate(level: WeekSchedule.level(weekday: PuzzleCalendar.weekday(day: before)), seed: keyBefore))
    }
}
