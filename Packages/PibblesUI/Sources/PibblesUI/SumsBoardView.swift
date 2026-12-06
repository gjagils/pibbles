import SwiftUI
import PibblesCore

/// Sums: a Latin square in outlined blocks; each block adds up to its small number.
struct SumsBoardView: View {
    let puzzle: SumsPuzzle
    let width: Double
    /// Room for the whole board view (board, extras and buttons): it must fit the screen.
    let height: Double
    /// Keeps the board and the clock, so the puzzle can be continued later.
    let model: PlayModel
    let onSolved: (Int, String) -> Void
    @State var values: [Int]
    @State var selected = -1
    @State var hints = 0
    @State var reported = false
    /// Boards before each move, newest last: one step back pops the last one.
    @State var history = [[Int]]()
    /// The last hint, while its reason is on screen.
    @State var step: HintStep? = nil

    init(puzzle: SumsPuzzle, width: Double, height: Double, model: PlayModel, onSolved: @escaping (Int, String) -> Void) {
        self.puzzle = puzzle
        self.width = width
        self.height = height
        self.model = model
        self.onSolved = onSolved
        var empty = [Int]()
        for _ in 0..<(puzzle.size * puzzle.size) { empty.append(0) }
        let saved = model.saved
        if saved.values.count == puzzle.size * puzzle.size {
            self._values = State(initialValue: saved.values)
            self._hints = State(initialValue: saved.hints)
        } else {
            self._values = State(initialValue: empty)
        }
    }

    var cellSize: Double {
        let n = Double(puzzle.size)
        // Number pad, buttons and spacing; the reason of a hint can be taller than the buttons.
        return max(20.0, min(width / n, (height - 156.0) / n))
    }

    var body: some View {
        let conflicts = SumsRules.conflicts(puzzle, values: values)
        let labels = SumsRules.cageLabelCells(puzzle)
        let n = puzzle.size
        return VStack(spacing: 16.0) {
            VStack(spacing: 0.0) {
                ForEach(0..<n, id: \.self) { row in
                    HStack(spacing: 0.0) {
                        ForEach(0..<n, id: \.self) { col in
                            square(row * n + col, bad: conflicts.contains(row * n + col), labels: labels)
                        }
                    }
                }
            }
            .frame(width: cellSize * Double(n))
            .background(PibblesStyle.cell)
            .overlay(Rectangle().stroke(PibblesStyle.ink, lineWidth: 2.5))
            NumberPad(size: n, onNumber: { value in enter(value) })
            BoardControls(hints: hints, canUndo: !history.isEmpty && !reported, step: step, onHint: { hint() }, onUndo: { undo() }, onClear: {
                var empty = [Int]()
                for _ in 0..<(n * n) { empty.append(0) }
                if reported || values == empty { return }
                remember()
                values = empty
                step = nil
                persist()
                selected = -1
            }, onDismiss: { step = nil })
        }
    }

    /// One square with thick edges where its block ends.
    func square(_ index: Int, bad: Bool, labels: [Int]) -> some View {
        let n = puzzle.size
        let row = index / n
        let col = index % n
        let cage = puzzle.cages[index]
        let top = row == 0 || puzzle.cages[index - n] != cage
        let bottom = row == n - 1 || puzzle.cages[index + n] != cage
        let left = col == 0 || puzzle.cages[index - 1] != cage
        let right = col == n - 1 || puzzle.cages[index + 1] != cage
        let thick = 2.5
        let thin = 1.2
        let value = values[index]
        let hinted = step?.cells.contains(index) ?? false
        let reason = step?.because.contains(index) ?? false
        return ZStack(alignment: .topLeading) {
            Rectangle()
                .fill(reason ? PibblesStyle.mustard.opacity(0.28) : (selected == index ? PibblesStyle.sand : PibblesStyle.cell))
            VStack(spacing: 0.0) {
                Rectangle().fill(top ? PibblesStyle.ink : PibblesStyle.muted.opacity(0.45)).frame(height: top ? thick : thin)
                Spacer()
                Rectangle().fill(bottom ? PibblesStyle.ink : PibblesStyle.muted.opacity(0.45)).frame(height: bottom ? thick : thin)
            }
            HStack(spacing: 0.0) {
                Rectangle().fill(left ? PibblesStyle.ink : PibblesStyle.muted.opacity(0.45)).frame(width: left ? thick : thin)
                Spacer()
                Rectangle().fill(right ? PibblesStyle.ink : PibblesStyle.muted.opacity(0.45)).frame(width: right ? thick : thin)
            }
            if cage < labels.count && labels[cage] == index {
                Text("\(puzzle.sums[cage])")
                    .font(PibblesStyle.text(max(10.0, cellSize * 0.2), .semibold))
                    .foregroundStyle(PibblesStyle.muted)
                    .padding(.leading, 5.0)
                    .padding(.top, 3.0)
            }
            if value > 0 {
                Text("\(value)")
                    .font(PibblesStyle.title(cellSize * 0.45))
                    .foregroundStyle(bad ? PibblesStyle.bad : PibblesStyle.purple)
                    .frame(width: cellSize, height: cellSize)
            }
            if hinted {
                Rectangle()
                    .stroke(PibblesStyle.mustard, lineWidth: 3.0)
                    .padding(4.0)
            }
        }
        .frame(width: cellSize, height: cellSize)
        .onTapGesture {
            if reported { return }
            selected = index
        }
    }

    func enter(_ value: Int) {
        if selected < 0 || reported || values[selected] == value { return }
        remember()
        step = nil
        var copy = values
        copy[selected] = value
        values = copy
        check()
    }

    /// The next move that can be reasoned out, filled in, with the reason under the board.
    func hint() {
        if reported { return }
        guard let found = SumsReasoner.next(puzzle, values: values) else { return }
        remember()
        var copy = values
        var k = 0
        while k < found.cells.count {
            copy[found.cells[k]] = found.values[k]
            k += 1
        }
        values = copy
        step = found
        selected = -1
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
        if !reported && SumsRules.isSolved(puzzle, values: values) {
            reported = true
            selected = -1
            onSolved(hints, Answer.list(values))
        }
    }
}
