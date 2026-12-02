import SwiftUI
import PibblesCore

/// Duo: tap a square to cycle empty → teal → purple → empty.
struct LogicBoardView: View {
    let puzzle: LogicPuzzle
    let width: Double
    /// Room for the whole board view (board, extras and buttons): it must fit the screen.
    let height: Double
    /// Keeps the board and the clock, so the puzzle can be continued later.
    let model: PlayModel
    let onSolved: (Int, String) -> Void
    @State var values: [Int]
    @State var hints = 0
    @State var reported = false
    /// Boards before each move, newest last: one step back pops the last one.
    @State var history = [[Int]]()
    /// The last hint, while its reason is on screen.
    @State var step: HintStep? = nil

    init(puzzle: LogicPuzzle, width: Double, height: Double, model: PlayModel, onSolved: @escaping (Int, String) -> Void) {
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
    }

    var cellSize: Double {
        let n = Double(puzzle.size)
        let fromWidth = (width - (n - 1.0) * 4.0) / n
        let fromHeight = (height - 70.0 - (n - 1.0) * 4.0) / n
        return max(16.0, min(fromWidth, fromHeight))
    }

    var body: some View {
        let conflicts = LogicRules.conflicts(puzzle, values: values)
        return VStack(spacing: 16.0) {
            VStack(spacing: 4.0) {
                ForEach(0..<puzzle.size, id: \.self) { row in
                    HStack(spacing: 4.0) {
                        ForEach(0..<puzzle.size, id: \.self) { col in
                            square(row * puzzle.size + col, bad: conflicts.contains(row * puzzle.size + col))
                        }
                    }
                }
            }
            .frame(width: width)
            BoardControls(hints: hints, canUndo: !history.isEmpty && !reported, step: step, onHint: { hint() }, onUndo: { undo() }, onClear: {
                if reported || values == puzzle.givens { return }
                remember()
                values = puzzle.givens
                step = nil
                persist()
            }, onDismiss: { step = nil })
        }
    }

    func square(_ index: Int, bad: Bool) -> some View {
        let value = values[index]
        let given = puzzle.givens[index] >= 0
        let hinted = step?.cells.contains(index) ?? false
        let reason = step?.because.contains(index) ?? false
        return ZStack {
            RoundedRectangle(cornerRadius: cellSize * 0.2)
                .fill(reason ? PibblesStyle.mustard.opacity(0.28) : PibblesStyle.cell)
                .overlay(RoundedRectangle(cornerRadius: cellSize * 0.2).stroke(hinted ? PibblesStyle.mustard : PibblesStyle.line, lineWidth: hinted ? 3.0 : 1.0))
            if value >= 0 {
                Circle()
                    .fill(value == 0 ? PibblesStyle.teal : PibblesStyle.purple)
                    .frame(width: cellSize * 0.66, height: cellSize * 0.66)
                    .overlay(Circle().stroke(bad ? PibblesStyle.bad : (given ? PibblesStyle.ink.opacity(0.35) : Color.clear), lineWidth: bad ? 3.0 : 2.0))
            }
            if given {
                Circle()
                    .fill(Color.white.opacity(0.8))
                    .frame(width: cellSize * 0.12, height: cellSize * 0.12)
            }
        }
        .frame(width: cellSize, height: cellSize)
        .onTapGesture {
            if given || reported { return }
            remember()
            step = nil
            var copy = values
            copy[index] = value < 0 ? 0 : (value == 0 ? 1 : -1)
            values = copy
            check()
        }
    }

    /// The next move that can be reasoned out, filled in, with the reason under the board.
    func hint() {
        if reported { return }
        guard let found = LogicReasoner.next(puzzle, values: values) else { return }
        remember()
        var copy = values
        var k = 0
        while k < found.cells.count {
            copy[found.cells[k]] = found.values[k]
            k += 1
        }
        values = copy
        step = found
        hints += 1
        check()
    }

    func remember() {
        var copy = history
        copy.append(values)
        if copy.count > 200 { copy.removeFirst() }
        history = copy
    }

    func undo() {
        if reported || history.isEmpty { return }
        var copy = history
        values = copy.removeLast()
        history = copy
        step = nil
        persist()
    }

    func persist() {
        model.save(hints: hints, values: values, lists: [[Int]]())
    }

    func check() {
        persist()
        if !reported && LogicRules.isSolved(puzzle, values: values) {
            reported = true
            onSolved(hints, Answer.list(values))
        }
    }
}
