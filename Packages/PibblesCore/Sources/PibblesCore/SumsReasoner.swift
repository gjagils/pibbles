import Foundation

/// Reasons out a Sums puzzle the way a player does. Board: row by row, 0 = empty.
///
/// Every step is one square that gets its number, justified from what is on the board: the
/// numbers already placed and the blocks with their sums. Inside, the reasoner works with
/// the numbers that can still go in a square, but it never builds on an earlier conclusion
/// that is not on the board.
///
/// A wrong number is repaired first, with the reason it fails (`fix`).
///
/// Level 1, direct:
/// - a block of one square holds its sum;
/// - the last open square of a block: the sum minus what is there;
/// - the last open square of a row or column: the number that is missing;
/// - a block whose open squares can only hold one set of numbers (sum 3 in two squares is
///   1 + 2), in a square where all but one of them already stand in its row or column.
/// Level 2, takes a look:
/// - one number left for a square: the numbers its block can hold (all its combinations
///   together) minus the numbers in its row and column;
/// - a number with one place left in a row or column: every other open square has that
///   number in its column or row, or there are at most two other open squares and the
///   block of each cannot hold it;
/// - a block of two open squares, or one with at most two combinations: trying them
///   against the rows and columns of all its squares leaves one number for a square.
/// Level 3, the hardest allowed:
/// - a number with one place left in a line, with more squares ruled out by their blocks;
/// - trying the combinations of a larger block with more combinations;
/// - a row or column on its own: with the numbers each square's block allows, every way to
///   finish the line puts the same number in a square.
public enum SumsReasoner {
    /// Larger boards than this are not reasoned about (the daily ones are at most 6).
    public static let maxSize = 8

    /// The next move from the player's board. A wrong square is put right first. Nil when
    /// the board is full and right (or the puzzle is malformed).
    public static func next(_ puzzle: SumsPuzzle, values: [Int]) -> HintStep? {
        let size = puzzle.size
        if !wellFormed(size: size, cages: puzzle.cages, sums: puzzle.sums) { return nil }
        if values.count != size * size || puzzle.solution.count != values.count { return nil }
        let lists = cageLists(cages: puzzle.cages, count: puzzle.sums.count)
        if let repair = fix(puzzle, values: values, cageCells: lists) { return repair }
        var index = 0
        if let found = step(size: size, cages: puzzle.cages, sums: puzzle.sums, cageCells: lists, grid: values, maxLevel: 3) {
            return found
        }
        while index < values.count {
            if values[index] == 0 {
                let right = puzzle.solution[index]
                return HintStep(cells: [index], values: [right], because: [Int](),
                                english: "With the rest of the board, only \(right) fits here.",
                                dutch: "Met de rest van het bord past hier alleen \(right).",
                                level: 3)
            }
            index += 1
        }
        return nil
    }

    /// Solves from the empty board with steps up to `maxLevel`. Nil when the reasoner gets
    /// stuck or the result breaks a rule.
    public static func grade(_ puzzle: SumsPuzzle, maxLevel: Int) -> PuzzleGrade? {
        return grade(size: puzzle.size, cages: puzzle.cages, sums: puzzle.sums, maxLevel: maxLevel)
    }

    public static func grade(size: Int, cages: [Int], sums: [Int], maxLevel: Int) -> PuzzleGrade? {
        let trace = solve(size: size, cages: cages, sums: sums, maxLevel: maxLevel)
        if !trace.solved { return nil }
        let puzzle = SumsPuzzle(size: size, cages: cages, sums: sums, solution: trace.grid)
        if !SumsRules.isSolved(puzzle, values: trace.grid) { return nil }
        var level = 0
        var hard = 0
        for stepLevel in trace.levels {
            if stepLevel > level { level = stepLevel }
            if stepLevel > 1 { hard += 1 }
        }
        return PuzzleGrade(level: level, steps: trace.levels.count, hardSteps: hard)
    }

    /// Follows `step` from the empty board until it is full or no step is found; the
    /// generator reads from the trace where the puzzle is stuck or too hard.
    static func solve(size: Int, cages: [Int], sums: [Int], maxLevel: Int) -> SumsTrace {
        var grid = [Int]()
        var cells = [Int]()
        var levels = [Int]()
        if !wellFormed(size: size, cages: cages, sums: sums) {
            return SumsTrace(solved: false, grid: grid, cells: cells, levels: levels)
        }
        grid = Array(repeating: 0, count: size * size)
        let lists = cageLists(cages: cages, count: sums.count)
        var open = size * size
        while open > 0 {
            guard let found = step(size: size, cages: cages, sums: sums, cageCells: lists, grid: grid, maxLevel: maxLevel) else {
                return SumsTrace(solved: false, grid: grid, cells: cells, levels: levels)
            }
            grid[found.cells[0]] = found.values[0]
            cells.append(found.cells[0])
            levels.append(found.level)
            open -= 1
        }
        return SumsTrace(solved: true, grid: grid, cells: cells, levels: levels)
    }

    static func wellFormed(size: Int, cages: [Int], sums: [Int]) -> Bool {
        if size <= 0 || size > maxSize || cages.count != size * size || sums.isEmpty { return false }
        for id in cages {
            if id < 0 || id >= sums.count { return false }
        }
        return true
    }

    /// Per cage id its cells, ascending.
    static func cageLists(cages: [Int], count: Int) -> [[Int]] {
        var lists = [[Int]]()
        var id = 0
        while id < count {
            lists.append([Int]())
            id += 1
        }
        var cell = 0
        while cell < cages.count {
            lists[cages[cell]].append(cell)
            cell += 1
        }
        return lists
    }

    // MARK: - Mistakes

    /// The repair of a wrong square, with why the player's number fails there. First a
    /// square whose number breaks a rule in plain sight (twice in a line or block, a block
    /// over or beside its sum); else a square where reasoning on from that number runs into
    /// a wall; else the first wrong square with a bare statement. The reason only leans on
    /// the right numbers of the board: other wrong squares are left out of it.
    static func fix(_ puzzle: SumsPuzzle, values: [Int], cageCells: [[Int]]) -> HintStep? {
        var wrong = [Int]()
        var clean = values
        var index = 0
        while index < values.count {
            if values[index] != 0 && values[index] != puzzle.solution[index] {
                wrong.append(index)
                clean[index] = 0
            }
            index += 1
        }
        if wrong.isEmpty { return nil }
        for cell in wrong {
            var grid = clean
            grid[cell] = values[cell]
            if let found = broken(puzzle, grid: grid, cell: cell, cageCells: cageCells) { return found }
        }
        for cell in wrong {
            var grid = clean
            grid[cell] = values[cell]
            if let found = deadEnd(puzzle, grid: grid, cell: cell, cageCells: cageCells) { return found }
        }
        let cell = wrong[0]
        let right = puzzle.solution[cell]
        return HintStep(cells: [cell], values: [right], because: [Int](),
                        english: "This square is not right: it has to be \(right).",
                        dutch: "Dit vak klopt niet: hier hoort \(right).",
                        level: 1, isFix: true)
    }

    /// The rule the number in `cell` breaks on this board, if any.
    static func broken(_ puzzle: SumsPuzzle, grid: [Int], cell: Int, cageCells: [[Int]]) -> HintStep? {
        let size = puzzle.size
        let value = grid[cell]
        let right = puzzle.solution[cell]
        let row = cell / size
        let col = cell % size
        var k = 0
        while k < size {
            let across = row * size + k
            if across != cell && grid[across] == value {
                return HintStep(cells: [cell], values: [right], because: [across],
                                english: "With \(value) here, row \(row + 1) has two \(value)s. Here goes \(right).",
                                dutch: "Met \(value) hier staat er twee keer \(value) in rij \(row + 1). Hier komt \(right).",
                                level: 1, isFix: true)
            }
            k += 1
        }
        k = 0
        while k < size {
            let down = k * size + col
            if down != cell && grid[down] == value {
                return HintStep(cells: [cell], values: [right], because: [down],
                                english: "With \(value) here, column \(col + 1) has two \(value)s. Here goes \(right).",
                                dutch: "Met \(value) hier staat er twee keer \(value) in kolom \(col + 1). Hier komt \(right).",
                                level: 1, isFix: true)
            }
            k += 1
        }
        let id = puzzle.cages[cell]
        var total = 0
        var open = 0
        for mate in cageCells[id] {
            if mate != cell && grid[mate] == value {
                return HintStep(cells: [cell], values: [right], because: [mate],
                                english: "With \(value) here, this block has two \(value)s. Here goes \(right).",
                                dutch: "Met \(value) hier staat er twee keer \(value) in dit blok. Hier komt \(right).",
                                level: 1, isFix: true)
            }
            if grid[mate] == 0 { open += 1 }
            total += grid[mate]
        }
        let sum = puzzle.sums[id]
        if total > sum {
            return HintStep(cells: [cell], values: [right], because: cageCells[id],
                            english: "With \(value) here the block goes over its sum of \(sum). Here goes \(right).",
                            dutch: "Met \(value) hier komt het blok boven zijn som van \(sum). Hier komt \(right).",
                            level: 1, isFix: true)
        }
        if open > 0 && total == sum {
            return HintStep(cells: [cell], values: [right], because: cageCells[id],
                            english: "With \(value) here the block is at its sum of \(sum) with a square still open. Here goes \(right).",
                            dutch: "Met \(value) hier zit het blok al op zijn som van \(sum), met nog een vak leeg. Hier komt \(right).",
                            level: 1, isFix: true)
        }
        if open == 0 && total != sum {
            return HintStep(cells: [cell], values: [right], because: cageCells[id],
                            english: "With \(value) here the block adds up to \(total), not \(sum). Here goes \(right).",
                            dutch: "Met \(value) hier telt het blok op tot \(total), niet \(sum). Hier komt \(right).",
                            level: 1, isFix: true)
        }
        return nil
    }

    /// Reasons on from a board with one wrong number (in `cell`) until something cannot be:
    /// a block that cannot make its sum, a square or a number in a line with nothing left,
    /// or a broken rule. Nil when the reasoner finds no such wall.
    static func deadEnd(_ puzzle: SumsPuzzle, grid: [Int], cell: Int, cageCells: [[Int]]) -> HintStep? {
        let size = puzzle.size
        let value = grid[cell]
        let right = puzzle.solution[cell]
        var board = grid
        var taken = 0
        while taken <= size * size {
            if let wall = trouble(puzzle, grid: board, cageCells: cageCells) {
                var english = "With \(value) here it gets stuck: a few steps on, "
                var dutch = "Met \(value) hier loopt het vast: een paar stappen verder "
                if taken == 0 {
                    english = "With \(value) here, "
                    dutch = "Met \(value) hier "
                }
                if wall.kind == 0 {
                    english += "the marked squares break a rule."
                    dutch += "botsen de gemarkeerde vakken."
                } else if wall.kind == 1 {
                    english += "the marked block cannot make its sum of \(wall.number) any more."
                    dutch += "kan het gemarkeerde blok zijn som van \(wall.number) niet meer halen."
                } else if wall.kind == 2 {
                    english += "no number fits in the marked square any more."
                    dutch += "past er in het gemarkeerde vak geen getal meer."
                } else {
                    english += "the \(wall.number) has no place left in the marked row or column."
                    dutch += "kan de \(wall.number) nergens meer in de gemarkeerde rij of kolom."
                }
                return HintStep(cells: [cell], values: [right], because: wall.cells,
                                english: english + " Here goes \(right).",
                                dutch: dutch + " Hier komt \(right).",
                                level: taken == 0 ? 1 : 2, isFix: true)
            }
            guard let found = step(size: size, cages: puzzle.cages, sums: puzzle.sums, cageCells: cageCells, grid: board, maxLevel: 3) else {
                return nil
            }
            board[found.cells[0]] = found.values[0]
            taken += 1
        }
        return nil
    }

    /// What cannot be on a board: kind 0 a broken rule (the clashing squares), 1 a block
    /// whose open squares cannot make the rest of its sum (`number`: the block's sum), 2 an
    /// open square where no number fits, 3 a number (`number`) without a place in a line.
    static func trouble(_ puzzle: SumsPuzzle, grid: [Int], cageCells: [[Int]]) -> SumsTrouble? {
        let size = puzzle.size
        let clashes = SumsRules.conflicts(puzzle, values: grid)
        if !clashes.isEmpty { return SumsTrouble(kind: 0, cells: clashes, number: 0) }
        let full = (1 << (size + 1)) - 2
        var rowMask = Array(repeating: 0, count: size)
        var colMask = Array(repeating: 0, count: size)
        var index = 0
        while index < grid.count {
            if grid[index] > 0 {
                rowMask[index / size] = (rowMask[index / size] | (1 << grid[index]))
                colMask[index % size] = (colMask[index % size] | (1 << grid[index]))
            }
            index += 1
        }
        var fits = Array(repeating: 0, count: grid.count)
        var id = 0
        while id < cageCells.count {
            var placed = 0
            var rest = puzzle.sums[id]
            var open = 0
            for cell in cageCells[id] {
                if grid[cell] > 0 {
                    placed = (placed | (1 << grid[cell]))
                    rest -= grid[cell]
                } else {
                    open += 1
                }
            }
            if open > 0 {
                var union = 0
                for combo in combos(avail: (full & (~placed)), count: open, target: rest, size: size) {
                    union = (union | combo)
                }
                if union == 0 { return SumsTrouble(kind: 1, cells: cageCells[id], number: puzzle.sums[id]) }
                for cell in cageCells[id] {
                    if grid[cell] == 0 { fits[cell] = (union & (~(rowMask[cell / size] | colMask[cell % size]))) }
                }
            }
            id += 1
        }
        index = 0
        while index < grid.count {
            if grid[index] == 0 && fits[index] == 0 { return SumsTrouble(kind: 2, cells: [index], number: 0) }
            index += 1
        }
        var line = 0
        while line < size * 2 {
            let isRow = line < size
            let fixed = isRow ? line : line - size
            let mask = isRow ? rowMask[fixed] : colMask[fixed]
            var value = 1
            while value <= size {
                if !SumsBits.has(mask, value) {
                    var cells = [Int]()
                    var places = 0
                    var position = 0
                    while position < size {
                        let cell = lineCell(size: size, isRow: isRow, line: fixed, position: position)
                        cells.append(cell)
                        if grid[cell] == 0 && SumsBits.has(fits[cell], value) { places += 1 }
                        position += 1
                    }
                    if places == 0 { return SumsTrouble(kind: 3, cells: cells, number: value) }
                }
                value += 1
            }
            line += 1
        }
        return nil
    }

    // MARK: - Words

    static func lineName(isRow: Bool, line: Int) -> [String] {
        if isRow { return ["row \(line + 1)", "rij \(line + 1)"] }
        return ["column \(line + 1)", "kolom \(line + 1)"]
    }

    /// The numbers of a mask as "1, 2 and 5" and "1, 2 en 5".
    static func numbers(_ mask: Int, _ size: Int) -> [String] {
        var list = [Int]()
        var value = 1
        while value <= size {
            if SumsBits.has(mask, value) { list.append(value) }
            value += 1
        }
        var english = ""
        var dutch = ""
        var k = 0
        while k < list.count {
            if k > 0 {
                if k == list.count - 1 {
                    english += " and "
                    dutch += " en "
                } else {
                    english += ", "
                    dutch += ", "
                }
            }
            english += "\(list[k])"
            dutch += "\(list[k])"
            k += 1
        }
        return [english, dutch]
    }

    /// The numbers of a mask as "1 + 2 + 5".
    static func sumText(_ mask: Int, _ size: Int) -> String {
        var text = ""
        var value = 1
        while value <= size {
            if SumsBits.has(mask, value) {
                if !text.isEmpty { text += " + " }
                text += "\(value)"
            }
            value += 1
        }
        return text
    }

    static func squares(_ count: Int) -> [String] {
        if count == 2 { return ["two squares", "twee vakken"] }
        if count == 3 { return ["three squares", "drie vakken"] }
        if count == 4 { return ["four squares", "vier vakken"] }
        return ["\(count) squares", "\(count) vakken"]
    }

    /// "Sum 3 in two squares", or for a block that already has numbers "The block still
    /// needs 3 in two squares".
    static func head(sum: Int, rest: Int, open: Int) -> [String] {
        let words = squares(open)
        if rest == sum { return ["Sum \(sum) in \(words[0])", "Som \(sum) in \(words[1])"] }
        return ["The block still needs \(rest) in \(words[0])", "Het blok heeft nog \(rest) nodig in \(words[1])"]
    }

    /// The combinations as "1 + 4 or 2 + 3" and "1 + 4 of 2 + 3".
    static func options(_ combos: [Int], _ size: Int) -> [String] {
        var english = ""
        var dutch = ""
        var k = 0
        while k < combos.count {
            if k > 0 {
                english += " or "
                dutch += " of "
            }
            let text = sumText(combos[k], size)
            english += text
            dutch += text
            k += 1
        }
        return [english, dutch]
    }

    /// "The 1 is already in row 2" / "1 and 3 are already in row 2 or column 4".
    static func alreadyThere(_ mask: Int, size: Int, row: Int, col: Int, rowMask: Int, colMask: Int) -> [String] {
        let names = numbers(mask, size)
        var place = ["row \(row + 1) or column \(col + 1)", "rij \(row + 1) of kolom \(col + 1)"]
        if (mask & (~rowMask)) == 0 {
            place = lineName(isRow: true, line: row)
        } else if (mask & (~colMask)) == 0 {
            place = lineName(isRow: false, line: col)
        }
        if SumsBits.count(mask) == 1 {
            return ["The \(names[0]) is already in \(place[0])", "De \(names[1]) staat al in \(place[1])"]
        }
        return ["\(names[0]) are already in \(place[0])", "\(names[1]) staan al in \(place[1])"]
    }

    // MARK: - Search helpers

    /// The sets of `count` different numbers out of `avail` that add up to `target`, as
    /// masks, in reading order (1 + 4 before 2 + 3).
    static func combos(avail: Int, count: Int, target: Int, size: Int) -> [Int] {
        var list = [Int]()
        if count <= 0 || target <= 0 { return list }
        // Bit i of `pick` stands for the number size - i, so counting down gives the sets
        // with the smallest numbers first.
        var pick = (1 << size) - 1
        while pick > 0 {
            var mask = 0
            var total = 0
            var members = 0
            var i = 0
            while i < size {
                if ((pick >> i) & 1) != 0 {
                    let value = size - i
                    mask = (mask | (1 << value))
                    total += value
                    members += 1
                }
                i += 1
            }
            if members == count && total == target && (mask & (~avail)) == 0 { list.append(mask) }
            pick -= 1
        }
        return list
    }

    /// All ways to give every position a different number from its `allowed` mask so the
    /// numbers add up to `target`: per position the numbers it gets in at least one way.
    static func assignments(allowed: [Int], target: Int, size: Int) -> [Int] {
        let count = allowed.count
        var result = Array(repeating: 0, count: count)
        if count == 0 { return result }
        var pick = Array(repeating: 0, count: count)
        var used = 0
        var total = 0
        var depth = 0
        while depth >= 0 {
            let before = pick[depth]
            if before != 0 {
                used = (used & (~(1 << before)))
                total -= before
            }
            var value = before + 1
            var found = 0
            while value <= size {
                if SumsBits.has(allowed[depth], value) && !SumsBits.has(used, value) && total + value <= target {
                    found = value
                    break
                }
                value += 1
            }
            if found == 0 {
                pick[depth] = 0
                depth -= 1
                continue
            }
            pick[depth] = found
            used = (used | (1 << found))
            total += found
            if depth == count - 1 {
                if total == target {
                    var k = 0
                    while k < count {
                        result[k] = (result[k] | (1 << pick[k]))
                        k += 1
                    }
                }
            } else {
                depth += 1
                pick[depth] = 0
            }
        }
        return result
    }

    /// The cells of the row and column of `cell` that hold a number of `mask`.
    static func holders(_ cell: Int, _ mask: Int, _ grid: [Int], _ size: Int) -> [Int] {
        var list = [Int]()
        let row = cell / size
        let col = cell % size
        var k = 0
        while k < size {
            let across = row * size + k
            if grid[across] > 0 && SumsBits.has(mask, grid[across]) { list.append(across) }
            let down = k * size + col
            if grid[down] > 0 && SumsBits.has(mask, grid[down]) { list.append(down) }
            k += 1
        }
        return list
    }

    static func lineCell(size: Int, isRow: Bool, line: Int, position: Int) -> Int {
        return isRow ? line * size + position : position * size + line
    }

    // MARK: - The step

    /// The first step found on a board without mistakes: level 1 rules first, then level 2,
    /// then level 3.
    static func step(size: Int, cages: [Int], sums: [Int], cageCells: [[Int]], grid: [Int], maxLevel: Int) -> HintStep? {
        let cellCount = size * size
        let full = (1 << (size + 1)) - 2
        let cageCount = sums.count
        var rowMask = Array(repeating: 0, count: size)
        var colMask = Array(repeating: 0, count: size)
        var placed = Array(repeating: 0, count: cageCount)
        var rest = [Int]()
        var openCount = Array(repeating: 0, count: cageCount)
        for total in sums {
            rest.append(total)
        }
        var index = 0
        while index < cellCount {
            let value = grid[index]
            let id = cages[index]
            if value > 0 {
                let bit = (1 << value)
                rowMask[index / size] = (rowMask[index / size] | bit)
                colMask[index % size] = (colMask[index % size] | bit)
                placed[id] = (placed[id] | bit)
                rest[id] -= value
            } else {
                openCount[id] += 1
            }
            index += 1
        }

        // Level 1: a block with one open square.
        var id = 0
        while id < cageCount {
            if openCount[id] == 1 && rest[id] >= 1 && rest[id] <= size {
                var target = -1
                for cell in cageCells[id] {
                    if grid[cell] == 0 { target = cell }
                }
                let value = rest[id]
                if cageCells[id].count == 1 {
                    return HintStep(cells: [target], values: [value], because: cageCells[id],
                                    english: "This block of one square has sum \(value), so \(value) goes here.",
                                    dutch: "Dit blok van één vak heeft som \(value), dus hier staat \(value).",
                                    level: 1)
                }
                let there = sumText(placed[id], size)
                return HintStep(cells: [target], values: [value], because: cageCells[id],
                                english: "The block adds up to \(sums[id]) and \(there) is already there: \(value) goes here.",
                                dutch: "Het blok telt op tot \(sums[id]) en er staat al \(there): hier komt \(value).",
                                level: 1)
            }
            id += 1
        }

        // Level 1: a row or column with one open square.
        var line = 0
        while line < size * 2 {
            let isRow = line < size
            let fixed = isRow ? line : line - size
            let mask = isRow ? rowMask[fixed] : colMask[fixed]
            let missing = (full & (~mask))
            if SumsBits.count(missing) == 1 {
                var target = -1
                var cells = [Int]()
                var position = 0
                while position < size {
                    let cell = lineCell(size: size, isRow: isRow, line: fixed, position: position)
                    cells.append(cell)
                    if grid[cell] == 0 { target = cell }
                    position += 1
                }
                if target >= 0 {
                    let value = SumsBits.lowest(missing, size)
                    let name = lineName(isRow: isRow, line: fixed)
                    let have = numbers(mask, size)
                    return HintStep(cells: [target], values: [value], because: cells,
                                    english: "\(name[0].capitalized) already has \(have[0]): only \(value) is missing.",
                                    dutch: "In \(name[1]) staan \(have[1]) al: alleen \(value) ontbreekt nog.",
                                    level: 1)
                }
            }
            line += 1
        }

        // The sets of numbers each block's open squares can still hold.
        var comboLists = [[Int]]()
        var union = [Int]()
        id = 0
        while id < cageCount {
            var list = [Int]()
            if openCount[id] > 0 {
                list = combos(avail: (full & (~placed[id])), count: openCount[id], target: rest[id], size: size)
            }
            var all = 0
            for combo in list {
                all = (all | combo)
            }
            comboLists.append(list)
            union.append(all)
            id += 1
        }

        // Level 1: one set of numbers, and all but one stand in the square's row or column.
        id = 0
        while id < cageCount {
            if comboLists[id].count == 1 && openCount[id] >= 2 {
                let combo = comboLists[id][0]
                for cell in cageCells[id] {
                    if grid[cell] != 0 { continue }
                    let row = cell / size
                    let col = cell % size
                    let blocked = (combo & (rowMask[row] | colMask[col]))
                    let left = (combo & (~blocked))
                    if SumsBits.count(left) == 1 {
                        let value = SumsBits.lowest(left, size)
                        let start = head(sum: sums[id], rest: rest[id], open: openCount[id])
                        let sets = sumText(combo, size)
                        let there = alreadyThere(blocked, size: size, row: row, col: col, rowMask: rowMask[row], colMask: colMask[col])
                        var because = cageCells[id]
                        for holder in holders(cell, blocked, grid, size) {
                            if !because.contains(holder) { because.append(holder) }
                        }
                        return HintStep(cells: [cell], values: [value], because: because,
                                        english: "\(start[0]): \(sets). \(there[0]), so \(value) goes here.",
                                        dutch: "\(start[1]): \(sets). \(there[1]), dus hier \(value).",
                                        level: 1)
                    }
                }
            }
            id += 1
        }
        if maxLevel < 2 { return nil }

        // Level 2: what the block can hold, minus the square's row and column.
        var simple = Array(repeating: 0, count: cellCount)
        index = 0
        while index < cellCount {
            if grid[index] == 0 {
                simple[index] = (union[cages[index]] & (~(rowMask[index / size] | colMask[index % size])))
            }
            index += 1
        }
        index = 0
        while index < cellCount {
            if grid[index] == 0 && SumsBits.count(simple[index]) == 1 {
                let cell = index
                let cage = cages[cell]
                let row = cell / size
                let col = cell % size
                let value = SumsBits.lowest(simple[cell], size)
                let lines = (rowMask[row] | colMask[col])
                if SumsBits.count((full & (~lines))) == 1 {
                    var because = [Int]()
                    var k = 0
                    while k < size {
                        because.append(row * size + k)
                        if k != row { because.append(k * size + col) }
                        k += 1
                    }
                    let have = numbers(lines, size)
                    return HintStep(cells: [cell], values: [value], because: because,
                                    english: "Row \(row + 1) and column \(col + 1) together already have \(have[0]): only \(value) fits here.",
                                    dutch: "Rij \(row + 1) en kolom \(col + 1) hebben samen al \(have[1]): hier past alleen \(value).",
                                    level: 2)
                }
                let blocked = (union[cage] & lines)
                let start = head(sum: sums[cage], rest: rest[cage], open: openCount[cage])
                let there = alreadyThere(blocked, size: size, row: row, col: col, rowMask: rowMask[row], colMask: colMask[col])
                var because = cageCells[cage]
                for holder in holders(cell, blocked, grid, size) {
                    if !because.contains(holder) { because.append(holder) }
                }
                if comboLists[cage].count <= 3 {
                    let sets = options(comboLists[cage], size)
                    return HintStep(cells: [cell], values: [value], because: because,
                                    english: "\(start[0]): \(sets[0]). \(there[0]), so \(value) goes here.",
                                    dutch: "\(start[1]): \(sets[1]). \(there[1]), dus hier \(value).",
                                    level: 2)
                }
                let can = numbers(union[cage], size)
                return HintStep(cells: [cell], values: [value], because: because,
                                english: "\(start[0]): only \(can[0]) can be in it. \(there[0]), so \(value) goes here.",
                                dutch: "\(start[1]): daar kunnen alleen \(can[1]) in. \(there[1]), dus hier \(value).",
                                level: 2)
            }
            index += 1
        }

        // The numbers a square can hold when its block's combinations are tried against the
        // rows and columns of all the block's squares.
        var strong = simple
        id = 0
        while id < cageCount {
            if openCount[id] >= 2 {
                var openCells = [Int]()
                var allowed = [Int]()
                for cell in cageCells[id] {
                    if grid[cell] == 0 {
                        openCells.append(cell)
                        allowed.append(simple[cell])
                    }
                }
                let ways = assignments(allowed: allowed, target: rest[id], size: size)
                var k = 0
                while k < openCells.count {
                    strong[openCells[k]] = ways[k]
                    k += 1
                }
            }
            id += 1
        }
        // Level 2, then level 3.
        var pass = 2
        while pass <= 3 && pass <= maxLevel {
            // A number with one place left in a row or column.
            line = 0
            while line < size * 2 {
                let isRow = line < size
                let fixed = isRow ? line : line - size
                let mask = isRow ? rowMask[fixed] : colMask[fixed]
                var value = 1
                while value <= size {
                    if !SumsBits.has(mask, value) {
                        var places = 0
                        var place = -1
                        var others = 0
                        var crossed = 0
                        var cells = [Int]()
                        var position = 0
                        while position < size {
                            let cell = lineCell(size: size, isRow: isRow, line: fixed, position: position)
                            cells.append(cell)
                            if grid[cell] == 0 {
                                if SumsBits.has(simple[cell], value) {
                                    places += 1
                                    place = cell
                                } else {
                                    others += 1
                                    let crossMask = isRow ? colMask[cell % size] : rowMask[cell / size]
                                    if SumsBits.has(crossMask, value) {
                                        crossed += 1
                                        for holder in holders(cell, (1 << value), grid, size) {
                                            if !cells.contains(holder) { cells.append(holder) }
                                        }
                                    }
                                }
                            }
                            position += 1
                        }
                        // Easy to see when every other square is ruled out by a number in its
                        // column (or row), or when there are at most two others to check.
                        let plain = crossed == others || others <= 2
                        if places == 1 && others > 0 && plain == (pass == 2) {
                            let name = lineName(isRow: isRow, line: fixed)
                            let crossEnglish = isRow ? "column" : "row"
                            let crossDutch = isRow ? "kolom" : "rij"
                            if crossed == others {
                                return HintStep(cells: [place], values: [value], because: cells,
                                                english: "\(name[0].capitalized) still needs a \(value). Every other open square has a \(value) in its \(crossEnglish), so it goes here.",
                                                dutch: "\(name[1].capitalized) mist nog een \(value). Bij elk ander leeg vak staat al een \(value) in de \(crossDutch), dus hij komt hier.",
                                                level: 2)
                            }
                            return HintStep(cells: [place], values: [value], because: cells,
                                            english: "\(name[0].capitalized) still needs a \(value). In the other open squares it clashes with the \(crossEnglish) or does not fit the block, so it goes here.",
                                            dutch: "\(name[1].capitalized) mist nog een \(value). In de andere lege vakken botst hij met de \(crossDutch) of past hij niet in het blok, dus hij komt hier.",
                                            level: plain ? 2 : 3)
                        }
                    }
                    value += 1
                }
                line += 1
            }

            index = 0
            while index < cellCount {
                let cage = cages[index]
                let few = comboLists[cage].count <= 2 || (openCount[cage] == 2 && comboLists[cage].count <= 3)
                if grid[index] == 0 && SumsBits.count(strong[index]) == 1 && (pass == 3 || few) {
                    let value = SumsBits.lowest(strong[index], size)
                    let start = head(sum: sums[cage], rest: rest[cage], open: openCount[cage])
                    if few {
                        let sets = options(comboLists[cage], size)
                        return HintStep(cells: [index], values: [value], because: cageCells[cage],
                                        english: "\(start[0]): \(sets[0]). With the rows and columns of these squares, only \(value) fits here.",
                                        dutch: "\(start[1]): \(sets[1]). Met de rijen en kolommen van deze vakken past hier alleen \(value).",
                                        level: 2)
                    }
                    return HintStep(cells: [index], values: [value], because: cageCells[cage],
                                    english: "\(start[0]). Try what fits the rows and columns of these squares: only \(value) is left here.",
                                    dutch: "\(start[1]). Probeer wat past bij de rijen en kolommen van deze vakken: hier blijft alleen \(value) over.",
                                    level: 3)
                }
                index += 1
            }
            pass += 1
        }
        if maxLevel < 3 { return nil }

        // Level 3: one line on its own, with what each square's block allows.
        line = 0
        while line < size * 2 {
            let isRow = line < size
            let fixed = isRow ? line : line - size
            let mask = isRow ? rowMask[fixed] : colMask[fixed]
            let missing = (full & (~mask))
            var cells = [Int]()
            var openCells = [Int]()
            var allowed = [Int]()
            var position = 0
            while position < size {
                let cell = lineCell(size: size, isRow: isRow, line: fixed, position: position)
                cells.append(cell)
                if grid[cell] == 0 {
                    openCells.append(cell)
                    allowed.append(strong[cell])
                }
                position += 1
            }
            if openCells.count >= 2 {
                var target = 0
                var value = 1
                while value <= size {
                    if SumsBits.has(missing, value) { target += value }
                    value += 1
                }
                let ways = assignments(allowed: allowed, target: target, size: size)
                var k = 0
                while k < openCells.count {
                    if SumsBits.count(ways[k]) == 1 {
                        let found = SumsBits.lowest(ways[k], size)
                        let name = lineName(isRow: isRow, line: fixed)
                        let need = numbers(missing, size)
                        return HintStep(cells: [openCells[k]], values: [found], because: cells,
                                        english: "\(name[0].capitalized) still needs \(need[0]). Look at what each square's block allows: it only works with \(found) here.",
                                        dutch: "\(name[1].capitalized) mist nog \(need[1]). Kijk per vak wat het blok toelaat: het kan alleen met \(found) hier.",
                                        level: 3)
                    }
                    k += 1
                }
            }
            line += 1
        }
        return nil
    }
}

/// What `SumsReasoner.solve` did: the board it reached, and per step the square and level.
struct SumsTrace {
    let solved: Bool
    let grid: [Int]
    let cells: [Int]
    let levels: [Int]
}

/// Something that cannot be on a board, found by `SumsReasoner.trouble`.
struct SumsTrouble {
    let kind: Int
    let cells: [Int]
    let number: Int
}
