import Foundation

/// Reasons out a Stars puzzle the way a player does. Board per cell: 0 empty, 1 marked
/// "no star", 2 star (the same numbers as `StarsRules`).
///
/// A square is *free* when it is empty and no placed star rules it out (same row, column or
/// area, or touching). The squares a placed star rules out are known without a step: the
/// board already shows them faded. A step either places a star (value 2) or marks squares
/// as "no star" (value 1).
///
/// Level 1: a row, column or area with one free square left gets its star there.
/// Level 2, one row, column or area on its own. The easy ones, tried first:
/// - an area whose free squares all lie in one row or column: the rest of that line is out;
/// - a square whose star would rule out every free square of a small area (at most three
///   free squares) is out.
/// Then the others:
/// - a row or column whose free squares all lie in one area: the rest of that area is out;
/// - a square whose star would rule out every free square of a row, column or bigger area.
/// Level 3, two together: two areas whose free squares lie in two rows (or columns) clear
/// the rest of those lines, and two lines whose free squares lie in two areas clear the
/// rest of those areas.
///
/// Among the steps of a level the reasoner takes the first one after which a star can be
/// placed, so a hint is not spent on a mark that leads nowhere.
public enum StarsReasoner {
    /// The next move from the player's board. A wrong star or a wrong mark is put right
    /// first, with the reason why it fails (`fixStep`). Nil when the board is solved (or the
    /// input is malformed).
    public static func next(_ puzzle: StarsPuzzle, stars: [Int]) -> HintStep? {
        let size = puzzle.size
        if size <= 0 || stars.count != size * size || puzzle.regions.count != stars.count
            || puzzle.solution.count != size { return nil }
        if let fix = fixStep(puzzle, stars: stars) { return fix }
        if let found = step(size: size, regions: puzzle.regions, grid: stars, maxLevel: 3) { return found }
        var row = 0
        while row < size {
            let cell = row * size + puzzle.solution[row]
            if stars[cell] != 2 {
                return HintStep(cells: [cell], values: [2], because: [Int](),
                                english: "With the rest of the board, the star of row \(row + 1) can only be here.",
                                dutch: "Met de rest van het bord kan de ster van rij \(row + 1) alleen hier.",
                                level: 3)
            }
            row += 1
        }
        return nil
    }

    /// Repairs a wrong star (it becomes a "no star" mark) or a wrong mark (it is cleared),
    /// and says why it fails:
    /// 1. a star that breaks a rule against another star on the board: that rule;
    /// 2. else a proof: the board with only what is right on it plus this one mistake is
    ///    reasoned on (`step`) until a row, column or area has no free square left;
    /// 3. only when that finds nothing (the reasoner gets stuck first): a bare statement.
    /// A wrong star that clashes with a right star goes first, then the first wrong star,
    /// then the first wrong mark. Nil when nothing on the board is wrong.
    static func fixStep(_ puzzle: StarsPuzzle, stars: [Int]) -> HintStep? {
        let size = puzzle.size
        let regions = puzzle.regions
        // The board with only what is right on it.
        var sound = stars
        var wrongStars = [Int]()
        var wrongMarks = [Int]()
        var rightStars = [Int]()
        var allStars = [Int]()
        for index in 0..<stars.count {
            let isStar = puzzle.solution[index / size] == index % size
            if stars[index] == 2 {
                allStars.append(index)
                if isStar {
                    rightStars.append(index)
                } else {
                    wrongStars.append(index)
                    sound[index] = 0
                }
            } else if stars[index] == 1 && isStar {
                wrongMarks.append(index)
                sound[index] = 0
            }
        }
        for cell in wrongStars {
            if let fix = clashFix(cell, others: rightStars, size: size, regions: regions) { return fix }
        }
        if !wrongStars.isEmpty {
            let cell = wrongStars[0]
            if let fix = clashFix(cell, others: allStars, size: size, regions: regions) { return fix }
            var board = sound
            board[cell] = 2
            if let end = deadEnd(size: size, regions: regions, grid: board) {
                let name = unitName(size: size, unit: end[0])
                let cells = units(size: size, regions: regions)[end[0]]
                if end[1] == 0 {
                    return HintStep(cells: [cell], values: [1], because: cells,
                                    english: "A star here leaves no free square in \(name[0]), so no star belongs here.",
                                    dutch: "Een ster hier laat in \(name[1]) geen vrij vak over, dus hier hoort geen ster.",
                                    level: 1, isFix: true)
                }
                return HintStep(cells: [cell], values: [1], because: cells,
                                english: "With a star here it gets stuck: reason on and \(name[0]) ends up without a free square.",
                                dutch: "Met een ster hier loopt het vast: als je verder redeneert, blijft in \(name[1]) geen vrij vak over.",
                                level: 1, isFix: true)
            }
            return HintStep(cells: [cell], values: [1], because: [Int](),
                            english: "This star is not right: no star belongs on this square.",
                            dutch: "Deze ster klopt niet: op dit vak hoort geen ster.",
                            level: 1, isFix: true)
        }
        if !wrongMarks.isEmpty {
            let cell = wrongMarks[0]
            var board = sound
            board[cell] = 1
            if let end = deadEnd(size: size, regions: regions, grid: board) {
                let name = unitName(size: size, unit: end[0])
                let cells = units(size: size, regions: regions)[end[0]]
                if end[1] == 0 {
                    return HintStep(cells: [cell], values: [0], because: cells,
                                    english: "Without this square \(name[0]) has no free square left, so this mark has to go.",
                                    dutch: "Zonder dit vak heeft \(name[1]) geen vrij vak meer, dus deze stip moet weg.",
                                    level: 1, isFix: true)
                }
                return HintStep(cells: [cell], values: [0], because: cells,
                                english: "With this mark it gets stuck: reason on and \(name[0]) ends up without a free square.",
                                dutch: "Met deze stip loopt het vast: als je verder redeneert, blijft in \(name[1]) geen vrij vak over.",
                                level: 1, isFix: true)
            }
            return HintStep(cells: [cell], values: [0], because: [Int](),
                            english: "This mark is not right: a star can still go on this square.",
                            dutch: "Deze stip klopt niet: op dit vak kan nog een ster komen.",
                            level: 1, isFix: true)
        }
        return nil
    }

    /// The rule the star on `cell` breaks against the first of `others` it clashes with.
    static func clashFix(_ cell: Int, others: [Int], size: Int, regions: [Int]) -> HintStep? {
        for other in others {
            if other == cell || !StarsRules.clash(cell, other, size, regions) { continue }
            var english = "This star touches another star, and that is not allowed."
            var dutch = "Deze ster raakt een andere ster, en dat mag niet."
            if cell / size == other / size {
                english = "Row \(cell / size + 1) already has a star, so this star cannot stay."
                dutch = "In rij \(cell / size + 1) staat al een ster, dus deze ster kan niet blijven."
            } else if cell % size == other % size {
                english = "Column \(cell % size + 1) already has a star, so this star cannot stay."
                dutch = "In kolom \(cell % size + 1) staat al een ster, dus deze ster kan niet blijven."
            } else if regions[cell] == regions[other] {
                english = "This area already has a star, so this star cannot stay."
                dutch = "In dit gebied staat al een ster, dus deze ster kan niet blijven."
            }
            return HintStep(cells: [cell], values: [1], because: [other], english: english, dutch: dutch,
                            level: 1, isFix: true)
        }
        return nil
    }

    /// Reasons on from `grid` until a row, column or area without a star has no free square
    /// left: [that unit, the number of steps it took]. Nil when the reasoner gets stuck
    /// before that (or the board is fine).
    static func deadEnd(size: Int, regions: [Int], grid: [Int]) -> [Int]? {
        var board = grid
        var steps = 0
        // Every step changes at least one square, so this ends well within the limit.
        while steps <= size * size {
            let dead = deadUnit(size: size, regions: regions, grid: board)
            if dead >= 0 { return [dead, steps] }
            guard let found = step(size: size, regions: regions, grid: board, maxLevel: 3) else { return nil }
            var k = 0
            while k < found.cells.count {
                board[found.cells[k]] = found.values[k]
                k += 1
            }
            steps += 1
        }
        return nil
    }

    /// The first unit (areas, rows, columns) without a star and without a free square; -1
    /// when there is none.
    static func deadUnit(size: Int, regions: [Int], grid: [Int]) -> Int {
        let free = freeSquares(size: size, regions: regions, grid: grid)
        let all = units(size: size, regions: regions)
        for unit in 0..<all.count {
            var alive = false
            for cell in all[unit] {
                if grid[cell] == 2 || free[cell] { alive = true }
            }
            if !alive { return unit }
        }
        return -1
    }

    /// Solves from the empty board with steps up to `maxLevel`. Nil when the reasoner gets
    /// stuck.
    public static func grade(size: Int, regions: [Int], maxLevel: Int) -> PuzzleGrade? {
        guard let counts = levelCounts(size: size, regions: regions, maxLevel: maxLevel) else { return nil }
        var level = 0
        if counts[0] > 0 { level = 1 }
        if counts[1] > 0 { level = 2 }
        if counts[2] > 0 { level = 3 }
        return PuzzleGrade(level: level, steps: counts[0] + counts[1] + counts[2], hardSteps: counts[1] + counts[2])
    }

    /// The number of steps of level 1, 2 and 3 it takes from the empty board, or nil when
    /// the reasoner gets stuck or ends on a board that breaks a rule.
    static func levelCounts(size: Int, regions: [Int], maxLevel: Int, gentle: Bool = false) -> [Int]? {
        if !StarsSolver.validRegions(size: size, regions: regions) { return nil }
        var grid = Array(repeating: 0, count: size * size)
        var counts = [0, 0, 0]
        var placed = 0
        // Every step places a star or marks at least one square, so this ends.
        while placed < size {
            guard let found = step(size: size, regions: regions, grid: grid, maxLevel: maxLevel, gentle: gentle) else { return nil }
            var k = 0
            while k < found.cells.count {
                grid[found.cells[k]] = found.values[k]
                if found.values[k] == 2 { placed += 1 }
                k += 1
            }
            counts[found.level - 1] += 1
        }
        let puzzle = StarsPuzzle(size: size, regions: regions, solution: [Int]())
        if !StarsRules.isSolved(puzzle, stars: grid) { return nil }
        return counts
    }

    /// Free squares: empty, and not ruled out by a star on the board.
    static func freeSquares(size: Int, regions: [Int], grid: [Int]) -> [Bool] {
        var placed = [Int]()
        var cell = 0
        while cell < grid.count {
            if grid[cell] == 2 { placed.append(cell) }
            cell += 1
        }
        var free = Array(repeating: false, count: grid.count)
        cell = 0
        while cell < grid.count {
            if grid[cell] == 0 {
                var clear = true
                for star in placed {
                    if StarsRules.clash(cell, star, size, regions) { clear = false }
                }
                free[cell] = clear
            }
            cell += 1
        }
        return free
    }

    /// The cells of every unit: areas 0…size-1, then rows, then columns.
    static func units(size: Int, regions: [Int]) -> [[Int]] {
        var list = [[Int]]()
        for region in 0..<size {
            var cells = [Int]()
            for cell in 0..<(size * size) {
                if regions[cell] == region { cells.append(cell) }
            }
            list.append(cells)
        }
        for row in 0..<size {
            var cells = [Int]()
            for col in 0..<size { cells.append(row * size + col) }
            list.append(cells)
        }
        for col in 0..<size {
            var cells = [Int]()
            for row in 0..<size { cells.append(row * size + col) }
            list.append(cells)
        }
        return list
    }

    /// English and Dutch for a unit: "this area", "row 3", "column 2".
    static func unitName(size: Int, unit: Int) -> [String] {
        if unit < size { return ["this area", "dit gebied"] }
        if unit < size * 2 { return ["row \(unit - size + 1)", "rij \(unit - size + 1)"] }
        return ["column \(unit - size * 2 + 1)", "kolom \(unit - size * 2 + 1)"]
    }

    static func lineName(size: Int, isRow: Bool, line: Int) -> [String] {
        return unitName(size: size, unit: (isRow ? size : size * 2) + line)
    }

    /// Row (or column) of a cell.
    static func lineOf(_ cell: Int, size: Int, isRow: Bool) -> Int {
        return isRow ? cell / size : cell % size
    }

    /// The step a player would take next, or nil when nothing up to `maxLevel` applies.
    /// The easy level 2 steps (see the top) come before the others; with `gentle` only
    /// those count.
    static func step(size: Int, regions: [Int], grid: [Int], maxLevel: Int, gentle: Bool = false) -> HintStep? {
        if size <= 0 || grid.count != size * size || regions.count != grid.count { return nil }
        let free = freeSquares(size: size, regions: regions, grid: grid)
        let all = units(size: size, regions: regions)
        // Per unit its free squares; a unit with a star has none and is skipped everywhere.
        var spots = [[Int]]()
        for unit in 0..<all.count {
            var cells = [Int]()
            var starred = false
            for cell in all[unit] {
                if grid[cell] == 2 { starred = true }
                if free[cell] { cells.append(cell) }
            }
            if starred { cells = [Int]() }
            spots.append(cells)
        }
        if let single = singleStep(size: size, all: all, spots: spots) { return single }
        if maxLevel < 2 { return nil }
        let easy = areaLineSteps(size: size, regions: regions, free: free, spots: spots)
            + blockSteps(size: size, regions: regions, free: free, spots: spots, small: true)
        if let found = pick(easy, size: size, regions: regions, grid: grid) { return found }
        if gentle { return nil }
        let second = lineAreaSteps(size: size, regions: regions, free: free, spots: spots)
            + blockSteps(size: size, regions: regions, free: free, spots: spots, small: false)
        if let found = pick(second, size: size, regions: regions, grid: grid) { return found }
        if maxLevel < 3 { return nil }
        let third = pairSteps(size: size, regions: regions, free: free, spots: spots)
        return pick(third, size: size, regions: regions, grid: grid)
    }

    /// The first step after which a star can be placed; else the first step.
    static func pick(_ steps: [HintStep], size: Int, regions: [Int], grid: [Int]) -> HintStep? {
        if steps.isEmpty { return nil }
        for candidate in steps {
            var after = grid
            for cell in candidate.cells { after[cell] = 1 }
            if hasSingle(size: size, regions: regions, grid: after) { return candidate }
        }
        return steps[0]
    }

    /// Whether some row, column or area without a star has exactly one free square.
    static func hasSingle(size: Int, regions: [Int], grid: [Int]) -> Bool {
        let free = freeSquares(size: size, regions: regions, grid: grid)
        // Per unit (areas, rows, columns): free squares, or -1 once it has a star.
        var counts = Array(repeating: 0, count: size * 3)
        var cell = 0
        while cell < grid.count {
            let region = regions[cell]
            let row = size + cell / size
            let col = size * 2 + cell % size
            if grid[cell] == 2 {
                counts[region] = -1
                counts[row] = -1
                counts[col] = -1
            } else if free[cell] {
                if counts[region] >= 0 { counts[region] += 1 }
                if counts[row] >= 0 { counts[row] += 1 }
                if counts[col] >= 0 { counts[col] += 1 }
            }
            cell += 1
        }
        for count in counts {
            if count == 1 { return true }
        }
        return false
    }

    /// Level 1: a unit with one free square.
    static func singleStep(size: Int, all: [[Int]], spots: [[Int]]) -> HintStep? {
        for unit in 0..<spots.count {
            if spots[unit].count != 1 { continue }
            let cell = spots[unit][0]
            if unit < size && all[unit].count == 1 {
                return HintStep(cells: [cell], values: [2], because: all[unit],
                                english: "This area is a single square, so its star goes here.",
                                dutch: "Dit gebied is maar één vak groot: daar komt de ster.",
                                level: 1)
            }
            let name = unitName(size: size, unit: unit)
            return HintStep(cells: [cell], values: [2], because: all[unit],
                            english: "In \(name[0]) only one square is still free: the star goes there.",
                            dutch: "In \(name[1]) is nog maar één vak vrij: daar komt de ster.",
                            level: 1)
        }
        return nil
    }

    /// Level 2: an area whose free squares share a row or column.
    static func areaLineSteps(size: Int, regions: [Int], free: [Bool], spots: [[Int]]) -> [HintStep] {
        var steps = [HintStep]()
        for region in 0..<size {
            let cells = spots[region]
            if cells.count < 2 { continue }
            for direction in 0..<2 {
                let isRow = direction == 0
                let line = lineOf(cells[0], size: size, isRow: isRow)
                var same = true
                for cell in cells {
                    if lineOf(cell, size: size, isRow: isRow) != line { same = false }
                }
                if !same { continue }
                var targets = [Int]()
                for cell in 0..<free.count {
                    if free[cell] && regions[cell] != region && lineOf(cell, size: size, isRow: isRow) == line {
                        targets.append(cell)
                    }
                }
                if targets.isEmpty { continue }
                let name = lineName(size: size, isRow: isRow, line: line)
                steps.append(HintStep(cells: targets, values: Array(repeating: 1, count: targets.count), because: cells,
                                      english: "The star of this area can only be in \(name[0]), so the rest of \(name[0]) gets no star.",
                                      dutch: "De ster van dit gebied kan alleen in \(name[1]) komen, dus de rest van \(name[1]) krijgt geen ster.",
                                      level: 2))
            }
        }
        return steps
    }

    /// Level 2: a row or column whose free squares share an area.
    static func lineAreaSteps(size: Int, regions: [Int], free: [Bool], spots: [[Int]]) -> [HintStep] {
        var steps = [HintStep]()
        for unit in size..<(size * 3) {
            let cells = spots[unit]
            if cells.count < 2 { continue }
            let region = regions[cells[0]]
            var same = true
            for cell in cells {
                if regions[cell] != region { same = false }
            }
            if !same { continue }
            let isRow = unit < size * 2
            let line = isRow ? unit - size : unit - size * 2
            var targets = [Int]()
            for cell in 0..<free.count {
                if free[cell] && regions[cell] == region && lineOf(cell, size: size, isRow: isRow) != line {
                    targets.append(cell)
                }
            }
            if targets.isEmpty { continue }
            let name = unitName(size: size, unit: unit)
            steps.append(HintStep(cells: targets, values: Array(repeating: 1, count: targets.count), because: cells,
                                  english: "The free squares of \(name[0]) are all in one area. That area's star is in \(name[0]), so the rest of the area gets none.",
                                  dutch: "De vrije vakken van \(name[1]) liggen in één gebied. De ster van dat gebied komt dus in \(name[1]): de rest van het gebied krijgt er geen.",
                                  level: 2))
        }
        return steps
    }

    /// Level 2: squares whose star would rule out every free square of a unit. `small`:
    /// the units that are an area with at most three free squares; else all the others.
    static func blockSteps(size: Int, regions: [Int], free: [Bool], spots: [[Int]], small: Bool) -> [HintStep] {
        var steps = [HintStep]()
        for unit in 0..<spots.count {
            let cells = spots[unit]
            if cells.count < 2 { continue }
            if (unit < size && cells.count <= 3) != small { continue }
            var targets = [Int]()
            for cell in 0..<free.count {
                if !free[cell] { continue }
                var blocks = true
                for other in cells {
                    if other == cell || !StarsRules.clash(cell, other, size, regions) { blocks = false }
                }
                if blocks { targets.append(cell) }
            }
            if targets.isEmpty { continue }
            let name = unitName(size: size, unit: unit)
            if targets.count == 1 {
                steps.append(HintStep(cells: targets, values: [1], because: cells,
                                      english: "A star here would block every free square of \(name[0]), so no star here.",
                                      dutch: "Een ster hier zou elk vrij vak van \(name[1]) blokkeren, dus hier geen ster.",
                                      level: 2))
            } else {
                steps.append(HintStep(cells: targets, values: Array(repeating: 1, count: targets.count), because: cells,
                                      english: "A star on any of these squares would block every free square of \(name[0]), so they get no star.",
                                      dutch: "Een ster op een van deze vakken zou elk vrij vak van \(name[1]) blokkeren, dus ze krijgen geen ster.",
                                      level: 2))
            }
        }
        return steps
    }

    /// Level 3: two areas in two lines, and two lines in two areas.
    static func pairSteps(size: Int, regions: [Int], free: [Bool], spots: [[Int]]) -> [HintStep] {
        var steps = [HintStep]()
        // Two areas whose free squares lie in two rows (or columns).
        for first in 0..<size {
            if spots[first].isEmpty { continue }
            for second in (first + 1)..<size {
                if spots[second].isEmpty { continue }
                let cells = spots[first] + spots[second]
                for direction in 0..<2 {
                    let isRow = direction == 0
                    var lines = [Int]()
                    for cell in cells {
                        let line = lineOf(cell, size: size, isRow: isRow)
                        if !lines.contains(line) { lines.append(line) }
                    }
                    if lines.count != 2 { continue }
                    let low = lines[0] < lines[1] ? lines[0] : lines[1]
                    let high = lines[0] < lines[1] ? lines[1] : lines[0]
                    var targets = [Int]()
                    for cell in 0..<free.count {
                        let line = lineOf(cell, size: size, isRow: isRow)
                        if free[cell] && regions[cell] != first && regions[cell] != second && (line == low || line == high) {
                            targets.append(cell)
                        }
                    }
                    if targets.isEmpty { continue }
                    let en = isRow ? "rows \(low + 1) and \(high + 1)" : "columns \(low + 1) and \(high + 1)"
                    let nl = isRow ? "rij \(low + 1) en \(high + 1)" : "kolom \(low + 1) en \(high + 1)"
                    let those = isRow ? "die rijen" : "die kolommen"
                    steps.append(HintStep(cells: targets, values: Array(repeating: 1, count: targets.count), because: cells,
                                          english: "These two areas can only have their stars in \(en). That fills both, so the rest of them gets no star.",
                                          dutch: "Deze twee gebieden kunnen hun ster alleen in \(nl) krijgen. Dan zijn \(those) vol: de rest ervan krijgt geen ster.",
                                          level: 3))
                }
            }
        }
        // Two rows (or columns) whose free squares lie in two areas.
        for direction in 0..<2 {
            let isRow = direction == 0
            let base = isRow ? size : size * 2
            for low in 0..<size {
                if spots[base + low].isEmpty { continue }
                for high in (low + 1)..<size {
                    if spots[base + high].isEmpty { continue }
                    let cells = spots[base + low] + spots[base + high]
                    var areas = [Int]()
                    for cell in cells {
                        if !areas.contains(regions[cell]) { areas.append(regions[cell]) }
                    }
                    if areas.count != 2 { continue }
                    var targets = [Int]()
                    for cell in 0..<free.count {
                        let line = lineOf(cell, size: size, isRow: isRow)
                        if free[cell] && (regions[cell] == areas[0] || regions[cell] == areas[1]) && line != low && line != high {
                            targets.append(cell)
                        }
                    }
                    if targets.isEmpty { continue }
                    let en = isRow ? "rows \(low + 1) and \(high + 1)" : "columns \(low + 1) and \(high + 1)"
                    let nl = isRow ? "rij \(low + 1) en \(high + 1)" : "kolom \(low + 1) en \(high + 1)"
                    steps.append(HintStep(cells: targets, values: Array(repeating: 1, count: targets.count), because: cells,
                                          english: "The free squares of \(en) lie in two areas. Those areas have their stars there, so the rest of both gets none.",
                                          dutch: "De vrije vakken van \(nl) liggen in twee gebieden. Die krijgen daar hun ster: de rest van beide gebieden krijgt er geen.",
                                          level: 3))
                }
            }
        }
        return steps
    }
}
