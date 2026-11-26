import Foundation

/// Reasons out a Duo (Logic) puzzle the way a player does. Grid: -1 empty, 0 teal, 1 purple.
///
/// Level 1, seen at a glance:
/// - two the same next to each other: the squares on both sides get the other colour;
/// - two the same with one square between them: that square gets the other colour;
/// - a row or column that already has half of one colour: the rest gets the other colour.
/// Level 2, one row or column on its own: of all the ways to finish the line (the right
/// count of each colour, never three the same), a square that gets the same colour in every
/// one of them.
public enum LogicReasoner {
    static let english = ["teal", "purple"]
    static let dutch = ["groen", "paars"]

    /// The next move from the player's board. A wrong square is put right first. Nil when
    /// the board is full and right.
    public static func next(_ puzzle: LogicPuzzle, values: [Int]) -> HintStep? {
        let size = puzzle.size
        if values.count != size * size || puzzle.solution.count != values.count { return nil }
        var index = 0
        while index < values.count {
            let value = values[index]
            if value != -1 && value != puzzle.solution[index] {
                let right = puzzle.solution[index]
                return HintStep(cells: [index], values: [right], because: [Int](),
                                english: "This square is not right: it has to be \(english[right]).",
                                dutch: "Dit vak klopt niet: het moet \(dutch[right]) zijn.",
                                level: 1, isFix: true)
            }
            index += 1
        }
        if let step = step(size: size, grid: values, maxLevel: 2) { return step }
        index = 0
        while index < values.count {
            if values[index] == -1 {
                let right = puzzle.solution[index]
                return HintStep(cells: [index], values: [right], because: [Int](),
                                english: "With the rest of the board, only \(english[right]) fits here.",
                                dutch: "Met de rest van het bord past hier alleen \(dutch[right]).",
                                level: 3)
            }
            index += 1
        }
        return nil
    }

    /// Solves from the givens with steps up to `maxLevel`. Nil when the reasoner gets stuck
    /// or meets a contradiction.
    public static func grade(size: Int, givens: [Int], maxLevel: Int) -> PuzzleGrade? {
        var grid = givens
        var level = 0
        var steps = 0
        var hard = 0
        while true {
            var open = false
            for value in grid {
                if value == -1 { open = true }
            }
            if !open { break }
            guard let found = step(size: size, grid: grid, maxLevel: maxLevel) else { return nil }
            var k = 0
            while k < found.cells.count {
                grid[found.cells[k]] = found.values[k]
                k += 1
            }
            steps += 1
            if found.level > 1 { hard += 1 }
            if found.level > level { level = found.level }
        }
        if !LogicRules.conflicts(LogicPuzzle(size: size, givens: grid, solution: grid), values: grid).isEmpty { return nil }
        return PuzzleGrade(level: level, steps: steps, hardSteps: hard)
    }

    static func lineName(isRow: Bool, line: Int) -> [String] {
        if isRow { return ["row \(line + 1)", "rij \(line + 1)"] }
        return ["column \(line + 1)", "kolom \(line + 1)"]
    }

    /// The first step found: all level 1 rules over rows then columns, then level 2.
    static func step(size: Int, grid: [Int], maxLevel: Int) -> HintStep? {
        let half = size / 2
        // Pairs and gaps.
        var line = 0
        while line < size * 2 {
            let isRow = line < size
            let fixed = isRow ? line : line - size
            var position = 0
            while position + 2 < size {
                let a = LogicSolver.cellIndex(size: size, isRow: isRow, line: fixed, position: position)
                let b = LogicSolver.cellIndex(size: size, isRow: isRow, line: fixed, position: position + 1)
                let c = LogicSolver.cellIndex(size: size, isRow: isRow, line: fixed, position: position + 2)
                let va = grid[a]
                let vb = grid[b]
                let vc = grid[c]
                var target = -1
                var colour = -1
                var first = -1
                var second = -1
                var gap = false
                if va != -1 && va == vb && vc == -1 {
                    target = c
                    colour = va
                    first = a
                    second = b
                } else if vb != -1 && vb == vc && va == -1 {
                    target = a
                    colour = vb
                    first = b
                    second = c
                } else if va != -1 && va == vc && vb == -1 {
                    target = b
                    colour = va
                    first = a
                    second = c
                    gap = true
                }
                if target >= 0 {
                    let other = 1 - colour
                    if gap {
                        return HintStep(cells: [target], values: [other], because: [first, second],
                                        english: "This square sits between two \(english[colour]). A third would make three in a row, so it is \(english[other]).",
                                        dutch: "Dit vak ligt tussen twee keer \(dutch[colour]). Een derde geeft drie op een rij, dus hier komt \(dutch[other]).",
                                        level: 1)
                    }
                    return HintStep(cells: [target], values: [other], because: [first, second],
                                    english: "Two \(english[colour]) side by side: a third may not follow, so this square is \(english[other]).",
                                    dutch: "Twee keer \(dutch[colour]) naast elkaar: een derde mag niet, dus hier komt \(dutch[other]).",
                                    level: 1)
                }
                position += 1
            }
            line += 1
        }
        // A line that has half of one colour.
        line = 0
        while line < size * 2 {
            let isRow = line < size
            let fixed = isRow ? line : line - size
            var counts = [0, 0]
            var empties = [Int]()
            var cells = [Int]()
            for spot in 0..<size {
                let index = LogicSolver.cellIndex(size: size, isRow: isRow, line: fixed, position: spot)
                cells.append(index)
                let value = grid[index]
                if value == -1 { empties.append(index) } else { counts[value] += 1 }
            }
            if !empties.isEmpty && (counts[0] == half || counts[1] == half) {
                let fullColour = counts[0] == half ? 0 : 1
                let other = 1 - fullColour
                let name = lineName(isRow: isRow, line: fixed)
                return HintStep(cells: empties, values: Array(repeating: other, count: empties.count), because: cells,
                                english: "In \(name[0]) all \(half) \(english[fullColour]) are placed, so the rest is \(english[other]).",
                                dutch: "In \(name[1]) staan alle \(half) keer \(dutch[fullColour]) al, dus de rest wordt \(dutch[other]).",
                                level: 1)
            }
            line += 1
        }
        if maxLevel < 2 { return nil }
        // One line on its own: a square with the same colour in every way to finish it.
        line = 0
        while line < size * 2 {
            let isRow = line < size
            let fixed = isRow ? line : line - size
            var cells = [Int]()
            var current = [Int]()
            var counts = [0, 0]
            for spot in 0..<size {
                let index = LogicSolver.cellIndex(size: size, isRow: isRow, line: fixed, position: spot)
                cells.append(index)
                current.append(grid[index])
                if grid[index] >= 0 { counts[grid[index]] += 1 }
            }
            if counts[0] + counts[1] < size {
                // canBe[spot * 2 + colour]
                var canBe = Array(repeating: false, count: size * 2)
                var combo = 0
                let combos = 1 << size
                while combo < combos {
                    var fits = true
                    var ones = 0
                    var spot = 0
                    while spot < size && fits {
                        let value = (combo >> spot) & 1
                        if current[spot] != -1 && current[spot] != value { fits = false }
                        ones += value
                        if spot >= 2 {
                            let before = (combo >> (spot - 1)) & 1
                            let earlier = (combo >> (spot - 2)) & 1
                            if before == value && earlier == value { fits = false }
                        }
                        spot += 1
                    }
                    if fits && ones == half {
                        spot = 0
                        while spot < size {
                            canBe[spot * 2 + ((combo >> spot) & 1)] = true
                            spot += 1
                        }
                    }
                    combo += 1
                }
                var spot = 0
                while spot < size {
                    if current[spot] == -1 && canBe[spot * 2] != canBe[spot * 2 + 1] {
                        let colour = canBe[spot * 2] ? 0 : 1
                        let name = lineName(isRow: isRow, line: fixed)
                        let needZero = half - counts[0]
                        let needOne = half - counts[1]
                        return HintStep(cells: [cells[spot]], values: [colour], because: cells,
                                        english: "\(name[0].capitalized) still needs \(needZero) teal and \(needOne) purple. Every way to place them without three in a row puts \(english[colour]) here.",
                                        dutch: "\(name[1].capitalized) krijgt nog \(needZero) keer groen en \(needOne) keer paars. Hoe je die ook legt zonder drie op een rij: hier komt \(dutch[colour]).",
                                        level: 2)
                    }
                    spot += 1
                }
            }
            line += 1
        }
        return nil
    }
}
