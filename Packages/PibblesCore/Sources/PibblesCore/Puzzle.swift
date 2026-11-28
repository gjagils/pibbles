import Foundation

/// A puzzle: the player drags the `pieces` onto a `size` × `size` board until every
/// row and column holds the number of filled squares given in `rows` and `cols`.
public struct Puzzle: Hashable, Codable, Sendable {
    public let size: Int
    /// Shape keys (`ShapeCatalog`), in the order the player gets them.
    public let pieces: [String]
    public let rows: [Int]
    public let cols: [Int]
    /// Per piece the position (row × size + col) of the top left corner of its bounding box.
    public let solution: [Int]
    /// How many boards the generator tried, and how much work the solver did. Not in JSON.
    public var attempts: Int = 0
    public var nodes: Int = 0

    enum CodingKeys: String, CodingKey {
        case size, pieces, rows, cols, solution
    }

    public init(size: Int, pieces: [String], rows: [Int], cols: [Int], solution: [Int],
                attempts: Int, nodes: Int) {
        self.size = size
        self.pieces = pieces
        self.rows = rows
        self.cols = cols
        self.solution = solution
        self.attempts = attempts
        self.nodes = nodes
    }
}

public enum PuzzleGenerator {
    static let maxAttempts = 20000
    static let placementTries = 40
    static let solverBudget = 60000

    /// Lays down random pieces, derives the numbers and accepts the board only when the
    /// solver proves there is exactly one solution. The same level and seed always give
    /// the same puzzle, also in `prototype/logic.js`.
    public static func generate(level: Level, seed: String) -> Puzzle? {
        let size = level.size
        let random = SeededRandom(seed: StringHash.fnv1a("\(size)x\(level.pieceCount)|\(seed)"))
        var attempt = 0
        while attempt < maxAttempts {
            attempt += 1
            guard let board = randomBoard(level: level, random: random) else { continue }
            let result = Solver.countSolutions(size: size, shapeKeys: board.pieces, rows: board.rows, cols: board.cols,
                                               limit: 2, budget: solverBudget)
            if result.count == 1 && !result.exhausted {
                return Puzzle(size: size, pieces: board.pieces, rows: board.rows, cols: board.cols, solution: board.solution,
                              attempts: attempt, nodes: result.nodes)
            }
        }
        return nil
    }

    // MARK: Edition 2

    /// Edition 2, per weekday Monday … Sunday: the hardest step the reasoner may need, how
    /// many steps above level 1 a puzzle has at least and at most, and how many spots a
    /// block may have when the player has to look ahead for it.
    static let logicalLevels: [Int] = [1, 1, 2, 2, 2, 2, 2,
        1, 1, 2, 2, 2, 2, 2]
    static let logicalMinHard: [Int] = [0, 0, 0, 0, 0, 1, 2,
        0, 0, 0, 0, 0, 0, 0]
    static let logicalMaxHard: [Int] = [0, 0, 1, 1, 2, 3, 8,
        0, 0, 1, 1, 2, 2, 3]
    static let logicalWidest: [Int] = [64, 64, 6, 6, 10, 12, 64,
        64, 64, 6, 6, 10, 10, 12]
    static let logicalSmallFrom = 6
    static let logicalTries = 200000
    static let logicalPatience = 1500

    /// The puzzle of a weekday (Monday is 0). Edition 1 is `generate(level:seed:)`, the
    /// puzzle the prototype gives too.
    ///
    /// Edition 2 only gives puzzles that `BlocksReasoner` solves step by step within the
    /// weekday's level: no guessing needed. Random full boards are almost never like that,
    /// so the generator grows one: it starts empty and keeps adding a random block (three
    /// times out of four) or swapping one for another, and keeps a change only when the
    /// reasoner still solves the whole board. Swift and Kotlin only; the prototype does
    /// not know edition 2.
    public static func generate(weekday: Int, seed: String, edition: Int) -> Puzzle? {
        let level = WeekSchedule.level(weekday: weekday, edition: edition)
        if edition < 2 { return generate(level: level, seed: seed) }
        let day = ((weekday % 7) + 7) % 7
        let setting = day + (edition >= 3 ? 7 : 0)
        let size = level.size
        let shapes = ShapeCatalog.all
        let random = SeededRandom(seed: StringHash.fnv1a("blocks2|\(day)|\(seed)"))
        var tables = [Placements]()
        for shape in shapes { tables.append(Placements(shape: shape, size: size)) }
        let none: Int64 = 0
        var keys = [String]()
        var positions = [Int]()
        var masks = [Int64]()
        var tries = 0
        var idle = 0
        while tries < logicalTries {
            tries += 1
            idle += 1
            if idle > logicalPatience {
                // Nothing fits any more: start again from the empty board.
                keys = [String]()
                positions = [Int]()
                masks = [Int64]()
                idle = 0
            }
            let grow = keys.count < level.pieceCount && (keys.isEmpty || random.nextInt(4) > 0)
            let index = grow ? keys.count : random.nextInt(keys.count)
            // On a board that is filling up, half of the draws are for a small block (the
            // first eight shapes have two or three squares): a large one rarely still fits.
            let small = index >= logicalSmallFrom && random.nextInt(2) == 0
            let number = random.nextInt(small ? 8 : shapes.count)
            let shape = shapes[number]
            // Fewer two-square pieces: they make a puzzle loose.
            if !small && shape.cells.count < 3 && random.next() < 0.6 { continue }
            let row = random.nextInt(size - shape.height + 1)
            let col = random.nextInt(size - shape.width + 1)
            let position = row * size + col
            if !grow && shape.key == keys[index] && position == positions[index] { continue }
            // Bit masks: nearly every draw lands on another block, so this test must be cheap.
            let wanted = tables[number].masks[row * (size - shape.width + 1) + col]
            var taken: Int64 = 0
            var piece = 0
            while piece < masks.count {
                if piece != index { taken = taken | masks[piece] }
                piece += 1
            }
            if (taken & wanted) != none { continue }
            var nextKeys = keys
            var nextPositions = positions
            if grow {
                nextKeys.append(shape.key)
                nextPositions.append(position)
            } else {
                nextKeys[index] = shape.key
                nextPositions[index] = position
            }
            let complete = nextKeys.count == level.pieceCount
            guard let next = finished(level: level, keys: nextKeys, positions: nextPositions, complete: complete) else { continue }
            let reached = BlocksReasoner.progress(size: size, pieces: next.pieces, rows: next.rows, cols: next.cols,
                                                  maxLevel: logicalLevels[setting], widest: logicalWidest[setting])
            if reached.steps < nextKeys.count || reached.hardSteps > logicalMaxHard[setting] { continue }
            keys = nextKeys
            positions = nextPositions
            if grow { masks.append(wanted) } else { masks[index] = wanted }
            idle = 0
            if complete && reached.hardSteps >= logicalMinHard[setting] {
                // The reasoner only makes forced moves, so this cannot fail; the solver is
                // the second opinion on "exactly one solution".
                let result = Solver.countSolutions(size: size, shapeKeys: next.pieces, rows: next.rows, cols: next.cols,
                                                   limit: 2, budget: solverBudget * 10)
                if result.count == 1 && !result.exhausted {
                    return Puzzle(size: size, pieces: next.pieces, rows: next.rows, cols: next.cols, solution: next.solution,
                                  attempts: tries, nodes: result.nodes)
                }
            }
        }
        return generate(level: level, seed: seed)
    }

    // MARK: Boards

    /// One try: random pieces on an empty board and the numbers that follow. Nil when the
    /// pieces did not fit or the board breaks a quality rule (HANDOFF.md). Uniqueness is
    /// for the caller. The draws from `random` are those of the prototype, in its order.
    static func randomBoard(level: Level, random: SeededRandom) -> Puzzle? {
        let size = level.size
        let shapes = ShapeCatalog.all
        var grid = Array(repeating: false, count: size * size)
        var keys = [String]()
        var positions = [Int]()
        while keys.count < level.pieceCount {
            var placed = false
            var tries = 0
            while tries < placementTries && !placed {
                tries += 1
                let shape = shapes[random.nextInt(shapes.count)]
                // Fewer two-square pieces: they make a puzzle loose.
                if shape.cells.count < 3 && random.next() < 0.6 { continue }
                let row = random.nextInt(size - shape.height + 1)
                let col = random.nextInt(size - shape.width + 1)
                var free = true
                for cell in shape.cells {
                    if grid[(row + cell.row) * size + col + cell.col] { free = false }
                }
                if !free { continue }
                for cell in shape.cells {
                    grid[(row + cell.row) * size + col + cell.col] = true
                }
                keys.append(shape.key)
                positions.append(row * size + col)
                placed = true
            }
            if !placed { return nil }
        }
        return finished(level: level, keys: keys, positions: positions, complete: true)
    }

    /// The numbers of a laid board, or nil when it breaks a quality rule: at most twice the
    /// same shape and, for a complete board, no empty row or column (with four pieces one
    /// is allowed).
    static func finished(level: Level, keys: [String], positions: [Int], complete: Bool) -> Puzzle? {
        let size = level.size
        var index = 0
        while index < keys.count {
            var same = 0
            for key in keys {
                if key == keys[index] { same += 1 }
            }
            if same > 2 { return nil }
            index += 1
        }
        var rows = Array(repeating: 0, count: size)
        var cols = Array(repeating: 0, count: size)
        index = 0
        while index < keys.count {
            for square in PuzzleRules.cells(shapeKey: keys[index], position: positions[index], size: size) {
                rows[square / size] += 1
                cols[square % size] += 1
            }
            index += 1
        }
        var empty = 0
        for value in rows { if value == 0 { empty += 1 } }
        for value in cols { if value == 0 { empty += 1 } }
        let allowedEmpty = level.pieceCount < 5 ? 1 : 0
        if complete && empty > allowedEmpty { return nil }
        return Puzzle(size: size, pieces: keys, rows: rows, cols: cols, solution: positions, attempts: 0, nodes: 0)
    }
}
