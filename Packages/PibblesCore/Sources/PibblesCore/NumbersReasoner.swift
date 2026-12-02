import Foundation

/// A move the Signs reasoner found, before it is put into words.
struct NumbersMove {
    let cell: Int
    let value: Int
    let level: Int
    /// -1: the only number that fits the square. Else the line in which the number has one
    /// place left: a row (0 ..< size) or a column (size ..< 2 × size).
    let unit: Int
}

/// Reasons out a Signs (Numbers) puzzle the way a player does. Grid: 0 empty, else 1…size.
/// Every step puts one number on the board.
///
/// Level 1, read straight from the board. A number cannot go in a square when it already
/// stands in the row or column, when a sign next to a placed number forbids it (smaller
/// than a 3: not 3 or more), or when it is the largest (smallest) number while a sign says
/// an open neighbour is larger (smaller). With that:
/// - only one number fits a square;
/// - a number has only one place left in a row or column.
/// Level 2, the same two questions after following the signs further: an open neighbour
/// that is itself at least 2 (by its own signs, row and column) makes this square at least
/// 3, and so on along a chain of signs.
/// Level 3 is only the last resort of `next` (a square from the solution); the generator
/// never needs it.
public enum NumbersReasoner {
    /// The hardest step the reasoner itself can find.
    public static let hardest = 2

    /// The next move from the player's board. A wrong square is put right first, with the
    /// reason: the rule it breaks, or how the board gets stuck with it. Nil when the board
    /// is full and right.
    public static func next(_ puzzle: NumbersPuzzle, values: [Int]) -> HintStep? {
        let size = puzzle.size
        let count = size * size
        if size <= 0 || values.count != count || puzzle.solution.count != count { return nil }
        let signs = signTable(size: size, relations: puzzle.relations)
        // A wrong square first: one that visibly breaks a rule, else one that can be shown
        // to get stuck, else the first one with only the right number.
        var firstWrong = -1
        var index = 0
        while index < count {
            if values[index] != 0 && values[index] != puzzle.solution[index] {
                if firstWrong < 0 { firstWrong = index }
                if let fix = brokenRule(size: size, signs: signs, values: values, cell: index, right: puzzle.solution[index]) { return fix }
            }
            index += 1
        }
        if firstWrong >= 0 {
            // The board without its mistakes: the proof leans only on numbers that are right.
            var clean = values
            index = 0
            while index < count {
                if clean[index] != puzzle.solution[index] { clean[index] = 0 }
                index += 1
            }
            index = 0
            while index < count {
                if values[index] != 0 && values[index] != puzzle.solution[index] {
                    if let fix = stuckProof(size: size, signs: signs, clean: clean, cell: index, wrong: values[index], right: puzzle.solution[index]) { return fix }
                }
                index += 1
            }
            let right = puzzle.solution[firstWrong]
            return HintStep(cells: [firstWrong], values: [right], because: [Int](),
                            english: "This square is not right: it has to be \(right).",
                            dutch: "Dit vak klopt niet: hier hoort \(right).",
                            level: 1, isFix: true)
        }
        if let found = step(size: size, relations: puzzle.relations, grid: values, maxLevel: hardest) {
            if found.cells.count == 1 && found.values[0] == puzzle.solution[found.cells[0]] { return found }
        }
        index = 0
        while index < count {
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

    /// Solves from the givens with steps up to `maxLevel`. Nil when the reasoner gets stuck
    /// or meets a contradiction.
    public static func grade(size: Int, givens: [Int], relations: [NumbersRelation], maxLevel: Int) -> PuzzleGrade? {
        if size <= 0 || givens.count != size * size { return nil }
        let signs = signTable(size: size, relations: relations)
        var grid = givens
        var open = 0
        for value in grid {
            if value == 0 { open += 1 }
        }
        var level = 0
        var steps = 0
        var hard = 0
        while open > 0 {
            guard let move = find(size: size, signs: signs, grid: grid, maxLevel: maxLevel) else { return nil }
            grid[move.cell] = move.value
            open -= 1
            steps += 1
            if move.level > 1 { hard += 1 }
            if move.level > level { level = move.level }
        }
        let solved = NumbersPuzzle(size: size, givens: givens, relations: relations, solution: grid)
        if !NumbersRules.isSolved(solved, values: grid) { return nil }
        return PuzzleGrade(level: level, steps: steps, hardSteps: hard)
    }

    /// The first step found on this board, in words. Level 1 before level 2; within a level
    /// the squares with one number first, then rows and columns with one place for a number.
    static func step(size: Int, relations: [NumbersRelation], grid: [Int], maxLevel: Int) -> HintStep? {
        if size <= 0 || grid.count != size * size { return nil }
        let signs = signTable(size: size, relations: relations)
        guard let move = find(size: size, signs: signs, grid: grid, maxLevel: maxLevel) else { return nil }
        return describe(size: size, signs: signs, grid: grid, move: move)
    }

    // MARK: Signs as a table

    static let left = 0
    static let right = 1
    static let up = 2
    static let down = 3
    /// The neighbour is larger than the square (the square is the small side of the sign).
    static let larger = 1
    /// The neighbour is smaller than the square.
    static let smaller = 2

    /// Per square four entries (left, right, up, down): 0 no sign, `larger` or `smaller`.
    /// Signs between squares that are not neighbours are left out.
    static func signTable(size: Int, relations: [NumbersRelation]) -> [Int] {
        let count = size * size
        var table = Array(repeating: 0, count: count * 4)
        for relation in relations {
            let lo = relation.lo
            let hi = relation.hi
            if lo < 0 || lo >= count || hi < 0 || hi >= count { continue }
            var direction = -1
            if hi == lo + 1 && lo / size == hi / size { direction = right }
            if hi == lo - 1 && lo / size == hi / size { direction = left }
            if hi == lo + size { direction = down }
            if hi == lo - size { direction = up }
            if direction < 0 { continue }
            table[lo * 4 + direction] = larger
            // Left and right, up and down are each other's opposite: 0↔1, 2↔3.
            let back = direction == left ? right : (direction == right ? left : (direction == up ? down : up))
            table[hi * 4 + back] = smaller
        }
        return table
    }

    static func neighbour(size: Int, cell: Int, direction: Int) -> Int {
        if direction == left { return cell - 1 }
        if direction == right { return cell + 1 }
        if direction == up { return cell - size }
        return cell + size
    }

    /// The values 1 … value - 1 as a mask.
    static func below(_ value: Int) -> Int {
        if value <= 1 { return 0 }
        return (1 << value) - 2
    }

    /// The values value + 1 … size as a mask.
    static func above(_ value: Int, _ size: Int) -> Int {
        let full = (1 << (size + 1)) - 2
        if value < 1 { return full }
        return full & (~((1 << (value + 1)) - 1))
    }

    // MARK: Candidates

    /// Level 1: per square the numbers that can still go there, read from the board (see
    /// the type's comment). A placed square has its own number. Nil when a square has none.
    static func directMasks(size: Int, signs: [Int], grid: [Int]) -> [Int]? {
        let masks = rawMasks(size: size, signs: signs, grid: grid)
        for mask in masks {
            if mask == 0 { return nil }
        }
        return masks
    }

    /// The same, with 0 for a square where no number fits.
    static func rawMasks(size: Int, signs: [Int], grid: [Int]) -> [Int] {
        let count = size * size
        let full = (1 << (size + 1)) - 2
        var rowMask = Array(repeating: 0, count: size)
        var colMask = Array(repeating: 0, count: size)
        var cell = 0
        while cell < count {
            let value = grid[cell]
            if value != 0 {
                rowMask[cell / size] = rowMask[cell / size] | (1 << value)
                colMask[cell % size] = colMask[cell % size] | (1 << value)
            }
            cell += 1
        }
        var masks = [Int]()
        cell = 0
        while cell < count {
            let value = grid[cell]
            if value != 0 {
                masks.append(1 << value)
                cell += 1
                continue
            }
            var mask = full & (~rowMask[cell / size]) & (~colMask[cell % size])
            var direction = 0
            while direction < 4 {
                let sign = signs[cell * 4 + direction]
                if sign != 0 {
                    let other = grid[neighbour(size: size, cell: cell, direction: direction)]
                    if sign == larger {
                        mask = mask & (other != 0 ? below(other) : below(size))
                    } else {
                        mask = mask & (other != 0 ? above(other, size) : above(1, size))
                    }
                }
                direction += 1
            }
            masks.append(mask)
            cell += 1
        }
        return masks
    }

    /// Level 2: the smallest and largest number per square after following the signs from
    /// the level 1 candidates: a square is above the smallest number of every smaller
    /// neighbour and below the largest of every larger one, repeated until nothing changes.
    /// The smallest numbers come first, then (from index size × size) the largest. Nil on a
    /// contradiction.
    static func chainBounds(size: Int, signs: [Int], masks: [Int]) -> [Int]? {
        let work = chainWork(size: size, signs: signs, masks: masks)
        if work.count == 1 { return nil }
        return work
    }

    /// The same; on a contradiction a list of one: the square where no number is left.
    static func chainWork(size: Int, signs: [Int], masks: [Int]) -> [Int] {
        let count = size * size
        var low = [Int]()
        var high = [Int]()
        for mask in masks {
            low.append(NumbersBits.lowest(mask, size))
            high.append(NumbersBits.highest(mask, size))
        }
        var changed = true
        while changed {
            changed = false
            var cell = 0
            while cell < count {
                var base = low[cell]
                var top = high[cell]
                var direction = 0
                while direction < 4 {
                    let sign = signs[cell * 4 + direction]
                    if sign != 0 {
                        let other = neighbour(size: size, cell: cell, direction: direction)
                        if sign == smaller && low[other] + 1 > base { base = low[other] + 1 }
                        if sign == larger && high[other] - 1 < top { top = high[other] - 1 }
                    }
                    direction += 1
                }
                if base > low[cell] || top < high[cell] {
                    let rest = masks[cell] & above(base - 1, size) & below(top + 1)
                    if rest == 0 { return [cell] }
                    low[cell] = NumbersBits.lowest(rest, size)
                    high[cell] = NumbersBits.highest(rest, size)
                    changed = true
                }
                cell += 1
            }
        }
        for value in high { low.append(value) }
        return low
    }

    static func chainMasks(size: Int, masks: [Int], bounds: [Int]) -> [Int] {
        let count = size * size
        var result = [Int]()
        var cell = 0
        while cell < count {
            result.append(masks[cell] & above(bounds[cell] - 1, size) & below(bounds[count + cell] + 1))
            cell += 1
        }
        return result
    }

    // MARK: Finding a move

    static func find(size: Int, signs: [Int], grid: [Int], maxLevel: Int) -> NumbersMove? {
        guard let direct = directMasks(size: size, signs: signs, grid: grid) else { return nil }
        if let move = single(size: size, grid: grid, masks: direct, level: 1) { return move }
        if maxLevel < 2 { return nil }
        guard let bounds = chainBounds(size: size, signs: signs, masks: direct) else { return nil }
        return single(size: size, grid: grid, masks: chainMasks(size: size, masks: direct, bounds: bounds), level: 2)
    }

    static func unitCell(size: Int, unit: Int, position: Int) -> Int {
        if unit < size { return unit * size + position }
        return position * size + (unit - size)
    }

    /// An open square with one candidate; else a number with one open place in a line.
    static func single(size: Int, grid: [Int], masks: [Int], level: Int) -> NumbersMove? {
        let count = size * size
        var cell = 0
        while cell < count {
            if grid[cell] == 0 {
                let value = NumbersBits.single(masks[cell], size)
                if value != 0 { return NumbersMove(cell: cell, value: value, level: level, unit: -1) }
            }
            cell += 1
        }
        var unit = 0
        while unit < size * 2 {
            var value = 1
            while value <= size {
                var places = 0
                var place = -1
                var placed = false
                var position = 0
                while position < size {
                    let index = unitCell(size: size, unit: unit, position: position)
                    if grid[index] == value { placed = true }
                    if grid[index] == 0 && NumbersBits.has(masks[index], value) {
                        places += 1
                        place = index
                    }
                    position += 1
                }
                if !placed && places == 1 {
                    return NumbersMove(cell: place, value: value, level: level, unit: unit)
                }
                value += 1
            }
            unit += 1
        }
        return nil
    }

    // MARK: Mistakes

    static func direction(size: Int, from cell: Int, to other: Int) -> Int {
        if other == cell - 1 { return left }
        if other == cell + 1 { return right }
        if other == cell - size { return up }
        return down
    }

    /// The player's number breaks a rule that shows on the board: twice in a line, or a sign.
    static func brokenRule(size: Int, signs: [Int], values: [Int], cell: Int, right: Int) -> HintStep? {
        let wrong = values[cell]
        var grid = values
        grid[cell] = 0
        let reason = directReason(size: size, signs: signs, grid: grid, cell: cell, value: wrong)
        if reason[0] == 0 { return nil }
        var english = ""
        var dutch = ""
        if reason[0] == inRow {
            english = "With \(wrong) here, row \(cell / size + 1) has two \(wrong)s."
            dutch = "Met \(wrong) hier staat er twee keer \(wrong) in rij \(cell / size + 1)."
        } else if reason[0] == inColumn {
            english = "With \(wrong) here, column \(cell % size + 1) has two \(wrong)s."
            dutch = "Met \(wrong) hier staat er twee keer \(wrong) in kolom \(cell % size + 1)."
        } else {
            let way = direction(size: size, from: cell, to: reason[1])
            if reason[0] == tooBig {
                english = "\(wrong) is too big here: the sign makes this square smaller than \(squareEnglish[way])."
                dutch = "\(wrong) is hier te groot: door het teken is dit vak kleiner dan \(squareDutch[way])."
            } else {
                english = "\(wrong) is too small here: the sign makes this square larger than \(squareEnglish[way])."
                dutch = "\(wrong) is hier te klein: door het teken is dit vak groter dan \(squareDutch[way])."
            }
        }
        return HintStep(cells: [cell], values: [right], because: [reason[1]],
                        english: "\(english) It has to be \(right) here.", dutch: "\(dutch) Hier hoort \(right).",
                        level: 1, isFix: true)
    }

    /// What is impossible on this board: [1, square] no number fits the square; [2, line,
    /// number] the number has no place left in the row or column; [0] nothing found.
    static func trouble(size: Int, signs: [Int], grid: [Int]) -> [Int] {
        let raw = rawMasks(size: size, signs: signs, grid: grid)
        var cell = 0
        while cell < raw.count {
            if raw[cell] == 0 { return [1, cell] }
            cell += 1
        }
        let direct = noPlace(size: size, grid: grid, masks: raw)
        if direct[0] != 0 { return direct }
        let work = chainWork(size: size, signs: signs, masks: raw)
        if work.count == 1 { return [1, work[0]] }
        return noPlace(size: size, grid: grid, masks: chainMasks(size: size, masks: raw, bounds: work))
    }

    static func noPlace(size: Int, grid: [Int], masks: [Int]) -> [Int] {
        var unit = 0
        while unit < size * 2 {
            var value = 1
            while value <= size {
                var found = false
                var position = 0
                while position < size {
                    if NumbersBits.has(masks[unitCell(size: size, unit: unit, position: position)], value) { found = true }
                    position += 1
                }
                if !found { return [2, unit, value] }
                value += 1
            }
            unit += 1
        }
        return [0]
    }

    /// Proof that `wrong` cannot stand in `cell`: with it on the (otherwise right) board, the
    /// reasoner's own forced steps lead to a square without a number or a number without a
    /// place. Nil when the reasoner does not get that far.
    static func stuckProof(size: Int, signs: [Int], clean: [Int], cell: Int, wrong: Int, right: Int) -> HintStep? {
        let count = size * size
        var grid = clean
        grid[cell] = wrong
        var steps = 0
        while steps <= count {
            let found = trouble(size: size, signs: signs, grid: grid)
            if found[0] != 0 {
                var because = [Int]()
                var english = "With \(wrong) here"
                var dutch = "Met \(wrong) hier"
                if steps > 0 {
                    english += " it gets stuck: fill in what follows and"
                    dutch += " loopt het vast: vul in wat volgt en"
                } else {
                    english += ","
                }
                if found[0] == 1 {
                    because = [found[1]]
                    english += " no number fits in the marked square any more."
                    dutch += steps > 0 ? " in het gemarkeerde vak past geen getal meer." : " past er in het gemarkeerde vak geen getal meer."
                } else {
                    let isRow = found[1] < size
                    let lineNumber = (isRow ? found[1] : found[1] - size) + 1
                    var position = 0
                    while position < size {
                        let index = unitCell(size: size, unit: found[1], position: position)
                        if index != cell && clean[index] == 0 { because.append(index) }
                        position += 1
                    }
                    english += " \(found[2]) has no place left in \(isRow ? "row" : "column") \(lineNumber)."
                    dutch += steps > 0 ? " er is" : " is er"
                    dutch += " in \(isRow ? "rij" : "kolom") \(lineNumber) geen plek meer voor \(found[2])."
                }
                return HintStep(cells: [cell], values: [right], because: because,
                                english: "\(english) It has to be \(right) here.", dutch: "\(dutch) Hier hoort \(right).",
                                level: 1, isFix: true)
            }
            guard let move = find(size: size, signs: signs, grid: grid, maxLevel: hardest) else { return nil }
            grid[move.cell] = move.value
            steps += 1
        }
        return nil
    }

    // MARK: Words

    static let squareEnglish = ["the square on the left", "the square on the right", "the square above", "the square below"]
    static let squareEnglishStart = ["The square on the left", "The square on the right", "The square above", "The square below"]
    static let squareDutch = ["het vak links", "het vak rechts", "het vak erboven", "het vak eronder"]
    static let squareDutchStart = ["Het vak links", "Het vak rechts", "Het vak erboven", "Het vak eronder"]

    static let inRow = 1
    static let inColumn = 2
    static let tooBig = 3
    static let tooSmall = 4

    /// Why `value` cannot go in the open square `cell` at level 1: [reason, square that
    /// shows it]. Reason 0 when it can go there.
    static func directReason(size: Int, signs: [Int], grid: [Int], cell: Int, value: Int) -> [Int] {
        let row = cell / size
        let col = cell % size
        var k = 0
        while k < size {
            if grid[row * size + k] == value { return [inRow, row * size + k] }
            k += 1
        }
        k = 0
        while k < size {
            if grid[k * size + col] == value { return [inColumn, k * size + col] }
            k += 1
        }
        var direction = 0
        while direction < 4 {
            let sign = signs[cell * 4 + direction]
            if sign != 0 {
                let index = neighbour(size: size, cell: cell, direction: direction)
                let other = grid[index]
                if sign == larger {
                    if (other != 0 && value >= other) || (other == 0 && value == size) { return [tooBig, index] }
                } else {
                    if (other != 0 && value <= other) || (other == 0 && value == 1) { return [tooSmall, index] }
                }
            }
            direction += 1
        }
        return [0, -1]
    }

    /// "1", "1 and 2", "1, 2 and 4".
    static func list(_ values: [Int], _ word: String) -> String {
        var text = ""
        var k = 0
        while k < values.count {
            if k > 0 { text += k == values.count - 1 ? " \(word) " : ", " }
            text += "\(values[k])"
            k += 1
        }
        return text
    }

    static func join(_ parts: [String], _ word: String) -> String {
        var text = ""
        var k = 0
        while k < parts.count {
            if k > 0 { text += k == parts.count - 1 ? " \(word) " : ", " }
            text += parts[k]
            k += 1
        }
        return text
    }

    static func add(_ cell: Int, to cells: [Int]) -> [Int] {
        if cell < 0 || cells.contains(cell) { return cells }
        var copy = cells
        copy.append(cell)
        return copy
    }

    static func describe(size: Int, signs: [Int], grid: [Int], move: NumbersMove) -> HintStep {
        if move.unit >= 0 { return describePlace(size: size, signs: signs, grid: grid, move: move) }
        let cell = move.cell
        let value = move.value
        let count = size * size
        var because = [Int]()
        var english = ""
        var dutch = ""
        // Numbers the signs rule out after following them (level 2): below `least`, above `most`.
        var least = 1
        var most = size
        if move.level >= 2, let direct = directMasks(size: size, signs: signs, grid: grid),
           let bounds = chainBounds(size: size, signs: signs, masks: direct) {
            let needLow = (direct[cell] & below(value)) != 0
            let needHigh = (direct[cell] & above(value, size)) != 0
            var lowSquare = -1
            var highSquare = -1
            var lowDirection = 0
            var highDirection = 0
            var direction = 0
            while direction < 4 {
                let sign = signs[cell * 4 + direction]
                let other = neighbour(size: size, cell: cell, direction: direction)
                if needLow && sign == smaller && (lowSquare < 0 || bounds[other] > bounds[lowSquare]) {
                    lowSquare = other
                    lowDirection = direction
                }
                if needHigh && sign == larger && (highSquare < 0 || bounds[count + other] < bounds[count + highSquare]) {
                    highSquare = other
                    highDirection = direction
                }
                direction += 1
            }
            var chain = false
            var line = false
            if lowSquare >= 0 {
                least = bounds[lowSquare] + 1
                because = add(lowSquare, to: because)
                let how = trace(size: size, signs: signs, grid: grid, masks: direct, bounds: bounds, from: lowSquare, upward: false)
                if how[0] == 1 { chain = true }
                if how[1] == 1 { line = true }
            }
            if highSquare >= 0 {
                most = bounds[count + highSquare] - 1
                because = add(highSquare, to: because)
                let how = trace(size: size, signs: signs, grid: grid, masks: direct, bounds: bounds, from: highSquare, upward: true)
                if how[0] == 1 { chain = true }
                if how[1] == 1 { line = true }
            }
            var whyEnglish = ""
            var whyDutch = ""
            if chain && line {
                whyEnglish = " (signs, row and column)"
                whyDutch = " (tekens, rij en kolom)"
            } else if chain {
                whyEnglish = " (follow the signs)"
                whyDutch = " (volg de tekens)"
            } else if line {
                whyEnglish = " (see its row and column)"
                whyDutch = " (zie zijn rij en kolom)"
            }
            if lowSquare >= 0 && highSquare >= 0 {
                english = "\(squareEnglishStart[lowDirection]) is at least \(least - 1) and \(squareEnglish[highDirection]) at most \(most + 1)\(whyEnglish), so this one "
                dutch = "\(squareDutchStart[lowDirection]) is minstens \(least - 1) en \(squareDutch[highDirection]) hoogstens \(most + 1)\(whyDutch), dus "
                if least == most {
                    english += "must be \(value)."
                    dutch += "hier komt \(value)."
                } else {
                    english += "is \(least) to \(most)."
                    dutch += "dit vak is \(least) tot \(most)."
                }
            } else if lowSquare >= 0 {
                english = "\(squareEnglishStart[lowDirection]) is at least \(least - 1)\(whyEnglish), so this one "
                dutch = "\(squareDutchStart[lowDirection]) is minstens \(least - 1)\(whyDutch), dus "
                if least == size {
                    english += "must be \(value)."
                    dutch += "hier komt \(value)."
                } else {
                    english += "is at least \(least)."
                    dutch += "dit vak is minstens \(least)."
                }
            } else if highSquare >= 0 {
                english = "\(squareEnglishStart[highDirection]) is at most \(most + 1)\(whyEnglish), so this one "
                dutch = "\(squareDutchStart[highDirection]) is hoogstens \(most + 1)\(whyDutch), dus "
                if most == 1 {
                    english += "must be \(value)."
                    dutch += "hier komt \(value)."
                } else {
                    english += "is at most \(most)."
                    dutch += "dit vak is hoogstens \(most)."
                }
            }
        }

        // The other numbers from `least` to `most`: each with what shows on the board.
        var rowValues = [Int]()
        var colValues = [Int]()
        var bigValues = [Int]()
        var smallValues = [Int]()
        var candidate = least
        while candidate <= most {
            if candidate != value {
                let reason = directReason(size: size, signs: signs, grid: grid, cell: cell, value: candidate)
                if reason[0] == inRow { rowValues.append(candidate) }
                if reason[0] == inColumn { colValues.append(candidate) }
                if reason[0] == tooBig { bigValues.append(candidate) }
                if reason[0] == tooSmall { smallValues.append(candidate) }
                because = add(reason[1], to: because)
            }
            candidate += 1
        }
        var partsEnglish = [String]()
        var partsDutch = [String]()
        if !rowValues.isEmpty {
            partsEnglish.append("\(list(rowValues, "and")) \(rowValues.count == 1 ? "is" : "are") already in row \(cell / size + 1)")
            partsDutch.append("\(list(rowValues, "en")) \(rowValues.count == 1 ? "staat" : "staan") al in rij \(cell / size + 1)")
        }
        if !colValues.isEmpty {
            if rowValues.isEmpty {
                partsEnglish.append("\(list(colValues, "and")) \(colValues.count == 1 ? "is" : "are") already in column \(cell % size + 1)")
                partsDutch.append("\(list(colValues, "en")) \(colValues.count == 1 ? "staat" : "staan") al in kolom \(cell % size + 1)")
            } else {
                partsEnglish.append("\(list(colValues, "and")) in column \(cell % size + 1)")
                partsDutch.append("\(list(colValues, "en")) in kolom \(cell % size + 1)")
            }
        }
        if !smallValues.isEmpty {
            partsEnglish.append("\(list(smallValues, "and")) \(smallValues.count == 1 ? "is" : "are") too small for the sign")
            partsDutch.append("\(list(smallValues, "en")) \(smallValues.count == 1 ? "is" : "zijn") te klein door het teken")
        }
        if !bigValues.isEmpty {
            partsEnglish.append("\(list(bigValues, "and")) \(bigValues.count == 1 ? "is" : "are") too big for the sign")
            partsDutch.append("\(list(bigValues, "en")) \(bigValues.count == 1 ? "is" : "zijn") te groot door het teken")
        }
        if english.isEmpty {
            english = "Only \(value) fits here: \(join(partsEnglish, "and"))."
            dutch = "Hier past alleen \(value): \(join(partsDutch, "en"))."
        } else if !partsEnglish.isEmpty {
            english += " \(join(partsEnglish, "and")): only \(value) fits here."
            dutch += " \(join(partsDutch, "en")): hier past alleen \(value)."
        }
        return HintStep(cells: [cell], values: [value], because: because, english: english, dutch: dutch, level: move.level)
    }

    /// How the smallest (or, `upward`, the largest) number of an open square came about:
    /// [1 when signs further on count, 1 when numbers in its row or column count].
    static func trace(size: Int, signs: [Int], grid: [Int], masks: [Int], bounds: [Int], from: Int, upward: Bool) -> [Int] {
        let count = size * size
        var chain = 0
        var line = 0
        var current = from
        var guardCount = 0
        while guardCount < count {
            guardCount += 1
            if grid[current] != 0 { break }
            // The bound the signs give this square, and the neighbour it comes from.
            var bound = upward ? size : 1
            var source = -1
            var direction = 0
            while direction < 4 {
                let sign = signs[current * 4 + direction]
                let other = neighbour(size: size, cell: current, direction: direction)
                if !upward && sign == smaller && bounds[other] + 1 > bound {
                    bound = bounds[other] + 1
                    source = other
                }
                if upward && sign == larger && bounds[count + other] - 1 < bound {
                    bound = bounds[count + other] - 1
                    source = other
                }
                direction += 1
            }
            let own = upward ? bounds[count + current] : bounds[current]
            if own != bound { line = 1 }
            if source < 0 { break }
            chain = 1
            current = source
        }
        return [chain, line]
    }

    /// "In row 2, 4 can only go here": why each other open square of the line is out.
    static func describePlace(size: Int, signs: [Int], grid: [Int], move: NumbersMove) -> HintStep {
        let count = size * size
        let value = move.value
        let isRow = move.unit < size
        let lineNumber = (isRow ? move.unit : move.unit - size) + 1
        var bounds = [Int]()
        if move.level >= 2, let direct = directMasks(size: size, signs: signs, grid: grid),
           let found = chainBounds(size: size, signs: signs, masks: direct) {
            bounds = found
        }
        var because = [Int]()
        var others = 0
        var crossing = false
        var big = false
        var small = false
        var followed = false
        var position = 0
        while position < size {
            let index = unitCell(size: size, unit: move.unit, position: position)
            position += 1
            if index == move.cell || grid[index] != 0 { continue }
            others += 1
            let reason = directReason(size: size, signs: signs, grid: grid, cell: index, value: value)
            if reason[0] == inRow || reason[0] == inColumn { crossing = true }
            if reason[0] == tooBig { big = true }
            if reason[0] == tooSmall { small = true }
            because = add(reason[1], to: because)
            if reason[0] != 0 || bounds.count != count * 2 { continue }
            // Level 2: the signs, followed further, keep this square under or over the number.
            followed = true
            let isBig = value > bounds[count + index]
            if isBig { big = true } else { small = true }
            var direction = 0
            while direction < 4 {
                let sign = signs[index * 4 + direction]
                let other = neighbour(size: size, cell: index, direction: direction)
                if isBig && sign == larger && bounds[count + other] <= value {
                    because = add(other, to: because)
                    break
                }
                if !isBig && sign == smaller && bounds[other] >= value {
                    because = add(other, to: because)
                    break
                }
                direction += 1
            }
            because = add(index, to: because)
        }
        var partsEnglish = [String]()
        var partsDutch = [String]()
        if crossing {
            partsEnglish.append("the \(isRow ? "column" : "row") already has a \(value)")
            partsDutch.append("staat al een \(value) in de \(isRow ? "kolom" : "rij")")
        }
        let howEnglish = followed ? "if you follow the signs" : "for a sign"
        let howDutch = followed ? "als je de tekens volgt" : "door een teken"
        if big && small {
            partsEnglish.append("\(value) is too big or too small \(howEnglish)")
            partsDutch.append("is \(value) te groot of te klein \(howDutch)")
        } else if big {
            partsEnglish.append("\(value) is too big \(howEnglish)")
            partsDutch.append("is \(value) te groot \(howDutch)")
        } else if small {
            partsEnglish.append("\(value) is too small \(howEnglish)")
            partsDutch.append("is \(value) te klein \(howDutch)")
        }
        // The square of the move has its own mark.
        var shown = [Int]()
        for index in because {
            if index != move.cell { shown.append(index) }
        }
        let english = "In \(isRow ? "row" : "column") \(lineNumber), \(value) can only go here: in the other open square\(others == 1 ? "" : "s") \(join(partsEnglish, "or"))."
        let dutch = "In \(isRow ? "rij" : "kolom") \(lineNumber) kan \(value) alleen hier: in \(others == 1 ? "het andere open vak" : "de andere open vakken") \(join(partsDutch, "of"))."
        return HintStep(cells: [move.cell], values: [value], because: shown, english: english, dutch: dutch, level: move.level)
    }
}
