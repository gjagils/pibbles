import SwiftUI
import PibblesCore

/// Pixels: clues on the left and on top; tap to fill, or to mark × in the × mode.
struct PatternsBoardView: View {
    let puzzle: PatternsPuzzle
    let width: Double
    /// Room for the whole board view (board, extras and buttons): it must fit the screen.
    let height: Double
    /// Keeps the board and the clock, so the puzzle can be continued later.
    let model: PlayModel
    let onSolved: (Int, String) -> Void
    @State var cells: [Int]
    @State var markMode = false
    @State var hints = 0
    @State var reported = false
    /// Boards before each move, newest last: one step back pops the last one.
    @State var history = [[Int]]()
    /// The last hint, while its reason is on screen.
    @State var step: HintStep? = nil

    init(puzzle: PatternsPuzzle, width: Double, height: Double, model: PlayModel, onSolved: @escaping (Int, String) -> Void) {
        self.puzzle = puzzle
        self.width = width
        self.height = height
        self.model = model
        self.onSolved = onSolved
        var empty = [Int]()
        for _ in 0..<(puzzle.size * puzzle.size) { empty.append(0) }
        let saved = model.saved
        if saved.values.count == puzzle.size * puzzle.size {
            self._cells = State(initialValue: saved.values)
            self._hints = State(initialValue: saved.hints)
        } else {
            self._cells = State(initialValue: empty)
        }
    }

    var clueWidth: Double { return width * 0.24 }
    /// The clues grow along with a board that is wider than on a phone.
    var clueFont: Double { return 13.0 * max(1.0, width / 460.0) }
    var clueLine: Double { return clueFont + 2.0 }
    var clueHeight: Double { return Double(maxColumnClues) * clueLine + 8.0 }
    var maxColumnClues: Int {
        var most = 1
        for clue in puzzle.colClues { most = max(most, clue.count) }
        return most
    }

    var cellSize: Double {
        let n = Double(puzzle.size)
        let fromWidth = (width - clueWidth - (n - 1.0) * 3.0) / n
        let fromHeight = (height - clueHeight - 128.0 - (n - 1.0) * 3.0) / n
        return max(14.0, min(fromWidth, fromHeight))
    }

    var body: some View {
        VStack(spacing: 14.0) {
            VStack(spacing: 3.0) {
                HStack(alignment: .bottom, spacing: 3.0) {
                    Spacer().frame(width: clueWidth, height: clueHeight)
                    ForEach(0..<puzzle.size, id: \.self) { col in
                        VStack(spacing: 0.0) {
                            ForEach(clueText(puzzle.colClues[col]), id: \.self) { item in
                                Text(item)
                                    .font(PibblesStyle.text(clueFont, .semibold))
                                    .frame(height: clueLine)
                            }
                        }
                        .foregroundStyle(PatternsRules.colMatches(puzzle, cells: cells, col: col) ? PibblesStyle.muted.opacity(0.5) : PibblesStyle.ink)
                        .frame(width: cellSize, height: clueHeight, alignment: .bottom)
                    }
                }
                ForEach(0..<puzzle.size, id: \.self) { row in
                    HStack(spacing: 3.0) {
                        Text(clueText(puzzle.rowClues[row]).joined(separator: " "))
                            .font(PibblesStyle.text(clueFont, .semibold))
                            .foregroundStyle(PatternsRules.rowMatches(puzzle, cells: cells, row: row) ? PibblesStyle.muted.opacity(0.5) : PibblesStyle.ink)
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                            .frame(width: clueWidth - 6.0, height: cellSize, alignment: .trailing)
                            .padding(.trailing, 6.0)
                        ForEach(0..<puzzle.size, id: \.self) { col in
                            square(row * puzzle.size + col)
                        }
                    }
                }
            }
            .frame(width: width)
            HStack(spacing: 10.0) {
                modeButton(title: T.s("Fill", "Kleuren"), active: !markMode) { markMode = false }
                modeButton(title: T.s("× Empty", "× Leeg"), active: markMode) { markMode = true }
            }
            BoardControls(hints: hints, canUndo: !history.isEmpty && !reported, step: step, onHint: { hint() }, onUndo: { undo() }, onClear: {
                var empty = [Int]()
                for _ in 0..<(puzzle.size * puzzle.size) { empty.append(0) }
                if reported || cells == empty { return }
                remember()
                cells = empty
                step = nil
                persist()
            }, onDismiss: { step = nil })
        }
    }

    func clueText(_ clue: [Int]) -> [String] {
        if clue.isEmpty { return ["0"] }
        var result = [String]()
        for value in clue { result.append("\(value)") }
        return result
    }

    func modeButton(title: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(PibblesStyle.text(15.0, .semibold))
                .foregroundStyle(active ? Color.white : PibblesStyle.ink)
                .padding(.horizontal, 18.0)
                .padding(.vertical, 9.0)
                .background(active ? PibblesStyle.purple : PibblesStyle.surface)
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    func square(_ index: Int) -> some View {
        let value = cells[index]
        let hinted = step?.cells.contains(index) ?? false
        let reason = step?.because.contains(index) ?? false
        return ZStack {
            RoundedRectangle(cornerRadius: cellSize * 0.16)
                .fill(value == 1 ? PibblesStyle.purple : (reason ? PibblesStyle.mustard.opacity(0.28) : PibblesStyle.cell))
                .overlay(RoundedRectangle(cornerRadius: cellSize * 0.16).stroke(hinted ? PibblesStyle.mustard : (value == 1 ? Color.clear : PibblesStyle.line), lineWidth: hinted ? 3.0 : 1.0))
            if value == 2 {
                Text("×")
                    .font(PibblesStyle.text(cellSize * 0.5))
                    .foregroundStyle(PibblesStyle.muted)
            }
        }
        .frame(width: cellSize, height: cellSize)
        .onTapGesture {
            if reported { return }
            let wanted = markMode ? 2 : 1
            remember()
            step = nil
            var copy = cells
            copy[index] = value == wanted ? 0 : wanted
            cells = copy
            check()
        }
    }

    /// The next line that can be reasoned out, filled in, with the reason under the board.
    func hint() {
        if reported { return }
        guard let found = PatternsReasoner.next(puzzle, cells: cells) else { return }
        remember()
        var copy = cells
        var k = 0
        while k < found.cells.count {
            copy[found.cells[k]] = found.values[k]
            k += 1
        }
        cells = copy
        step = found
        hints += 1
        check()
    }

    func remember() {
        var copy = history
        copy.append(cells)
        if copy.count > 200 { copy.removeFirst() }
        history = copy
    }

    func undo() {
        if reported || history.isEmpty { return }
        var copy = history
        cells = copy.removeLast()
        history = copy
        step = nil
        persist()
    }

    func persist() {
        model.save(hints: hints, values: cells, lists: [[Int]]())
    }

    func check() {
        persist()
        if !reported && PatternsRules.isSolved(puzzle, cells: cells) {
            reported = true
            var answer = [Int]()
            for value in cells { answer.append(value == 1 ? 1 : 0) }
            onSolved(hints, Answer.list(answer))
        }
    }
}
