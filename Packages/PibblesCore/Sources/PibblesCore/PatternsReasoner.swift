import Foundation

/// Reasons out a Pixels (Patterns) puzzle one row or column at a time, as a player does.
/// Player cells: 0 open, 1 filled, 2 marked empty. A step fills squares (1) and/or marks
/// squares empty (2) in one line: everything that line's numbers settle right now.
///
/// Level 1, read off the numbers:
/// - a line without a number stays empty; a line whose runs are all there: the rest is empty;
/// - as many open squares as squares still to fill: fill them all;
/// - an untouched line: the runs fit exactly, or wherever they slide some squares are
///   always filled.
/// Level 2: a line that already has some squares; the runs fit in only a few ways, and
/// a square that is the same in all of them is settled.
public enum PatternsReasoner {
    /// The next move from the player's board. A wrong square is put right first. Nil when
    /// the board is solved.
    public static func next(_ puzzle: PatternsPuzzle, cells: [Int]) -> HintStep? {
        let size = puzzle.size
        if cells.count != size * size || puzzle.solution.count != cells.count { return nil }
        if PatternsRules.isSolved(puzzle, cells: cells) { return nil }
        var grid = [Int]()
        var index = 0
        while index < cells.count {
            let value = cells[index]
            let right = puzzle.solution[index] == 1
            if value == 1 && !right {
                return HintStep(cells: [index], values: [2], because: [Int](),
                                english: "This square is not right: it stays empty.",
                                dutch: "Dit vak klopt niet: het blijft leeg.", level: 1, isFix: true)
            }
            if value == 2 && right {
                return HintStep(cells: [index], values: [1], because: [Int](),
                                english: "This square is not right: it has to be filled.",
                                dutch: "Dit vak klopt niet: het moet gekleurd zijn.", level: 1, isFix: true)
            }
            grid.append(value == 1 ? 1 : (value == 2 ? 0 : -1))
            index += 1
        }
        if let found = step(size: size, rowClues: puzzle.rowClues, colClues: puzzle.colClues, grid: grid, maxLevel: 2) {
            return found
        }
        index = 0
        while index < cells.count {
            if cells[index] != 1 && puzzle.solution[index] == 1 {
                return HintStep(cells: [index], values: [1], because: [Int](),
                                english: "With the rest of the board, this square has to be filled.",
                                dutch: "Met de rest van het bord moet dit vak gekleurd zijn.", level: 3)
            }
            index += 1
        }
        return nil
    }

    /// Solves from the empty board with steps up to `maxLevel`; nil when that gets stuck.
    public static func grade(size: Int, rowClues: [[Int]], colClues: [[Int]], maxLevel: Int) -> PuzzleGrade? {
        var grid = Array(repeating: -1, count: size * size)
        var level = 0
        var steps = 0
        var hard = 0
        while true {
            var open = false
            for value in grid {
                if value == -1 { open = true }
            }
            if !open { break }
            guard let found = step(size: size, rowClues: rowClues, colClues: colClues, grid: grid, maxLevel: maxLevel) else {
                return nil
            }
            var k = 0
            while k < found.cells.count {
                grid[found.cells[k]] = found.values[k] == 1 ? 1 : 0
                k += 1
            }
            steps += 1
            if found.level > 1 { hard += 1 }
            if found.level > level { level = found.level }
        }
        return PuzzleGrade(level: level, steps: steps, hardSteps: hard)
    }

    /// The best step on a grid (-1 unknown, 0 empty, 1 filled): the lowest level first, then
    /// a step that fills something before one that only marks empties, then rows before
    /// columns, top to bottom and left to right.
    static func step(size: Int, rowClues: [[Int]], colClues: [[Int]], grid: [Int], maxLevel: Int) -> HintStep? {
        var best: HintStep? = nil
        var bestRank = 1000
        var lineIndex = 0
        while lineIndex < size * 2 {
            let isRow = lineIndex < size
            let fixed = isRow ? lineIndex : lineIndex - size
            let clue = isRow ? rowClues[fixed] : colClues[fixed]
            var cellsOfLine = [Int]()
            var line = [Int]()
            var spot = 0
            while spot < size {
                let index = isRow ? fixed * size + spot : spot * size + fixed
                cellsOfLine.append(index)
                line.append(grid[index])
                spot += 1
            }
            if let solved = PatternsSolver.solveLine(line, clue: clue) {
                var changed = [Int]()
                var values = [Int]()
                var fills = 0
                var known = 0
                var filled = 0
                spot = 0
                while spot < size {
                    if line[spot] != -1 { known += 1 }
                    if line[spot] == 1 { filled += 1 }
                    if solved[spot] != line[spot] {
                        changed.append(cellsOfLine[spot])
                        values.append(solved[spot] == 1 ? 1 : 2)
                        if solved[spot] == 1 { fills += 1 }
                    }
                    spot += 1
                }
                if !changed.isEmpty {
                    var sum = 0
                    for length in clue { sum += length }
                    var clueText = ""
                    for length in clue {
                        if !clueText.isEmpty { clueText += " " }
                        clueText += "\(length)"
                    }
                    let en = isRow ? "Row \(fixed + 1)" : "Column \(fixed + 1)"
                    let nl = isRow ? "Rij \(fixed + 1)" : "Kolom \(fixed + 1)"
                    let open = size - known
                    var level = 1
                    var english = ""
                    var dutch = ""
                    if clue.isEmpty {
                        english = "\(en) has a 0: every square stays empty."
                        dutch = "\(nl) heeft een 0: elk vak blijft leeg."
                    } else if filled == sum {
                        english = "\(en) (\(clueText)) is complete: the other squares stay empty."
                        dutch = "\(nl) (\(clueText)) is compleet: de andere vakken blijven leeg."
                    } else if open == sum - filled {
                        english = "\(en) (\(clueText)) still needs \(open) filled and has exactly \(open) open: fill them all."
                        dutch = "\(nl) (\(clueText)) moet nog \(open) vakken kleuren en heeft er precies \(open) open: kleur ze allemaal."
                    } else if known == 0 && sum + clue.count - 1 == size {
                        english = "\(en): \(clueText) with one empty square between the runs fills the line exactly."
                        dutch = "\(nl): \(clueText) met steeds één leeg vak ertussen vult de lijn precies."
                    } else if known == 0 {
                        english = "\(en): wherever \(clueText) slides in an empty line, these squares are always filled."
                        dutch = "\(nl): hoe je \(clueText) ook schuift in de lege lijn, deze vakken zijn altijd gekleurd."
                    } else {
                        level = 2
                        if fills == changed.count {
                            english = "\(en): with what is there, \(clueText) fits in only a few ways. These squares are filled in all of them."
                            dutch = "\(nl): met wat er al staat past \(clueText) nog maar op een paar manieren. Deze vakken zijn daarin altijd gekleurd."
                        } else if fills == 0 {
                            english = "\(en): with what is there, \(clueText) can never reach these squares. They stay empty."
                            dutch = "\(nl): met wat er al staat kan \(clueText) deze vakken nooit bereiken. Ze blijven leeg."
                        } else {
                            english = "\(en): with what is there, \(clueText) fits in only a few ways. These squares are the same in all of them."
                            dutch = "\(nl): met wat er al staat past \(clueText) nog maar op een paar manieren. Deze vakken zijn daarin steeds hetzelfde."
                        }
                    }
                    let rank = level * 100 + (fills > 0 ? 0 : 50) + lineIndex
                    if level <= maxLevel && rank < bestRank {
                        bestRank = rank
                        best = HintStep(cells: changed, values: values, because: cellsOfLine,
                                        english: english, dutch: dutch, level: level)
                    }
                }
            }
            lineIndex += 1
        }
        return best
    }
}
