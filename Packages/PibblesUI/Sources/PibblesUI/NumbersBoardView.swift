import SwiftUI
import PibblesCore

/// Number buttons under Signs and Sums.
struct NumberPad: View {
    let size: Int
    /// Room for the row: the buttons get narrower when they do not fit at 44.
    var width: Double = 460.0
    /// nil: no notes button. Else whether the numbers now go in as notes.
    var noting: Bool? = nil
    var onNotes: () -> Void = {}
    let onNumber: (Int) -> Void

    var buttonWidth: Double {
        let count = Double(size + 1 + (noting == nil ? 0 : 1))
        return max(28.0, min(44.0, (width - 8.0 * (count - 1.0)) / count))
    }

    var body: some View {
        HStack(spacing: 8.0) {
            ForEach(1..<(size + 1), id: \.self) { value in
                padButton("\(value)") { onNumber(value) }
            }
            padButton("⌫") { onNumber(0) }
            if let noting {
                Button(action: onNotes) {
                    PencilMark()
                        .stroke(noting ? Color.white : PibblesStyle.ink, style: StrokeStyle(lineWidth: 2.0, lineCap: .round, lineJoin: .round))
                        .frame(width: 20.0, height: 20.0)
                        .frame(width: buttonWidth, height: 48.0)
                        .background(noting ? PibblesStyle.purple : PibblesStyle.surface)
                        .clipShape(RoundedRectangle(cornerRadius: 12.0))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(T.s("Notes", "Notities"))
            }
        }
    }

    func padButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(PibblesStyle.title(20.0))
                .foregroundStyle(PibblesStyle.ink)
                .frame(width: buttonWidth, height: 48.0)
                .background(PibblesStyle.surface)
                .clipShape(RoundedRectangle(cornerRadius: 12.0))
        }
        .buttonStyle(.plain)
    }
}

/// A drawn pencil, for the notes button.
struct PencilMark: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let w = rect.width
        let h = rect.height
        path.move(to: CGPoint(x: rect.minX + w * 0.68, y: rect.minY + h * 0.12))
        path.addLine(to: CGPoint(x: rect.minX + w * 0.88, y: rect.minY + h * 0.32))
        path.addLine(to: CGPoint(x: rect.minX + w * 0.32, y: rect.minY + h * 0.88))
        path.addLine(to: CGPoint(x: rect.minX + w * 0.08, y: rect.minY + h * 0.92))
        path.addLine(to: CGPoint(x: rect.minX + w * 0.12, y: rect.minY + h * 0.68))
        path.addLine(to: CGPoint(x: rect.minX + w * 0.68, y: rect.minY + h * 0.12))
        path.move(to: CGPoint(x: rect.minX + w * 0.56, y: rect.minY + h * 0.24))
        path.addLine(to: CGPoint(x: rect.minX + w * 0.76, y: rect.minY + h * 0.44))
        return path
    }
}

/// Signs: a Latin square with < and > between some squares. Tap a square, then a number.
/// With the pencil on, numbers go in as small notes instead.
struct NumbersBoardView: View {
    let puzzle: NumbersPuzzle
    let width: Double
    /// Room for the whole board view (board, extras and buttons): it must fit the screen.
    let height: Double
    /// Keeps the board and the clock, so the puzzle can be continued later.
    let model: PlayModel
    let onSolved: (Int, String) -> Void
    @State var values: [Int]
    /// Pencil notes per square (`NumbersNotes`), kept with the saved game.
    @State var notes: [Int]
    /// The pencil is on: a number toggles a note in the selected square.
    @State var noting = false
    @State var selected = -1
    @State var hints = 0
    @State var reported = false
    /// Boards before each move (the numbers, then the notes), newest last: one step back
    /// pops the last one.
    @State var history = [[Int]]()
    /// The last hint, while its reason is on screen.
    @State var step: HintStep? = nil

    init(puzzle: NumbersPuzzle, width: Double, height: Double, model: PlayModel, onSolved: @escaping (Int, String) -> Void) {
        self.puzzle = puzzle
        self.width = width
        self.height = height
        self.model = model
        self.onSolved = onSolved
        let saved = model.saved
        if saved.values.count == puzzle.givens.count {
            self._values = State(initialValue: saved.values)
            self._hints = State(initialValue: saved.hints)
        } else {
            self._values = State(initialValue: puzzle.givens)
        }
        if saved.values.count == puzzle.givens.count && saved.lists.count == 1 && saved.lists[0].count == puzzle.givens.count {
            self._notes = State(initialValue: saved.lists[0])
        } else {
            self._notes = State(initialValue: NumbersNotes.empty(size: puzzle.size))
        }
    }

    let gap = 26.0

    var cellSize: Double {
        let n = Double(puzzle.size)
        let fromWidth = (width - (n - 1.0) * gap) / n
        let fromHeight = (height - 150.0 - (n - 1.0) * gap) / n
        return max(20.0, min(fromWidth, fromHeight))
    }

    /// Where the sign between two neighbouring squares points: always at the smaller one.
    /// -1 no sign, else a `SignChevron` direction.
    func sign(_ first: Int, _ second: Int, vertical: Bool) -> Int {
        for relation in puzzle.relations {
            if relation.lo == first && relation.hi == second { return vertical ? SignChevron.up : SignChevron.left }
            if relation.lo == second && relation.hi == first { return vertical ? SignChevron.down : SignChevron.right }
        }
        return -1
    }

    @ViewBuilder
    func signView(_ direction: Int, width: Double) -> some View {
        if direction >= 0 {
            SignChevron(direction: direction)
                .stroke(PibblesStyle.orange, style: StrokeStyle(lineWidth: 3.5, lineCap: .round, lineJoin: .round))
                .frame(width: 15.0, height: 15.0)
                .frame(width: width, height: gap)
        } else {
            Color.clear.frame(width: width, height: gap)
        }
    }

    var body: some View {
        let conflicts = NumbersRules.conflicts(puzzle, values: values)
        let n = puzzle.size
        return VStack(spacing: 16.0) {
            VStack(spacing: 0.0) {
                ForEach(0..<n, id: \.self) { row in
                    HStack(spacing: 0.0) {
                        ForEach(0..<n, id: \.self) { col in
                            square(row * n + col, bad: conflicts.contains(row * n + col))
                            if col < n - 1 {
                                signView(sign(row * n + col, row * n + col + 1, vertical: false), width: gap)
                            }
                        }
                    }
                    if row < n - 1 {
                        HStack(spacing: 0.0) {
                            ForEach(0..<n, id: \.self) { col in
                                signView(sign(row * n + col, row * n + col + n, vertical: true), width: cellSize)
                                if col < n - 1 {
                                    Spacer().frame(width: gap, height: gap)
                                }
                            }
                        }
                    }
                }
            }
            .frame(width: width)
            NumberPad(size: n, width: width, noting: noting, onNotes: { noting = !noting }, onNumber: { value in enter(value) })
            BoardControls(hints: hints, canUndo: !history.isEmpty && !reported, step: step, onHint: { hint() }, onUndo: { undo() }, onClear: {
                if reported || (values == puzzle.givens && NumbersNotes.isEmpty(notes)) { return }
                remember()
                values = puzzle.givens
                notes = NumbersNotes.empty(size: puzzle.size)
                selected = -1
                step = nil
                persist()
            }, onDismiss: { step = nil })
        }
    }

    func square(_ index: Int, bad: Bool) -> some View {
        let given = puzzle.givens[index] > 0
        let value = values[index]
        let hinted = step?.cells.contains(index) ?? false
        let reason = step?.because.contains(index) ?? false
        let ring = hinted || selected == index
        return ZStack {
            RoundedRectangle(cornerRadius: cellSize * 0.2)
                .fill(reason ? PibblesStyle.mustard.opacity(0.28) : (given ? PibblesStyle.sand : PibblesStyle.cell))
                .overlay(RoundedRectangle(cornerRadius: cellSize * 0.2)
                    .stroke(hinted ? PibblesStyle.mustard : (selected == index ? PibblesStyle.purple : PibblesStyle.line), lineWidth: ring ? 3.0 : 1.0))
            if value > 0 {
                Text("\(value)")
                    .font(PibblesStyle.title(cellSize * 0.48))
                    .foregroundStyle(bad ? PibblesStyle.bad : (given ? PibblesStyle.ink : PibblesStyle.purple))
            } else if notes[index] != 0 {
                noteGrid(index)
            }
        }
        .frame(width: cellSize, height: cellSize)
        .onTapGesture {
            if given || reported { return }
            selected = index
        }
    }

    /// The notes of an empty square: small numbers, each on its own spot.
    func noteGrid(_ index: Int) -> some View {
        let columns = puzzle.size <= 4 ? 2 : 3
        let rows = (puzzle.size + columns - 1) / columns
        let slot = cellSize * 0.84 / Double(max(columns, rows))
        return VStack(spacing: 0.0) {
            ForEach(0..<rows, id: \.self) { row in
                HStack(spacing: 0.0) {
                    ForEach(0..<columns, id: \.self) { col in
                        Text(noteText(index, row * columns + col + 1))
                            .font(PibblesStyle.text(slot * 0.8, .semibold))
                            .foregroundStyle(PibblesStyle.muted)
                            .frame(width: slot, height: slot)
                    }
                }
            }
        }
    }

    func noteText(_ index: Int, _ value: Int) -> String {
        if value <= puzzle.size && NumbersNotes.has(notes, cell: index, value: value) { return "\(value)" }
        return " "
    }

    func enter(_ value: Int) {
        if selected < 0 || reported { return }
        if noting {
            // Notes only go in an empty square; ⌫ takes all its notes away.
            if values[selected] != 0 { return }
            if value == 0 && notes[selected] == 0 { return }
            remember()
            step = nil
            if value == 0 {
                notes = NumbersNotes.cleared(notes, cell: selected)
            } else {
                notes = NumbersNotes.toggled(notes, cell: selected, value: value)
            }
            persist()
            return
        }
        if values[selected] == value {
            step = nil
            return
        }
        remember()
        step = nil
        var copy = values
        copy[selected] = value
        values = copy
        notes = NumbersNotes.afterEntering(notes, size: puzzle.size, cell: selected, value: value)
        check()
    }

    /// The next move that can be reasoned out, filled in, with the reason under the board.
    func hint() {
        if reported { return }
        guard let found = NumbersReasoner.next(puzzle, values: values) else { return }
        remember()
        var copy = values
        var k = 0
        while k < found.cells.count {
            copy[found.cells[k]] = found.values[k]
            notes = NumbersNotes.afterEntering(notes, size: puzzle.size, cell: found.cells[k], value: found.values[k])
            k += 1
        }
        values = copy
        step = found
        selected = -1
        hints += 1
        check()
    }

    func remember() {
        var board = values
        for note in notes { board.append(note) }
        var copy = history
        copy.append(board)
        if copy.count > 200 { copy.removeFirst() }
        history = copy
    }

    func undo() {
        if reported || history.isEmpty { return }
        var copy = history
        let board = copy.removeLast()
        let count = puzzle.givens.count
        if board.count == count * 2 {
            var oldValues = [Int]()
            var oldNotes = [Int]()
            var k = 0
            while k < count {
                oldValues.append(board[k])
                oldNotes.append(board[count + k])
                k += 1
            }
            values = oldValues
            notes = oldNotes
        }
        history = copy
        step = nil
        persist()
    }

    func persist() {
        model.save(hints: hints, values: values, lists: [notes])
    }

    func check() {
        persist()
        if !reported && NumbersRules.isSolved(puzzle, values: values) {
            reported = true
            selected = -1
            onSolved(hints, Answer.list(values))
        }
    }
}

/// A bold arrowhead between two Signs squares; the point is at the smaller number.
struct SignChevron: Shape {
    static let left = 0
    static let right = 1
    static let up = 2
    static let down = 3
    let direction: Int

    func path(in rect: CGRect) -> Path {
        let w = rect.width
        let h = rect.height
        var path = Path()
        if direction == SignChevron.left {
            path.move(to: CGPoint(x: w * 0.75, y: 0.0))
            path.addLine(to: CGPoint(x: w * 0.2, y: h * 0.5))
            path.addLine(to: CGPoint(x: w * 0.75, y: h))
        } else if direction == SignChevron.right {
            path.move(to: CGPoint(x: w * 0.25, y: 0.0))
            path.addLine(to: CGPoint(x: w * 0.8, y: h * 0.5))
            path.addLine(to: CGPoint(x: w * 0.25, y: h))
        } else if direction == SignChevron.up {
            path.move(to: CGPoint(x: 0.0, y: h * 0.75))
            path.addLine(to: CGPoint(x: w * 0.5, y: h * 0.2))
            path.addLine(to: CGPoint(x: w, y: h * 0.75))
        } else {
            path.move(to: CGPoint(x: 0.0, y: h * 0.25))
            path.addLine(to: CGPoint(x: w * 0.5, y: h * 0.8))
            path.addLine(to: CGPoint(x: w, y: h * 0.25))
        }
        return path
    }
}
