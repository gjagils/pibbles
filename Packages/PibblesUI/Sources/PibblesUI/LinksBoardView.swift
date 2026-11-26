import SwiftUI
import PibblesCore

/// Links: drag from a dot to draw its line; drag back over a line to shorten it.
struct LinksBoardView: View {
    let puzzle: LinksPuzzle
    let width: Double
    /// Room for the whole board view (board, extras and buttons): it must fit the screen.
    let height: Double
    /// Keeps the board and the clock, so the puzzle can be continued later.
    let model: PlayModel
    let onSolved: (Int, String) -> Void
    @State var paths: [[Int]]
    @State var colour = -1
    @State var hints = 0
    @State var reported = false
    /// Lines before each move, newest last: one step back pops the last one. A whole drag
    /// (finger down to finger up) is one move.
    @State var history = [[[Int]]]()
    /// The lines when the finger went down; empty while no drag is going on.
    @State var dragFrom = [[Int]]()
    /// The last hint, while its reason is on screen.
    @State var step: HintStep? = nil

    init(puzzle: LinksPuzzle, width: Double, height: Double, model: PlayModel, onSolved: @escaping (Int, String) -> Void) {
        self.puzzle = puzzle
        self.width = width
        self.height = height
        self.model = model
        self.onSolved = onSolved
        var empty = [[Int]]()
        for _ in puzzle.solution { empty.append([Int]()) }
        if model.saved.lists.count == puzzle.solution.count {
            self._paths = State(initialValue: model.saved.lists)
            self._hints = State(initialValue: model.saved.hints)
        } else {
            self._paths = State(initialValue: empty)
        }
    }

    var cellSize: Double {
        let n = Double(puzzle.size)
        return max(20.0, min(width / n, (height - 104.0) / n))
    }

    /// The colour whose line runs through a square, or -1.
    func owner(_ index: Int) -> Int {
        var colourIndex = 0
        while colourIndex < paths.count {
            if paths[colourIndex].contains(index) { return colourIndex }
            colourIndex += 1
        }
        return -1
    }

    var body: some View {
        let n = puzzle.size
        return VStack(spacing: 16.0) {
            VStack(spacing: 0.0) {
                ForEach(0..<n, id: \.self) { row in
                    HStack(spacing: 0.0) {
                        ForEach(0..<n, id: \.self) { col in
                            square(row * n + col)
                        }
                    }
                }
            }
            .frame(width: cellSize * Double(n), height: cellSize * Double(n))
            .background(PibblesStyle.cell)
            .clipShape(RoundedRectangle(cornerRadius: 12.0))
            .gesture(
                DragGesture(minimumDistance: 0.0)
                    .onChanged { value in moved(x: value.location.x, y: value.location.y) }
                    .onEnded { _ in
                        colour = -1
                        if !dragFrom.isEmpty && dragFrom != paths { remember(dragFrom) }
                        dragFrom = [[Int]]()
                        check()
                    }
            )
            // The reason of a hint takes the room of the instruction, so the board stays put.
            if step == nil {
                Text(T.s("Drag from a dot. Drag back over a line to shorten it.", "Sleep vanaf een stip. Sleep terug over een lijn om hem in te korten."))
                    .font(PibblesStyle.text(13.0))
                    .foregroundStyle(PibblesStyle.muted)
            }
            BoardControls(hints: hints, canUndo: !history.isEmpty && !reported, step: step, onHint: { hint() }, onUndo: { undo() }, onClear: {
                var empty = [[Int]]()
                for _ in puzzle.solution { empty.append([Int]()) }
                if reported || paths == empty { return }
                remember(paths)
                paths = empty
                step = nil
                persist()
            }, onDismiss: { step = nil })
        }
    }

    func square(_ index: Int) -> some View {
        let n = puzzle.size
        let mine = owner(index)
        let dot = puzzle.ends[index]
        // Line pieces towards the neighbours on the same path.
        var up = false
        var down = false
        var left = false
        var right = false
        if mine >= 0 {
            let path = paths[mine]
            var position = 0
            while position < path.count {
                if path[position] == index {
                    if position > 0 {
                        let other = path[position - 1]
                        if other == index - n { up = true }
                        if other == index + n { down = true }
                        if other == index - 1 { left = true }
                        if other == index + 1 { right = true }
                    }
                    if position + 1 < path.count {
                        let other = path[position + 1]
                        if other == index - n { up = true }
                        if other == index + n { down = true }
                        if other == index - 1 { left = true }
                        if other == index + 1 { right = true }
                    }
                }
                position += 1
            }
        }
        let lineColor = mine >= 0 ? PibblesStyle.pieceColor(mine) : Color.clear
        let thickness = cellSize * 0.3
        // The last hint: its new squares get a ring, the squares of its reason a tint.
        let hinted = step?.cells.contains(index) ?? false
        let reason = step?.because.contains(index) ?? false
        return ZStack {
            Rectangle()
                .fill(mine >= 0 ? PibblesStyle.pieceColor(mine).opacity(0.18) : PibblesStyle.cell)
            if reason {
                Rectangle().fill(PibblesStyle.mustard.opacity(0.4))
            }
            Rectangle().stroke(PibblesStyle.muted.opacity(0.45), lineWidth: 1.2)
            if hinted {
                Rectangle()
                    .stroke(PibblesStyle.mustard, lineWidth: 3.0)
                    .frame(width: cellSize - 4.0, height: cellSize - 4.0)
            }
            VStack(spacing: 0.0) {
                Rectangle().fill(up ? lineColor : Color.clear).frame(width: thickness, height: cellSize / 2.0)
                Rectangle().fill(down ? lineColor : Color.clear).frame(width: thickness, height: cellSize / 2.0)
            }
            HStack(spacing: 0.0) {
                Rectangle().fill(left ? lineColor : Color.clear).frame(width: cellSize / 2.0, height: thickness)
                Rectangle().fill(right ? lineColor : Color.clear).frame(width: cellSize / 2.0, height: thickness)
            }
            if mine >= 0 && dot < 0 {
                Circle().fill(lineColor).frame(width: thickness, height: thickness)
            }
            if dot >= 0 {
                Circle()
                    .fill(PibblesStyle.pieceColor(dot))
                    .frame(width: cellSize * 0.62, height: cellSize * 0.62)
            }
        }
        .frame(width: cellSize, height: cellSize)
    }

    func moved(x: Double, y: Double) {
        if reported { return }
        let n = puzzle.size
        let col = Int(x / cellSize)
        let row = Int(y / cellSize)
        if x < 0.0 || y < 0.0 || col >= n || row >= n { return }
        let cell = row * n + col
        if colour < 0 {
            guard let start = LinksRules.start(puzzle, paths: paths, at: cell) else { return }
            dragFrom = paths
            step = nil
            colour = start.colour
            paths = start.paths
            return
        }
        let next = LinksRules.extend(puzzle, paths: paths, colour: colour, to: cell)
        if next != paths { paths = next }
    }

    /// The next move that can be reasoned out (`LinksReasoner`), drawn, with the reason
    /// under the board. A line that went wrong is cut back first.
    func hint() {
        if reported { return }
        guard let found = LinksReasoner.next(puzzle, lines: paths) else { return }
        remember(paths)
        paths = LinksReasoner.apply(found, to: paths)
        step = found
        hints += 1
        check()
    }

    func remember(_ lines: [[Int]]) {
        var copy = history
        copy.append(lines)
        if copy.count > 200 { copy.removeFirst() }
        history = copy
    }

    func undo() {
        if reported || history.isEmpty { return }
        var copy = history
        paths = copy.removeLast()
        history = copy
        step = nil
        persist()
    }

    func persist() {
        model.save(hints: hints, values: [Int](), lists: paths)
    }

    func check() {
        persist()
        if !reported && LinksRules.isSolved(puzzle, paths: paths) {
            reported = true
            onSolved(hints, Answer.nested(paths))
        }
    }
}
