import Foundation

/// Reasons out a Blocks puzzle the way a player does: one block at a time, each on a spot
/// that the numbers along the edge force.
///
/// A *spot* of a block is a place where it lies on free squares and takes no row or column
/// above its number. Equal blocks are one shape with two copies; a shape is forced when it
/// has as many spots left as copies.
///
/// Level 1, read from the numbers, nothing to try out:
/// - **only spot**: the block has one spot left;
/// - **only block**: a row or column still needs squares and one block alone can reach it;
///   it has one spot that fills them;
/// - **full line**: a row or column needs as many squares as can still be filled there, so
///   each of those gets a block; one of them only this block reaches, from one spot;
/// - **count**: a row or column needs more than the other blocks can fill together, so
///   this block fills at least the rest, and one spot does that.
/// Level 2, one look ahead:
/// - **sum**: the blocks can only add up to the number of a row or column when this block
///   fills a certain count there, and one spot does that;
/// - **look ahead**: of the block's spots, all but one leave a row or column that can no
///   longer get its number (too few squares left to fill, or no choice of spots that adds
///   up to it), or leave another block without a spot. The block with the fewest spots
///   is tried first; `widest` limits how many spots a block may have for this.
/// Level 3 only exists as a last resort in `next`: a block on its place in the solution.
/// Edition 2 puzzles never need it (see `PuzzleGenerator`); older puzzles may.
///
/// Placing more right blocks never takes a step away: spots only disappear, so a puzzle
/// the reasoner solves from the empty board it also solves from any right partial board.
///
/// What a `HintStep` means for Blocks:
/// - `cells`: one entry, the number of the piece (its index in `Puzzle.pieces`);
/// - `values`: one entry, the board position of its top left corner (row × size + col), or
///   -1 when the piece goes back to the tray (`isFix`, with the reason it cannot stay);
/// - `because`: the board squares of the row or column the reason is about (may be empty).
public enum BlocksReasoner {
    static let eights: Int64 = 0x0808080808080808
    static let byteMask: Int64 = 0xFF

    static let onlySpot = 1
    static let onlyBlock = 2
    static let fullLine = 3
    static let lineCount = 4
    static let lineSum = 5
    static let lookAhead = 6

    // MARK: Public

    /// The next move from the player's board. A block that lies wrong is taken back first.
    /// Nil when the board is solved.
    public static func next(_ puzzle: Puzzle, positions: [Int?]) -> HintStep? {
        let count = puzzle.pieces.count
        if positions.count != count || puzzle.solution.count != count { return nil }
        if PuzzleRules.isSolved(puzzle, positions: positions) { return nil }
        if let fix = mistake(puzzle, positions: positions) { return fix }

        let tables = BlocksTables(size: puzzle.size, pieces: puzzle.pieces)
        var state = BlocksState(occupied: 0, rowsLeft: pack(puzzle.rows), colsLeft: pack(puzzle.cols),
                                copies: tables.total)
        var piece = 0
        while piece < count {
            if let position = positions[piece] {
                let shape = tables.shapeIndex(puzzle.pieces[piece])
                let option = tables.tables[shape].option(at: position)
                if option < 0 { return nil }
                state = place(tables, state, shape: shape, option: option)
            }
            piece += 1
        }
        if let found = step(tables, state, maxLevel: 2) {
            let key = tables.keys[found.shape]
            piece = 0
            while piece < count {
                if positions[piece] == nil && puzzle.pieces[piece] == key {
                    return hintStep(tables, found, piece: piece)
                }
                piece += 1
            }
        }
        // Last resort: a block on a place the solution has for its shape.
        piece = 0
        while piece < count {
            if positions[piece] == nil {
                let key = puzzle.pieces[piece]
                var spot = 0
                while spot < count {
                    if puzzle.pieces[spot] == key && !taken(puzzle, positions: positions, key: key, position: puzzle.solution[spot]) {
                        return HintStep(cells: [piece], values: [puzzle.solution[spot]], because: [Int](),
                                        english: "With the rest of the board, this block can only go here.",
                                        dutch: "Met de rest van het bord kan dit blok alleen hier liggen.",
                                        level: 3)
                    }
                    spot += 1
                }
            }
            piece += 1
        }
        return nil
    }

    /// Solves from the empty board with steps up to `maxLevel` (1 or 2); `widest` is the most
    /// spots a block may have for a look ahead. Nil when the
    /// reasoner gets stuck or meets a contradiction. Every step is forced, so a grade also
    /// proves that the puzzle has exactly one solution.
    public static func grade(size: Int, pieces: [String], rows: [Int], cols: [Int], maxLevel: Int, widest: Int = 64) -> PuzzleGrade? {
        let reached = progress(size: size, pieces: pieces, rows: rows, cols: cols, maxLevel: maxLevel, widest: widest)
        return reached.steps == pieces.count && !pieces.isEmpty ? reached : nil
    }

    /// How far the reasoner comes from the empty board: `steps` is below the number of
    /// pieces when it gets stuck. The generator steers on this.
    static func progress(size: Int, pieces: [String], rows: [Int], cols: [Int], maxLevel: Int, widest: Int = 64) -> PuzzleGrade {
        var level = 0
        var steps = 0
        var hard = 0
        if size < 1 || size > 8 || rows.count != size || cols.count != size { return PuzzleGrade(level: 0, steps: 0, hardSteps: 0) }
        for value in rows { if value < 0 || value > 8 { return PuzzleGrade(level: 0, steps: 0, hardSteps: 0) } }
        for value in cols { if value < 0 || value > 8 { return PuzzleGrade(level: 0, steps: 0, hardSteps: 0) } }
        let tables = BlocksTables(size: size, pieces: pieces)
        var state = BlocksState(occupied: 0, rowsLeft: pack(rows), colsLeft: pack(cols), copies: tables.total)
        var stuck = false
        while steps < pieces.count && !stuck {
            if let found = step(tables, state, maxLevel: maxLevel, widest: widest) {
                state = place(tables, state, shape: found.shape, option: found.option)
                let stepLevel = levelOf(found.technique)
                steps += 1
                if stepLevel > 1 { hard += 1 }
                if stepLevel > level { level = stepLevel }
            } else {
                stuck = true
            }
        }
        // All pieces down but a number off cannot happen with forced steps; count it as stuck.
        if !stuck && (state.rowsLeft != eights || state.colsLeft != eights) { steps = 0 }
        return PuzzleGrade(level: level, steps: steps, hardSteps: hard)
    }

    // MARK: Mistakes

    /// A placed piece that is not on a place the solution has for its shape goes back to
    /// the tray, with the reason: a row or column it makes too full, or else what the
    /// reasoner runs into when it goes on from the right pieces plus this one.
    static func mistake(_ puzzle: Puzzle, positions: [Int?]) -> HintStep? {
        let size = puzzle.size
        let count = puzzle.pieces.count
        var wrong = [Int]()
        var piece = 0
        while piece < count {
            if let position = positions[piece] {
                var right = false
                var spot = 0
                while spot < count {
                    if puzzle.pieces[spot] == puzzle.pieces[piece] && puzzle.solution[spot] == position { right = true }
                    spot += 1
                }
                if !right { wrong.append(piece) }
            }
            piece += 1
        }
        if wrong.isEmpty { return nil }

        // A rule broken on the board: a line with more filled squares than its number.
        let counts = PuzzleRules.counts(puzzle, positions: positions)
        for index in wrong {
            for square in PuzzleRules.cells(shapeKey: puzzle.pieces[index], position: positions[index] ?? -1, size: size) {
                let row = square / size
                let col = square % size
                var line = -1
                var has = 0
                var may = 0
                if counts.rows[row] > puzzle.rows[row] {
                    line = row
                    has = counts.rows[row]
                    may = puzzle.rows[row]
                } else if counts.cols[col] > puzzle.cols[col] {
                    line = size + col
                    has = counts.cols[col]
                    may = puzzle.cols[col]
                }
                if line >= 0 {
                    let name = lineName(size: size, line: line)
                    return HintStep(cells: [index], values: [-1], because: lineSquares(size: size, line: line),
                                    english: "\(capital(name[0])) now has \(has) filled squares but may have only \(may). This block has to move.",
                                    dutch: "\(capital(name[1])) heeft nu \(has) gevulde vakken, maar mag er maar \(may) hebben. Dit blok moet weg.",
                                    level: 1, isFix: true)
                }
            }
        }

        // Nothing broken yet: go on from the right pieces and one wrong one until it fails.
        let tables = BlocksTables(size: size, pieces: puzzle.pieces)
        var start = BlocksState(occupied: 0, rowsLeft: pack(puzzle.rows), colsLeft: pack(puzzle.cols), copies: tables.total)
        piece = 0
        while piece < count {
            if let position = positions[piece], !wrong.contains(piece) {
                let shape = tables.shapeIndex(puzzle.pieces[piece])
                let option = tables.tables[shape].option(at: position)
                if option >= 0 { start = place(tables, start, shape: shape, option: option) }
            }
            piece += 1
        }
        for index in wrong {
            let shape = tables.shapeIndex(puzzle.pieces[index])
            let option = tables.tables[shape].option(at: positions[index] ?? -1)
            if option >= 0 {
                let proof = refute(tables, place(tables, start, shape: shape, option: option), depth: 2)
                if proof >= 0 {
                    return dead(puzzle, piece: index, blocker: proof % 1000, moves: proof / 1000)
                }
            }
        }
        return HintStep(cells: [wrong[0]], values: [-1], because: [Int](),
                        english: "This block is not right here: with it, the others can no longer all be placed.",
                        dutch: "Dit blok ligt hier niet goed: zo zijn de andere niet meer allemaal te leggen.",
                        level: 3, isFix: true)
    }

    static let everySpot = 200

    /// Follows the forced moves from a board (one that holds a wrong block) until it fails.
    /// Returns what fails plus 1000 × the forced moves before it: a line, `blockedPiece`,
    /// or `everySpot` when the reasoner has no forced move and every spot of the block
    /// with the fewest spots fails in turn (`depth` such splits at most). -1: no proof.
    static func refute(_ tables: BlocksTables, _ start: BlocksState, depth: Int) -> Int {
        var state = start
        var moves = 0
        while moves <= 16 {
            let blocker = blocked(tables, state)
            if blocker >= 0 { return blocker + 1000 * moves }
            if let found = step(tables, state, maxLevel: 2) {
                state = place(tables, state, shape: found.shape, option: found.option)
                moves += 1
            } else {
                if depth <= 0 { return -1 }
                var fewest = [Int]()
                var which = -1
                var shape = 0
                while shape < tables.keys.count {
                    if state.copies[shape] > 0 {
                        let found = spots(tables.tables[shape], state)
                        if which < 0 || found.count < fewest.count {
                            fewest = found
                            which = shape
                        }
                    }
                    shape += 1
                }
                if which < 0 { return -1 }
                for option in fewest {
                    if refute(tables, place(tables, state, shape: which, option: option), depth: depth - 1) < 0 { return -1 }
                }
                return everySpot + 1000 * moves
            }
        }
        return -1
    }

    /// The fix step for a wrong piece whose board fails at `blocker` after `moves` forced moves.
    static func dead(_ puzzle: Puzzle, piece: Int, blocker: Int, moves: Int) -> HintStep {
        let size = puzzle.size
        var because = [Int]()
        var english = "another block no longer fits anywhere."
        var dutch = "past een ander blok nergens meer."
        if blocker < size * 2 {
            let name = lineName(size: size, line: blocker)
            let number = blocker < size ? puzzle.rows[blocker] : puzzle.cols[blocker - size]
            because = lineSquares(size: size, line: blocker)
            english = "\(name[0]) can no longer end at exactly \(number)."
            dutch = "kan \(name[1]) niet meer precies op \(number) uitkomen."
        }
        if blocker == everySpot {
            return HintStep(cells: [piece], values: [-1], because: because,
                            english: "With this block here it gets stuck: wherever the next block goes, a row or column can no longer get its number.",
                            dutch: "Met dit blok hier loopt het vast: waar je het volgende blok ook legt, een rij of kolom komt nooit meer uit.",
                            level: 2, isFix: true)
        }
        if moves == 0 {
            return HintStep(cells: [piece], values: [-1], because: because,
                            english: "With this block here, \(english)",
                            dutch: "Met dit blok hier \(dutch)",
                            level: 1, isFix: true)
        }
        let forced = moves == 1 ? ["1 forced move", "1 gedwongen zet"] : ["\(moves) forced moves", "\(moves) gedwongen zetten"]
        return HintStep(cells: [piece], values: [-1], because: because,
                        english: "With this block here it gets stuck: after \(forced[0]), \(english)",
                        dutch: "Met dit blok hier loopt het vast: na \(forced[1]) \(dutch)",
                        level: 2, isFix: true)
    }

    static func taken(_ puzzle: Puzzle, positions: [Int?], key: String, position: Int) -> Bool {
        var index = 0
        while index < positions.count {
            if puzzle.pieces[index] == key && positions[index] == position { return true }
            index += 1
        }
        return false
    }

    // MARK: Board state

    /// Counts as bytes of 8 + count, like the solver; missing rows count 0.
    static func pack(_ counts: [Int]) -> Int64 {
        var packed: Int64 = 0
        var index = 0
        while index < 8 {
            let value = index < counts.count ? counts[index] : 0
            let byte = Int64(8 + value)
            packed = packed | (byte << (8 * index))
            index += 1
        }
        return packed
    }

    /// True when no byte dropped below 8 (bytes stay within 4…16).
    static func allAtLeastEight(_ packed: Int64) -> Bool {
        let spread = packed | (packed >> 1)
        return (spread & eights) == eights
    }

    /// What a row (line < size) or column (line - size) still needs.
    static func need(_ state: BlocksState, size: Int, line: Int) -> Int {
        if line < size { return Int((state.rowsLeft >> (8 * line)) & byteMask) - 8 }
        return Int((state.colsLeft >> (8 * (line - size))) & byteMask) - 8
    }

    /// How many squares a placement puts in a row or column.
    static func fill(_ table: Placements, option: Int, size: Int, line: Int) -> Int {
        if line < size { return Int((table.rowTakes[option] >> (8 * line)) & byteMask) }
        return Int((table.colTakes[option] >> (8 * (line - size))) & byteMask)
    }

    static func place(_ tables: BlocksTables, _ state: BlocksState, shape: Int, option: Int) -> BlocksState {
        let table = tables.tables[shape]
        var copies = state.copies
        copies[shape] = copies[shape] - 1
        return BlocksState(occupied: state.occupied | table.masks[option],
                           rowsLeft: state.rowsLeft - table.rowTakes[option],
                           colsLeft: state.colsLeft - table.colTakes[option],
                           copies: copies)
    }

    /// The spots a shape has left: on free squares, no row or column above its number.
    static func spots(_ table: Placements, _ state: BlocksState) -> [Int] {
        var result = [Int]()
        let empty: Int64 = 0
        let total = table.masks.count
        var option = 0
        while option < total {
            if (state.occupied & table.masks[option]) == empty
                && allAtLeastEight(state.rowsLeft - table.rowTakes[option])
                && allAtLeastEight(state.colsLeft - table.colTakes[option]) {
                result.append(option)
            }
            option += 1
        }
        return result
    }

    // MARK: Techniques

    /// The techniques that count as level 1: read from the numbers, nothing to try out.
    static let levelOne = (1 << onlySpot) | (1 << onlyBlock) | (1 << fullLine) | (1 << lineCount)

    static func levelOf(_ technique: Int) -> Int {
        return ((levelOne >> technique) & 1) == 1 ? 1 : 2
    }

    static func allows(_ technique: Int, _ maxLevel: Int) -> Bool {
        return levelOf(technique) <= maxLevel
    }

    /// The first forced placement, the simplest technique first. Nil when nothing is found
    /// or the board cannot be finished.
    static func step(_ tables: BlocksTables, _ state: BlocksState, maxLevel: Int, widest: Int = 64) -> BlocksFound? {
        let size = tables.size
        let shapes = tables.keys.count
        let lines = size * 2
        let empty: Int64 = 0
        let one: Int64 = 1
        var all = [[Int]]()
        // Per shape the squares its spots reach, and per line which counts (0…4) a spot
        // can put there: five flag words for the rows, five for the columns.
        var reach = [Int64]()
        var flags = [Int64]()
        var cover: Int64 = 0
        var shape = 0
        while shape < shapes {
            var found = [Int]()
            var squares: Int64 = 0
            var r0: Int64 = 0
            var r1: Int64 = 0
            var r2: Int64 = 0
            var r3: Int64 = 0
            var r4: Int64 = 0
            var c0: Int64 = 0
            var c1: Int64 = 0
            var c2: Int64 = 0
            var c3: Int64 = 0
            var c4: Int64 = 0
            if state.copies[shape] > 0 {
                let table = tables.tables[shape]
                found = spots(table, state)
                if found.count < state.copies[shape] { return nil }
                for option in found {
                    squares = squares | table.masks[option]
                    let rows = table.rowTakes[option]
                    var b0 = rows & ones
                    var b1 = (rows >> 1) & ones
                    var b2 = (rows >> 2) & ones
                    r0 = r0 | (ones & ~(b0 | b1 | b2))
                    r1 = r1 | (b0 & ~b1)
                    r2 = r2 | (b1 & ~b0)
                    r3 = r3 | (b0 & b1)
                    r4 = r4 | b2
                    let cols = table.colTakes[option]
                    b0 = cols & ones
                    b1 = (cols >> 1) & ones
                    b2 = (cols >> 2) & ones
                    c0 = c0 | (ones & ~(b0 | b1 | b2))
                    c1 = c1 | (b0 & ~b1)
                    c2 = c2 | (b1 & ~b0)
                    c3 = c3 | (b0 & b1)
                    c4 = c4 | b2
                }
            }
            all.append(found)
            reach.append(squares)
            cover = cover | squares
            flags.append(r0)
            flags.append(r1)
            flags.append(r2)
            flags.append(r3)
            flags.append(r4)
            flags.append(c0)
            flags.append(c1)
            flags.append(c2)
            flags.append(c3)
            flags.append(c4)
            shape += 1
        }

        // Only spot.
        shape = 0
        while shape < shapes {
            if state.copies[shape] > 0 && all[shape].count == state.copies[shape] {
                return BlocksFound(shape: shape, option: all[shape][0], technique: onlySpot, line: -1,
                                   need: 0, others: 0, spots: state.copies[shape], square: -1)
            }
            shape += 1
        }

        // Per line and shape the most squares one copy can put there.
        var most = Array(repeating: 0, count: lines * shapes)
        shape = 0
        while shape < shapes {
            var line = 0
            while line < lines {
                let base = shape * 10 + (line < size ? 0 : 5)
                let shift = 8 * (line < size ? line : line - size)
                var value = 4
                while value > 0 && ((flags[base + value] >> shift) & one) == empty { value -= 1 }
                most[line * shapes + shape] = state.copies[shape] > 0 ? value : 0
                line += 1
            }
            shape += 1
        }

        // Only block: the others cannot reach the line. Count: they fill too little.
        var pass = 1
        while pass <= 3 {
            let technique = pass == 1 ? onlyBlock : (pass == 2 ? fullLine : lineCount)
            if allows(technique, maxLevel) {
                var line = 0
                while line < lines {
                    let wanted = need(state, size: size, line: line)
                    if wanted > 0 && pass != 2 {
                        var total = 0
                        shape = 0
                        while shape < shapes {
                            total += state.copies[shape] * most[line * shapes + shape]
                            shape += 1
                        }
                        if total < wanted { return nil }
                        shape = 0
                        while shape < shapes {
                            let best = most[line * shapes + shape]
                            if state.copies[shape] == 1 && best > 0 {
                                let others = total - best
                                let atLeast = wanted - others
                                if atLeast > 0 && (others == 0) == (pass == 1) {
                                    var fitting = 0
                                    var first = -1
                                    for option in all[shape] {
                                        if fill(tables.tables[shape], option: option, size: size, line: line) >= atLeast {
                                            fitting += 1
                                            if first < 0 { first = option }
                                        }
                                    }
                                    if fitting == 1 {
                                        return BlocksFound(shape: shape, option: first, technique: technique,
                                                           line: line, need: wanted, others: others,
                                                           spots: all[shape].count, square: -1)
                                    }
                                }
                            }
                            shape += 1
                        }
                    }
                    if wanted > 0 && pass == 2 {
                        // Full line: as many squares can still be filled as the line needs,
                        // so each of them gets a block. One that a single block reaches,
                        // from a single spot, places that block.
                        let open = tables.lineMasks[line] & cover
                        let fillable = bitCount(open)
                        if fillable < wanted { return nil }
                        if fillable == wanted {
                            var square = 0
                            while square < size * size {
                                if ((open >> square) & one) != empty {
                                    var reaching = 0
                                    var only = -1
                                    shape = 0
                                    while shape < shapes {
                                        if ((reach[shape] >> square) & one) != empty {
                                            reaching += 1
                                            only = shape
                                        }
                                        shape += 1
                                    }
                                    if reaching == 1 && state.copies[only] == 1 {
                                        var fitting = 0
                                        var first = -1
                                        for option in all[only] {
                                            if ((tables.tables[only].masks[option] >> square) & one) != empty {
                                                fitting += 1
                                                if first < 0 { first = option }
                                            }
                                        }
                                        if fitting == 1 {
                                            return BlocksFound(shape: only, option: first, technique: fullLine,
                                                               line: line, need: wanted, others: 0,
                                                               spots: all[only].count, square: square)
                                        }
                                    }
                                }
                                square += 1
                            }
                        }
                    }
                    line += 1
                }
            }
            pass += 1
        }

        // Sum: the line's number can only be made when this block fills a certain count.
        if allows(lineSum, maxLevel) {
            shape = 0
            while shape < shapes {
                if state.copies[shape] == 1 && all[shape].count > 1 {
                    var rowSums = ones
                    var colSums = ones
                    var other = 0
                    while other < shapes {
                        if other != shape {
                            var copy = 0
                            while copy < state.copies[other] {
                                let base = other * 10
                                rowSums = sums(rowSums, flags[base], flags[base + 1], flags[base + 2], flags[base + 3], flags[base + 4])
                                colSums = sums(colSums, flags[base + 5], flags[base + 6], flags[base + 7], flags[base + 8], flags[base + 9])
                                copy += 1
                            }
                        }
                        other += 1
                    }
                    var line = 0
                    while line < lines {
                        let wanted = need(state, size: size, line: line)
                        if wanted > 0 && wanted <= 7 {
                            let packed = line < size ? rowSums : colSums
                            let shift = 8 * (line < size ? line : line - size)
                            var fitting = 0
                            var first = -1
                            var filled = 0
                            for option in all[shape] {
                                let gives = fill(tables.tables[shape], option: option, size: size, line: line)
                                if gives <= wanted && ((packed >> (shift + wanted - gives)) & one) != empty {
                                    fitting += 1
                                    if first < 0 {
                                        first = option
                                        filled = gives
                                    }
                                }
                            }
                            if fitting == 0 { return nil }
                            if fitting == 1 {
                                return BlocksFound(shape: shape, option: first, technique: lineSum, line: line,
                                                   need: wanted, others: filled, spots: all[shape].count, square: -1)
                            }
                        }
                        line += 1
                    }
                }
                shape += 1
            }
        }
        if !allows(lookAhead, maxLevel) { return nil }

        // Look ahead: try each spot; one that blocks a line or another block is out. The
        // block with the fewest spots first: that is the least to try for a player.
        var width = 2
        while width <= widest {
            // The next number of spots some unplaced shape has, from `width` up.
            var nextWidth = widest + 1
            shape = 0
            while shape < shapes {
                let count = all[shape].count
                if state.copies[shape] > 0 && count >= width && count < nextWidth { nextWidth = count }
                shape += 1
            }
            width = nextWidth
            shape = 0
            while shape < shapes && width <= widest {
                let copies = all[shape].count == width ? state.copies[shape] : 0
                if copies > 0 {
                    var good = 0
                    var first = -1
                    var reason = -1
                    for option in all[shape] {
                        if good <= copies {
                            let blocker = blocked(tables, place(tables, state, shape: shape, option: option))
                            if blocker < 0 {
                                good += 1
                                if first < 0 { first = option }
                            } else {
                                reason = blocker
                            }
                        }
                    }
                    if good < copies { return nil }
                    if good == copies {
                        let single = copies == 1 && all[shape].count == 2
                        return BlocksFound(shape: shape, option: first, technique: lookAhead,
                                           line: single ? reason : -1, need: 0, others: copies,
                                           spots: all[shape].count, square: -1)
                    }
                }
                shape += 1
            }
            width += 1
        }
        return nil
    }

    static let blockedPiece = 100

    /// Why a board cannot be finished, seen without placing anything more: the line (row,
    /// or size + column) that can no longer get its number, `blockedPiece` when a block
    /// has no spot, or -1 when nothing is in the way. A line cannot get its number when
    /// too few of its squares can still be filled, or when no choice of spots for the
    /// blocks adds up to it (too little, or always one too many).
    static func blocked(_ tables: BlocksTables, _ state: BlocksState) -> Int {
        let size = tables.size
        let shapes = tables.keys.count
        let empty: Int64 = 0
        let one: Int64 = 1
        var rowSums = ones
        var colSums = ones
        var cover: Int64 = 0
        var shape = 0
        while shape < shapes {
            let copies = state.copies[shape]
            if copies > 0 {
                let table = tables.tables[shape]
                var count = 0
                var r0: Int64 = 0
                var r1: Int64 = 0
                var r2: Int64 = 0
                var r3: Int64 = 0
                var r4: Int64 = 0
                var c0: Int64 = 0
                var c1: Int64 = 0
                var c2: Int64 = 0
                var c3: Int64 = 0
                var c4: Int64 = 0
                let total = table.masks.count
                var option = 0
                while option < total {
                    let rows = table.rowTakes[option]
                    let cols = table.colTakes[option]
                    if (state.occupied & table.masks[option]) == empty
                        && allAtLeastEight(state.rowsLeft - rows)
                        && allAtLeastEight(state.colsLeft - cols) {
                        count += 1
                        cover = cover | table.masks[option]
                        var b0 = rows & ones
                        var b1 = (rows >> 1) & ones
                        var b2 = (rows >> 2) & ones
                        r0 = r0 | (ones & ~(b0 | b1 | b2))
                        r1 = r1 | (b0 & ~b1)
                        r2 = r2 | (b1 & ~b0)
                        r3 = r3 | (b0 & b1)
                        r4 = r4 | b2
                        b0 = cols & ones
                        b1 = (cols >> 1) & ones
                        b2 = (cols >> 2) & ones
                        c0 = c0 | (ones & ~(b0 | b1 | b2))
                        c1 = c1 | (b0 & ~b1)
                        c2 = c2 | (b1 & ~b0)
                        c3 = c3 | (b0 & b1)
                        c4 = c4 | b2
                    }
                    option += 1
                }
                if count < copies { return blockedPiece }
                var copy = 0
                while copy < copies {
                    rowSums = sums(rowSums, r0, r1, r2, r3, r4)
                    colSums = sums(colSums, c0, c1, c2, c3, c4)
                    copy += 1
                }
            }
            shape += 1
        }
        var line = 0
        while line < size * 2 {
            let wanted = need(state, size: size, line: line)
            if wanted > 0 {
                if bitCount(tables.lineMasks[line] & cover) < wanted { return line }
            }
            if wanted <= 7 {
                let packed = line < size ? rowSums : colSums
                let shift = 8 * (line < size ? line : line - size) + wanted
                if ((packed >> shift) & one) == empty { return line }
            }
            line += 1
        }
        return -1
    }

    static let ones: Int64 = 0x0101010101010101
    static let keepFrom1: Int64 = ~0x0101010101010101
    static let keepFrom2: Int64 = ~0x0303030303030303
    static let keepFrom3: Int64 = ~0x0707070707070707
    static let keepFrom4: Int64 = ~0x0F0F0F0F0F0F0F0F

    /// One byte per line, bit s set when the blocks so far can fill s squares (0…7) of it.
    /// Adds one block that can fill 0, 1, 2, 3 or 4 there (a flag per line in `h0`…`h4`).
    static func sums(_ sofar: Int64, _ h0: Int64, _ h1: Int64, _ h2: Int64, _ h3: Int64, _ h4: Int64) -> Int64 {
        var next = sofar & wholeBytes(h0)
        next = next | ((sofar << 1) & keepFrom1 & wholeBytes(h1))
        next = next | ((sofar << 2) & keepFrom2 & wholeBytes(h2))
        next = next | ((sofar << 3) & keepFrom3 & wholeBytes(h3))
        next = next | ((sofar << 4) & keepFrom4 & wholeBytes(h4))
        return next
    }

    /// Turns a flag in the lowest bit of a byte into the whole byte.
    static func wholeBytes(_ flags: Int64) -> Int64 {
        var bytes = flags | (flags << 1)
        bytes = bytes | (bytes << 2)
        bytes = bytes | (bytes << 4)
        return bytes
    }

    static func bitCount(_ bits: Int64) -> Int {
        let empty: Int64 = 0
        let one: Int64 = 1
        var rest = bits
        var count = 0
        if rest < empty {
            count = 1
            rest = rest & Int64.max
        }
        while rest != empty {
            rest = rest & (rest - one)
            count += 1
        }
        return count
    }

    // MARK: Words

    static func lineName(size: Int, line: Int) -> [String] {
        if line < size { return ["row \(line + 1)", "rij \(line + 1)"] }
        return ["column \(line - size + 1)", "kolom \(line - size + 1)"]
    }

    static func lineSquares(size: Int, line: Int) -> [Int] {
        var result = [Int]()
        var index = 0
        while index < size {
            result.append(line < size ? line * size + index : index * size + (line - size))
            index += 1
        }
        return result
    }

    static func capital(_ text: String) -> String {
        return text.capitalized
    }

    static func squares(_ count: Int) -> [String] {
        if count == 1 { return ["1 square", "1 vak"] }
        return ["\(count) squares", "\(count) vakken"]
    }

    static func hintStep(_ tables: BlocksTables, _ found: BlocksFound, piece: Int) -> HintStep {
        let size = tables.size
        let position = tables.tables[found.shape].positions[found.option]
        var because = [Int]()
        var english = ""
        var dutch = ""
        if found.technique == onlySpot {
            if found.spots == 1 {
                english = "This block fits in only one spot without making a row or column too full."
                dutch = "Dit blok past nog maar op één plek zonder een rij of kolom te vol te maken."
            } else {
                english = "These two equal blocks have just two spots left that make no row or column too full. One goes here."
                dutch = "Deze twee gelijke blokken hebben nog maar twee plekken zonder een rij of kolom te vol te maken. Hier komt er één."
            }
        } else if found.technique == onlyBlock {
            let name = lineName(size: size, line: found.line)
            let wanted = squares(found.need)
            because = lineSquares(size: size, line: found.line)
            english = "\(capital(name[0])) still needs \(wanted[0]) and only this block can reach it. Only on this spot does it fill that many."
            dutch = "\(capital(name[1])) heeft nog \(wanted[1]) nodig en alleen dit blok kan daar nog komen. Dat lukt alleen op deze plek."
        } else if found.technique == lineCount {
            let name = lineName(size: size, line: found.line)
            let wanted = squares(found.need)
            let rest = found.need - found.others
            because = lineSquares(size: size, line: found.line)
            english = "\(capital(name[0])) still needs \(wanted[0]). The other blocks can fill at most \(found.others), so this block fills at least \(rest): only this spot does."
            dutch = "\(capital(name[1])) heeft nog \(wanted[1]) nodig. De andere blokken vullen er hooguit \(found.others), dus dit blok minstens \(rest): dat kan alleen hier."
        } else if found.technique == fullLine {
            let name = lineName(size: size, line: found.line)
            let wanted = squares(found.need)
            let isRow = found.line < size
            let cross = isRow ? ["column \(found.square % size + 1)", "kolom \(found.square % size + 1)"]
                : ["row \(found.square / size + 1)", "rij \(found.square / size + 1)"]
            because = lineSquares(size: size, line: found.line)
            english = "\(capital(name[0])) still needs \(wanted[0]) and has just \(found.need) left to fill. Only this block reaches the one in \(cross[0]), from this spot."
            dutch = "\(capital(name[1])) heeft nog \(wanted[1]) nodig en er zijn er nog precies \(found.need) te vullen. Het vak in \(cross[1]) haalt alleen dit blok, vanaf deze plek."
        } else if found.technique == lineSum {
            let name = lineName(size: size, line: found.line)
            let wanted = squares(found.need)
            because = lineSquares(size: size, line: found.line)
            if found.others == 0 {
                english = "\(capital(name[0])) still needs \(wanted[0]). The blocks only add up to that if this one stays out of it, and only this spot does."
                dutch = "\(capital(name[1])) heeft nog \(wanted[1]) nodig. Dat komt alleen uit als dit blok erbuiten blijft, en dat kan alleen hier."
            } else {
                english = "\(capital(name[0])) still needs \(wanted[0]). The blocks only add up to that if this one fills \(found.others) there, and only this spot does."
                dutch = "\(capital(name[1])) heeft nog \(wanted[1]) nodig. Dat komt alleen uit als dit blok er \(found.others) vult, en dat kan alleen hier."
            }
        } else if found.others == 2 {
            english = "For these two equal blocks only two spots keep every row, column and other block possible. One goes here."
            dutch = "Voor deze twee gelijke blokken blijven maar twee plekken over waarbij alles nog kan kloppen. Hier komt er één."
        } else if found.line >= 0 && found.line < size * 2 {
            let name = lineName(size: size, line: found.line)
            because = lineSquares(size: size, line: found.line)
            english = "This block has 2 spots left. On the other one, \(name[0]) can no longer reach its number."
            dutch = "Dit blok kan nog op 2 plekken. Op de andere plek krijgt \(name[1]) nooit meer het juiste aantal."
        } else if found.line == blockedPiece {
            english = "This block has 2 spots left. On the other one, another block no longer fits anywhere."
            dutch = "Dit blok kan nog op 2 plekken. Op de andere plek past een ander blok nergens meer."
        } else {
            english = "This block has \(found.spots) spots left. Only here can every row and column still reach its number and every other block still fit."
            dutch = "Dit blok kan nog op \(found.spots) plekken. Alleen hier blijft elke rij en kolom haalbaar en houdt elk ander blok een plek."
        }
        return HintStep(cells: [piece], values: [position], because: because, english: english, dutch: dutch,
                        level: levelOf(found.technique))
    }
}

/// The shapes of a puzzle, equal ones taken together, with every place each fits.
final class BlocksTables {
    let size: Int
    /// The different shape keys, in the order of their first piece.
    let keys: [String]
    let tables: [Placements]
    /// Per shape how many pieces have it.
    let total: [Int]
    /// The squares of each row, then of each column, as bits.
    let lineMasks: [Int64]

    init(size: Int, pieces: [String]) {
        self.size = size
        var keys = [String]()
        var tables = [Placements]()
        var total = [Int]()
        for key in pieces {
            var known = -1
            var index = 0
            while index < keys.count {
                if keys[index] == key { known = index }
                index += 1
            }
            if known >= 0 {
                total[known] = total[known] + 1
            } else {
                // An unknown key has no squares and no place: the reasoner then finds nothing.
                let shape = ShapeCatalog.shape(key) ?? PieceShape(key: key, cells: [Cell]())
                keys.append(key)
                tables.append(Placements(shape: shape, size: shape.cells.isEmpty ? 0 : size))
                total.append(1)
            }
        }
        self.keys = keys
        self.tables = tables
        self.total = total
        var masks = [Int64]()
        let one: Int64 = 1
        var line = 0
        while line < size * 2 {
            var mask: Int64 = 0
            var index = 0
            while index < size {
                let square = line < size ? line * size + index : index * size + (line - size)
                mask = mask | (one << square)
                index += 1
            }
            masks.append(mask)
            line += 1
        }
        self.lineMasks = masks
    }

    func shapeIndex(_ key: String) -> Int {
        var index = 0
        while index < keys.count {
            if keys[index] == key { return index }
            index += 1
        }
        return -1
    }
}

/// The board while reasoning: 64-bit numbers as in the solver, and per shape the copies
/// that are not placed yet.
struct BlocksState {
    let occupied: Int64
    let rowsLeft: Int64
    let colsLeft: Int64
    let copies: [Int]
}

/// A forced placement and why.
struct BlocksFound {
    let shape: Int
    /// Index in the shape's `Placements`.
    let option: Int
    let technique: Int
    /// The line the reason is about, `BlocksReasoner.blockedPiece`, or -1.
    let line: Int
    let need: Int
    /// Count: what the other blocks can fill. Look ahead: the copies of the shape.
    let others: Int
    /// The spots the block had.
    let spots: Int
    /// Full line: the square only this block reaches.
    let square: Int
}
