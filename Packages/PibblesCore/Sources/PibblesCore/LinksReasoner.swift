import Foundation

/// Reasons out a Links puzzle the way a player does: one colour's line grows by one or more
/// squares that can be argued from the board as it is.
///
/// The player keeps one line per colour, drawn from either dot (`LinksRules`). A line that is
/// not started (empty, or only a dot) may start at either dot; a started line grows at its
/// end only. A line whose end lies next to its own other dot joins it at once: a line never
/// runs alongside itself (the convention of `LinksPuzzle`).
///
/// What a `HintStep` means here:
/// - `values[0]` is the colour, `values[1]` the number of squares the colour's line keeps;
/// - `cells` are the squares that come after those, in drawing order. For a line that starts
///   fresh, `values[1]` is 0 and `cells[0]` is the dot it starts from.
/// `apply(_:to:)` does exactly that, so a screen needs no rules of its own. For a repair
/// (`isFix`) `cells` holds the last right square of the line (or nothing); the text says why
/// the wrong turn fails and `because` holds the squares that show it (see `repair`).
///
/// Level 1, seen at a glance:
/// - join: the end of a line lies next to its own other dot;
/// - one way: a line end (or a dot of a line not started) has one square to go to, the others
///   being taken, or lying alongside the line itself;
/// - passage: an empty square with exactly two open neighbours (empty squares and loose line
///   ends) lies on a line through both; when one of the two is a line end, that line enters.
/// Level 2, one look ahead: of the ways a line end can go, all but one go wrong at once:
/// an empty square is left with fewer than two open neighbours, a loose end has no way out,
/// the two ends of a colour are cut off from each other, or a pocket of empty squares is
/// left that no line can fill.
/// Level 3: the same, but the wrong ways only go wrong after the level 1 moves that must
/// follow. As a last resort `next` gives the solution's next square (also level 3).
public enum LinksReasoner {
    static let wayEnglish = ["up", "left", "right", "down"]
    static let wayDutch = ["omhoog", "naar links", "naar rechts", "omlaag"]
    /// How many forced moves level 3 follows after a try.
    static let followLimit = 24

    // MARK: - For the play screen

    /// The next move from the player's lines. A line that leaves the solution is cut back
    /// first. Nil when every line is finished and right.
    public static func next(_ puzzle: LinksPuzzle, lines: [[Int]]) -> HintStep? {
        let size = puzzle.size
        let cells = size * size
        let colours = puzzle.colourCount
        if size <= 0 || puzzle.ends.count != cells || puzzle.solution.count != colours || colours == 0 { return nil }
        let mine = LinksRules.normalised(puzzle, lines)
        // Repairs first.
        var colour = 0
        while colour < colours {
            let line = mine[colour]
            let right = rightCount(puzzle.solution[colour], line)
            if right < line.count {
                return repair(puzzle, mine, colour, right)
            }
            colour += 1
        }
        guard let state = board(size: size, ends: puzzle.ends, lines: mine) else { return nil }
        if isComplete(state, cells) { return nil }
        let nb = table(size)
        if let found = step(nb, size, state, 3) {
            let c = found.values[0]
            let started = mine[c].count >= 2
            var added = [Int]()
            if !started { added.append(found.values[1]) }
            for cell in found.cells { added.append(cell) }
            return HintStep(cells: added, values: [c, started ? mine[c].count : 0], because: found.because,
                            english: found.english, dutch: found.dutch, level: found.level)
        }
        // Last resort: the solution's next square of the first unfinished line.
        colour = 0
        while colour < colours {
            let wanted = puzzle.solution[colour]
            let line = mine[colour]
            if line.count < 2 && wanted.count >= 2 {
                return HintStep(cells: [wanted[0], wanted[1]], values: [colour, 0], because: [Int](),
                                english: "With the rest of the board, this line can only start this way.",
                                dutch: "Met de rest van het bord kan deze lijn alleen zo beginnen.",
                                level: 3)
            }
            if line.count >= 2 && line.count < wanted.count {
                let forward = line[0] == wanted[0]
                let cell = forward ? wanted[line.count] : wanted[wanted.count - 1 - line.count]
                return HintStep(cells: [cell], values: [colour, line.count], because: [Int](),
                                english: "With the rest of the board, this line can only go on this way.",
                                dutch: "Met de rest van het bord kan deze lijn alleen zo verder.",
                                level: 3)
            }
            colour += 1
        }
        return nil
    }

    /// The repair of a line that leaves the solution after `right` squares: cut back to its
    /// last right square, with the reason the wrong turn fails. The reason is looked for on
    /// the board with the right part of every line: the line should have joined its dot, or
    /// the wrong square lies alongside the line itself; or with that square something is wrong at a glance (`problem`); or with the
    /// whole line as drawn; or after the level 1 moves that must follow the wrong square.
    /// `because` holds the squares that show it. Only when none of these is found the step
    /// just says the line is wrong, with the squares taken away in `because`.
    static func repair(_ puzzle: LinksPuzzle, _ mine: [[Int]], _ colour: Int, _ right: Int) -> HintStep {
        let size = puzzle.size
        let cells = size * size
        let line = mine[colour]
        var removed = [Int]()
        var index = right
        while index < line.count {
            removed.append(line[index])
            index += 1
        }
        var kept = [Int]()
        if right > 0 { kept.append(line[right - 1]) }
        let values = [colour, right > 0 ? right - 1 : 0]
        let plain = HintStep(cells: kept, values: values, because: removed,
                             english: "This line does not lead to its dot this way. It is cut back to its last right square.",
                             dutch: "Zo komt deze lijn niet bij zijn stip uit. Hij is ingekort tot het laatste goede vak.",
                             level: 1, isFix: true)
        if right < 1 { return plain }
        // The right part of every line, and the same with this line as drawn.
        var clean = [[Int]]()
        var drawn = [[Int]]()
        var other = 0
        while other < mine.count {
            let count = other == colour ? right : rightCount(puzzle.solution[other], mine[other])
            var part = [Int]()
            index = 0
            while index < count {
                part.append(mine[other][index])
                index += 1
            }
            clean.append(part)
            drawn.append(other == colour ? line : part)
            other += 1
        }
        guard let base = board(size: size, ends: puzzle.ends, lines: clean) else { return plain }
        let nb = table(size)
        let from = line[right - 1]
        let wrong = line[right]
        if base[wrong] >= 0 || !adjacent(nb, from, wrong) { return plain }
        let english = wayEnglish[way(nb, from, wrong)]
        let dutch = wayDutch[way(nb, from, wrong)]
        var allowed = false
        for option in moves(nb, base, cells, colour, from) {
            if option == wrong { allowed = true }
        }
        let at = cells + colour * 3
        let partner = base[at] == from ? base[at + 1] : base[at]
        if adjacent(nb, from, partner) {
            return HintStep(cells: kept, values: values, because: [partner],
                            english: "The end of this line lies next to its own dot, so it joins it there. It is cut back.",
                            dutch: "Het eind van deze lijn ligt naast zijn eigen stip, dus daar sluit hij aan. Hij is ingekort.",
                            level: 1, isFix: true)
        }
        if !allowed {
            return HintStep(cells: kept, values: values, because: [wrong],
                            english: "A line never runs alongside itself, so this line cannot go \(english) here. It is cut back.",
                            dutch: "Een lijn loopt nooit langs zichzelf, dus deze lijn kan hier niet \(dutch). Hij is ingekort.",
                            level: 1, isFix: true)
        }
        var found = tried(nb, size, base, colour, from, wrong, false)
        if !found.isEmpty {
            let why = clause(found[0] == 2 && found[1] == wrong ? 5 : found[0])
            return HintStep(cells: kept, values: values, because: marked(found),
                            english: "If this line goes \(english) here, \(why[0]). So it is cut back.",
                            dutch: "Gaat deze lijn hier \(dutch), dan \(why[1]). Daarom is hij ingekort.",
                            level: 1, isFix: true)
        }
        if let whole = board(size: size, ends: puzzle.ends, lines: drawn) {
            found = problem(nb, whole, cells)
            if !found.isEmpty {
                let why = clause(found[0] == 2 && found[1] == line[line.count - 1] ? 5 : found[0])
                return HintStep(cells: kept, values: values, because: marked(found),
                                english: "The way this line runs now, \(why[0]). It is cut back to where it went wrong.",
                                dutch: "Zoals deze lijn nu loopt, \(why[1]). Hij is ingekort tot waar het misging.",
                                level: 1, isFix: true)
            }
        }
        found = tried(nb, size, base, colour, from, wrong, true)
        if !found.isEmpty {
            return HintStep(cells: kept, values: values, because: marked(found),
                            english: "If this line goes \(english) here, the moves that must follow get stuck (see the marked squares). So it is cut back.",
                            dutch: "Gaat deze lijn hier \(dutch), dan lopen de zetten die moeten volgen vast (zie de gemarkeerde vakken). Daarom is hij ingekort.",
                            level: 1, isFix: true)
        }
        return plain
    }

    /// The squares of a `problem` result.
    static func marked(_ wrong: [Int]) -> [Int] {
        var result = [Int]()
        var index = 1
        while index < wrong.count {
            result.append(wrong[index])
            index += 1
        }
        return result
    }

    /// The player's lines after a step of `next`: the colour's line keeps `values[1]` squares
    /// and gets `cells` after them. Another line on one of those squares is cut back.
    public static func apply(_ step: HintStep, to lines: [[Int]]) -> [[Int]] {
        if step.values.count < 2 { return lines }
        let colour = step.values[0]
        let keep = step.values[1]
        if colour < 0 || colour >= lines.count { return lines }
        var line = [Int]()
        var index = 0
        while index < keep && index < lines[colour].count {
            line.append(lines[colour][index])
            index += 1
        }
        for cell in step.cells { line.append(cell) }
        var result = [[Int]]()
        var other = 0
        while other < lines.count {
            if other == colour {
                result.append(line)
            } else {
                // Up to the first square the new line takes.
                var cut = [Int]()
                var crossed = false
                for cell in lines[other] {
                    if !crossed {
                        for taken in step.cells {
                            if taken == cell { crossed = true }
                        }
                        if !crossed { cut.append(cell) }
                    }
                }
                result.append(cut)
            }
            other += 1
        }
        return result
    }

    /// Solves from the bare dots with steps up to `maxLevel`. Nil when the reasoner gets
    /// stuck or the board does not end up full.
    public static func grade(size: Int, ends: [Int], maxLevel: Int) -> PuzzleGrade? {
        let solved = solve(size: size, ends: ends, maxLevel: maxLevel, maxHard: size * size)
        if solved.isEmpty { return nil }
        return PuzzleGrade(level: solved[0], steps: solved[1], hardSteps: solved[2])
    }

    /// `[level, steps, hardSteps]` followed by the colour of every square, or empty when the
    /// reasoner gets stuck, needs more than `maxHard` steps above level 1, or leaves squares
    /// empty.
    static func solve(size: Int, ends: [Int], maxLevel: Int, maxHard: Int) -> [Int] {
        let cells = size * size
        var lines = [[Int]]()
        var largest = -1
        for value in ends {
            if value > largest { largest = value }
        }
        var colour = 0
        while colour <= largest {
            lines.append([Int]())
            colour += 1
        }
        guard let start = board(size: size, ends: ends, lines: lines) else { return [Int]() }
        let nb = table(size)
        var current = start
        var level = 0
        var steps = 0
        var hard = 0
        var rounds = 0
        while !isComplete(current, cells) {
            rounds += 1
            if rounds > cells + 1 { return [Int]() }
            let raw = easy(nb, size, current)
            if !raw.isEmpty {
                current = follow(current, cells, raw)
                steps += 1
                if level < 1 { level = 1 }
                continue
            }
            if maxLevel < 2 || hard >= maxHard { return [Int]() }
            guard let found = look(nb, size, current, maxLevel) else { return [Int]() }
            var from = found.values[1]
            for cell in found.cells {
                current = applied(current, cells, found.values[0], from, cell)
                from = cell
            }
            steps += 1
            hard += 1
            if found.level > level { level = found.level }
        }
        var result = [level, steps, hard]
        var cell = 0
        while cell < cells {
            if current[cell] < 0 { return [Int]() }
            result.append(current[cell])
            cell += 1
        }
        return result
    }

    // MARK: - The board
    //
    // One flat list, so a try is a cheap copy: the colour of every square (-1 empty), then
    // per colour three numbers: the end that moves, the other end, and how far the line is
    // (0 not started: both dots can move; 1 started; 2 finished).

    /// How many squares of `line` follow the solution path from one of its dots.
    static func rightCount(_ wanted: [Int], _ line: [Int]) -> Int {
        if line.isEmpty || wanted.isEmpty { return 0 }
        let forward = line[0] == wanted[0]
        if !forward && line[0] != wanted[wanted.count - 1] { return 0 }
        var index = 0
        while index < line.count && index < wanted.count {
            let cell = forward ? wanted[index] : wanted[wanted.count - 1 - index]
            if line[index] != cell { return index }
            index += 1
        }
        return index
    }

    /// The board for these lines; nil when the dots are malformed. Lines are taken as drawn
    /// from a dot of their colour through free squares.
    static func board(size: Int, ends: [Int], lines: [[Int]]) -> [Int]? {
        let cells = size * size
        if ends.count != cells { return nil }
        let colours = lines.count
        var result = ends
        var first = Array(repeating: -1, count: colours)
        var second = Array(repeating: -1, count: colours)
        var cell = 0
        while cell < cells {
            let colour = ends[cell]
            if colour >= colours || colour < -1 { return nil }
            if colour >= 0 {
                if first[colour] < 0 {
                    first[colour] = cell
                } else if second[colour] < 0 {
                    second[colour] = cell
                } else {
                    return nil
                }
            }
            cell += 1
        }
        var colour = 0
        while colour < colours {
            if second[colour] < 0 { return nil }
            let line = lines[colour]
            if line.count < 2 {
                result.append(first[colour])
                result.append(second[colour])
                result.append(0)
            } else {
                for taken in line {
                    if taken < 0 || taken >= cells { return nil }
                    result[taken] = colour
                }
                let last = line[line.count - 1]
                let other = line[0] == first[colour] ? second[colour] : first[colour]
                if last == other {
                    result.append(other)
                    result.append(other)
                    result.append(2)
                } else {
                    result.append(last)
                    result.append(other)
                    result.append(1)
                }
            }
            colour += 1
        }
        return result
    }

    /// Four neighbours per square (up, left, right, down), -1 outside the board.
    static func table(_ size: Int) -> [Int] {
        let cells = size * size
        var nb = Array(repeating: -1, count: cells * 4)
        var cell = 0
        while cell < cells {
            let row = cell / size
            let col = cell % size
            if row > 0 { nb[cell * 4] = cell - size }
            if col > 0 { nb[cell * 4 + 1] = cell - 1 }
            if col + 1 < size { nb[cell * 4 + 2] = cell + 1 }
            if row + 1 < size { nb[cell * 4 + 3] = cell + size }
            cell += 1
        }
        return nb
    }

    static func isComplete(_ s: [Int], _ cells: Int) -> Bool {
        var at = cells + 2
        while at < s.count {
            if s[at] != 2 { return false }
            at += 3
        }
        return true
    }

    static func adjacent(_ nb: [Int], _ a: Int, _ b: Int) -> Bool {
        let at = a * 4
        return nb[at] == b || nb[at + 1] == b || nb[at + 2] == b || nb[at + 3] == b
    }

    /// 0 up, 1 left, 2 right, 3 down.
    static func way(_ nb: [Int], _ from: Int, _ to: Int) -> Int {
        var d = 0
        while d < 4 {
            if nb[from * 4 + d] == to { return d }
            d += 1
        }
        return 0
    }

    /// The colour still has two loose ends: not finished, and its ends are not neighbours
    /// (those join each other, nothing else).
    static func isOpen(_ nb: [Int], _ s: [Int], _ cells: Int, _ colour: Int) -> Bool {
        let at = cells + colour * 3
        if s[at + 2] == 2 { return false }
        return !adjacent(nb, s[at], s[at + 1])
    }

    /// A loose end: the end of a line or a dot not reached yet, of an open colour.
    static func isOpenEnd(_ nb: [Int], _ s: [Int], _ cells: Int, _ cell: Int) -> Bool {
        let colour = s[cell]
        if colour < 0 { return false }
        let at = cells + colour * 3
        if s[at] != cell && s[at + 1] != cell { return false }
        return isOpen(nb, s, cells, colour)
    }

    /// `cell` lies next to a square of `colour` other than `from` and `partner`.
    static func touchesOwn(_ nb: [Int], _ s: [Int], _ cell: Int, _ colour: Int, _ from: Int, _ partner: Int) -> Bool {
        var d = 0
        while d < 4 {
            let other = nb[cell * 4 + d]
            if other >= 0 && other != from && other != partner && s[other] == colour { return true }
            d += 1
        }
        return false
    }

    /// Where the end `from` of `colour` can go: only its other end when that is a neighbour,
    /// else the empty neighbours that do not lie alongside the colour's own line.
    static func moves(_ nb: [Int], _ s: [Int], _ cells: Int, _ colour: Int, _ from: Int) -> [Int] {
        let at = cells + colour * 3
        let partner = s[at] == from ? s[at + 1] : s[at]
        var result = [Int]()
        if adjacent(nb, from, partner) {
            result.append(partner)
            return result
        }
        var d = 0
        while d < 4 {
            let next = nb[from * 4 + d]
            if next >= 0 && s[next] < 0 && !touchesOwn(nb, s, next, colour, from, partner) { result.append(next) }
            d += 1
        }
        return result
    }

    /// Empty neighbours of `from` that are ruled out only because they lie alongside the line.
    static func besideSelf(_ nb: [Int], _ s: [Int], _ cells: Int, _ colour: Int, _ from: Int) -> Int {
        let at = cells + colour * 3
        let partner = s[at] == from ? s[at + 1] : s[at]
        var count = 0
        var d = 0
        while d < 4 {
            let next = nb[from * 4 + d]
            if next >= 0 && s[next] < 0 && touchesOwn(nb, s, next, colour, from, partner) { count += 1 }
            d += 1
        }
        return count
    }

    /// The board after the end `from` of `colour` moved to `to` (its other end: finished).
    static func applied(_ s: [Int], _ cells: Int, _ colour: Int, _ from: Int, _ to: Int) -> [Int] {
        var t = s
        let at = cells + colour * 3
        let partner = t[at] == from ? t[at + 1] : t[at]
        if to == partner {
            t[at] = partner
            t[at + 1] = partner
            t[at + 2] = 2
            return t
        }
        t[to] = colour
        t[at] = to
        t[at + 1] = partner
        t[at + 2] = 1
        return t
    }

    /// The board after a level 1 move of `easy`.
    static func follow(_ s: [Int], _ cells: Int, _ raw: [Int]) -> [Int] {
        var t = s
        var from = raw[2]
        var index = 3
        while index < raw.count {
            t = applied(t, cells, raw[1], from, raw[index])
            from = raw[index]
            index += 1
        }
        return t
    }

    /// What is wrong with the board at a glance: empty when nothing, else a kind and the
    /// squares that show it. 1: an empty square with fewer than two open neighbours. 2: a
    /// loose end with no way out. 3: the two ends of a colour cut off from each other.
    /// 4: a pocket of empty squares no line can fill.
    static func problem(_ nb: [Int], _ s: [Int], _ cells: Int) -> [Int] {
        let colours = (s.count - cells) / 3
        var cell = 0
        while cell < cells {
            if s[cell] < 0 {
                var open = 0
                var d = 0
                while d < 4 {
                    let other = nb[cell * 4 + d]
                    if other >= 0 && (s[other] < 0 || isOpenEnd(nb, s, cells, other)) { open += 1 }
                    d += 1
                }
                if open < 2 { return [1, cell] }
            }
            cell += 1
        }
        var colour = 0
        while colour < colours {
            if isOpen(nb, s, cells, colour) {
                let at = cells + colour * 3
                if moves(nb, s, cells, colour, s[at]).isEmpty { return [2, s[at]] }
                var free = 0
                var d = 0
                while d < 4 {
                    let other = nb[s[at + 1] * 4 + d]
                    if other >= 0 && s[other] < 0 { free += 1 }
                    d += 1
                }
                if free == 0 { return [2, s[at + 1]] }
            }
            colour += 1
        }
        // Regions of empty squares.
        var region = Array(repeating: -1, count: cells)
        var stack = Array(repeating: 0, count: cells)
        var regions = 0
        cell = 0
        while cell < cells {
            if s[cell] < 0 && region[cell] < 0 {
                region[cell] = regions
                var top = 0
                stack[top] = cell
                top += 1
                while top > 0 {
                    top -= 1
                    let current = stack[top]
                    var d = 0
                    while d < 4 {
                        let other = nb[current * 4 + d]
                        if other >= 0 && s[other] < 0 && region[other] < 0 {
                            region[other] = regions
                            stack[top] = other
                            top += 1
                        }
                        d += 1
                    }
                }
                regions += 1
            }
            cell += 1
        }
        var used = Array(repeating: false, count: regions + 1)
        colour = 0
        while colour < colours {
            if isOpen(nb, s, cells, colour) {
                let at = cells + colour * 3
                var shared = false
                var d = 0
                while d < 4 {
                    let a = nb[s[at] * 4 + d]
                    if a >= 0 && s[a] < 0 {
                        var e = 0
                        while e < 4 {
                            let b = nb[s[at + 1] * 4 + e]
                            if b >= 0 && s[b] < 0 && region[b] == region[a] {
                                used[region[a]] = true
                                shared = true
                            }
                            e += 1
                        }
                    }
                    d += 1
                }
                if !shared { return [3, s[at], s[at + 1]] }
            }
            colour += 1
        }
        var label = 0
        while label < regions {
            if !used[label] {
                var result = [4]
                cell = 0
                while cell < cells {
                    if region[cell] == label { result.append(cell) }
                    cell += 1
                }
                return result
            }
            label += 1
        }
        return [Int]()
    }

    // MARK: - Level 1

    /// The first level 1 move: `[technique, colour, from, squares…]`, or empty. Techniques:
    /// 1 join, 2 one way (the squares run on while there is one way), 3 passage.
    static func easy(_ nb: [Int], _ size: Int, _ s: [Int]) -> [Int] {
        let cells = size * size
        let colours = (s.count - cells) / 3
        // Join.
        var colour = 0
        while colour < colours {
            let at = cells + colour * 3
            if s[at + 2] != 2 && adjacent(nb, s[at], s[at + 1]) {
                return [1, colour, s[at], s[at + 1]]
            }
            colour += 1
        }
        // One way.
        colour = 0
        while colour < colours {
            let at = cells + colour * 3
            if s[at + 2] != 2 {
                var side = 0
                while side < 2 {
                    if side == 0 || s[at + 2] == 0 {
                        let from = s[at + side]
                        let options = moves(nb, s, cells, colour, from)
                        if options.count == 1 {
                            var result = [2, colour, from, options[0]]
                            var t = applied(s, cells, colour, from, options[0])
                            var head = options[0]
                            while t[at + 2] != 2 {
                                let more = moves(nb, t, cells, colour, head)
                                if more.count != 1 { break }
                                if more[0] != t[at + 1] && besideSelf(nb, t, cells, colour, head) > 0 { break }
                                t = applied(t, cells, colour, head, more[0])
                                head = more[0]
                                result.append(head)
                            }
                            return result
                        }
                    }
                    side += 1
                }
            }
            colour += 1
        }
        // Passage.
        var cell = 0
        while cell < cells {
            if s[cell] < 0 {
                var open = 0
                var end = -1
                var d = 0
                while d < 4 {
                    let other = nb[cell * 4 + d]
                    if other >= 0 {
                        if s[other] < 0 {
                            open += 1
                        } else if isOpenEnd(nb, s, cells, other) {
                            open += 1
                            let at = cells + s[other] * 3
                            // An end that can move: the end of a line, or a dot not started.
                            if end < 0 && (s[at] == other || s[at + 2] == 0) { end = other }
                        }
                    }
                    d += 1
                }
                if open == 2 && end >= 0 {
                    let mine = s[end]
                    var allowed = false
                    for option in moves(nb, s, cells, mine, end) {
                        if option == cell { allowed = true }
                    }
                    if allowed {
                        var result = [3, mine, end, cell]
                        let t = applied(s, cells, mine, end, cell)
                        let at = cells + mine * 3
                        if adjacent(nb, cell, t[at + 1]) { result.append(t[at + 1]) }
                        return result
                    }
                }
            }
            cell += 1
        }
        return [Int]()
    }

    /// The words for a level 1 move. `values` is `[colour, from]`, not yet in the form the
    /// player's lines need (`next` does that).
    static func describe(_ nb: [Int], _ size: Int, _ s: [Int], _ raw: [Int]) -> HintStep {
        let cells = size * size
        let colour = raw[1]
        let from = raw[2]
        let fresh = s[cells + colour * 3 + 2] == 0
        var added = [Int]()
        var index = 3
        while index < raw.count {
            added.append(raw[index])
            index += 1
        }
        if raw[0] == 1 {
            if fresh {
                return HintStep(cells: added, values: [colour, from], because: [Int](),
                                english: "These two dots are neighbours: join them straight away.",
                                dutch: "Deze twee stippen liggen naast elkaar: verbind ze meteen.",
                                level: 1)
            }
            return HintStep(cells: added, values: [colour, from], because: [Int](),
                            english: "The end of this line lies next to its own dot: join them.",
                            dutch: "Het eind van deze lijn ligt naast zijn eigen stip: verbind ze.",
                            level: 1)
        }
        if raw[0] == 2 {
            if besideSelf(nb, s, cells, colour, from) > 0 {
                return HintStep(cells: added, values: [colour, from], because: [from],
                                english: "A line never runs alongside itself, so this line can go only one way.",
                                dutch: "Een lijn loopt nooit langs zichzelf, dus deze lijn kan maar één kant op.",
                                level: 1)
            }
            if fresh {
                return HintStep(cells: added, values: [colour, from], because: [from],
                                english: "From this dot the line can go only one way.",
                                dutch: "Vanaf deze stip kan de lijn maar één kant op.",
                                level: 1)
            }
            return HintStep(cells: added, values: [colour, from], because: [from],
                            english: "This line can go only one way.",
                            dutch: "Deze lijn kan maar één kant op.",
                            level: 1)
        }
        let square = raw[3]
        let row = square / size
        let col = square % size
        let corner = (row == 0 || row == size - 1) && (col == 0 || col == size - 1)
        if corner {
            return HintStep(cells: added, values: [colour, from], because: [square],
                            english: "This corner square has only two neighbours: this line must run through it.",
                            dutch: "Dit hoekvak heeft maar twee buren: deze lijn moet erdoorheen.",
                            level: 1)
        }
        return HintStep(cells: added, values: [colour, from], because: [square],
                        english: "This square has only two open neighbours left, so a line runs through both. This line must enter it.",
                        dutch: "Dit vak heeft nog maar twee open buren, dus er loopt een lijn door beide. Deze lijn moet erin.",
                        level: 1)
    }

    // MARK: - Levels 2 and 3

    /// The first step up to `maxLevel`, with `values` as `[colour, from]`.
    static func step(_ nb: [Int], _ size: Int, _ s: [Int], _ maxLevel: Int) -> HintStep? {
        let raw = easy(nb, size, s)
        if !raw.isEmpty { return describe(nb, size, s, raw) }
        if maxLevel < 2 { return nil }
        return look(nb, size, s, maxLevel)
    }

    /// Level 2, then level 3: a line end of which all ways but one go wrong.
    static func look(_ nb: [Int], _ size: Int, _ s: [Int], _ maxLevel: Int) -> HintStep? {
        let cells = size * size
        let colours = (s.count - cells) / 3
        var depth = 2
        while depth <= maxLevel && depth <= 3 {
            var colour = 0
            while colour < colours {
                let at = cells + colour * 3
                if s[at + 2] != 2 {
                    var side = 0
                    while side < 2 {
                        if side == 0 || s[at + 2] == 0 {
                            let from = s[at + side]
                            let options = moves(nb, s, cells, colour, from)
                            if options.count >= 2 {
                                var good = -1
                                var goods = 0
                                var bad = [Int]()
                                var kind = 0
                                var marks = [Int]()
                                for option in options {
                                    let wrong = tried(nb, size, s, colour, from, option, depth == 3)
                                    if wrong.isEmpty {
                                        good = option
                                        goods += 1
                                    } else {
                                        bad.append(way(nb, from, option))
                                        kind = wrong[0]
                                        // The new end of the line itself that is stuck.
                                        if kind == 2 && wrong[1] == option { kind = 5 }
                                        var index = 1
                                        while index < wrong.count {
                                            marks.append(wrong[index])
                                            index += 1
                                        }
                                    }
                                }
                                if goods == 1 {
                                    var added = [good]
                                    let t = applied(s, cells, colour, from, good)
                                    if t[at + 2] != 2 && adjacent(nb, good, t[at + 1]) { added.append(t[at + 1]) }
                                    let texts = words(bad: bad, kind: kind, good: way(nb, from, good), follows: depth == 3)
                                    return HintStep(cells: added, values: [colour, from], because: marks,
                                                    english: texts[0], dutch: texts[1], level: depth)
                                }
                            }
                        }
                        side += 1
                    }
                }
                colour += 1
            }
            depth += 1
        }
        return nil
    }

    /// What goes wrong (see `problem`) when the end `from` of `colour` goes to `to`; empty
    /// when nothing shows. With `follows` the level 1 moves that must come next are played
    /// too, as far as `followLimit`.
    static func tried(_ nb: [Int], _ size: Int, _ s: [Int], _ colour: Int, _ from: Int, _ to: Int, _ follows: Bool) -> [Int] {
        let cells = size * size
        var t = applied(s, cells, colour, from, to)
        let at = cells + colour * 3
        if t[at + 2] != 2 && adjacent(nb, to, t[at + 1]) {
            t = applied(t, cells, colour, to, t[at + 1])
        }
        var wrong = problem(nb, t, cells)
        if !wrong.isEmpty || !follows { return wrong }
        var round = 0
        while round < followLimit {
            let raw = easy(nb, size, t)
            if raw.isEmpty { break }
            t = follow(t, cells, raw)
            wrong = problem(nb, t, cells)
            if !wrong.isEmpty { return wrong }
            round += 1
        }
        return [Int]()
    }

    /// English and Dutch for a look ahead: the ways that go wrong, why, and the way left.
    static func words(bad: [Int], kind: Int, good: Int, follows: Bool) -> [String] {
        if follows {
            return ["If this line goes \(wayEnglish[bad[0]]), the moves that must follow get stuck. So it goes \(wayEnglish[good]).",
                    "Gaat deze lijn \(wayDutch[bad[0]]), dan lopen de zetten die daarop moeten volgen vast. Dus gaat hij \(wayDutch[good])."]
        }
        if bad.count > 1 {
            return ["If this line goes \(wayEnglish[bad[0]]) or \(wayEnglish[bad[1]]), it gets stuck at once (see the marked squares). So it goes \(wayEnglish[good]).",
                    "Gaat deze lijn \(wayDutch[bad[0]]) of \(wayDutch[bad[1]]), dan loopt het meteen vast (zie de gemarkeerde vakken). Dus gaat hij \(wayDutch[good])."]
        }
        let why = clause(kind)
        return ["If this line goes \(wayEnglish[bad[0]]), \(why[0]). So it goes \(wayEnglish[good]).",
                "Gaat deze lijn \(wayDutch[bad[0]]), dan \(why[1]). Dus gaat hij \(wayDutch[good])."]
    }

    /// What goes wrong, in English and Dutch, for a kind of `problem`; 5 is kind 2 for the
    /// end of the line that just moved. The Dutch reads after "dan" or after a clause.
    static func clause(_ kind: Int) -> [String] {
        if kind == 2 { return ["this line end has no way out", "kan dit uiteinde geen kant meer op"] }
        if kind == 5 { return ["it is stuck at once", "zit hij meteen vast"] }
        if kind == 3 { return ["these two ends can no longer meet", "kunnen deze twee uiteinden elkaar niet meer bereiken"] }
        if kind == 4 { return ["these squares are cut off and no line can fill them", "raken deze vakken afgesloten en kan geen lijn ze vullen"] }
        return ["this square gets closed in", "raakt dit vak ingesloten"]
    }
}
