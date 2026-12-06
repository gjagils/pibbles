import SwiftUI
import PibblesCore

/// The loaded puzzle of one day, whatever its kind.
struct LoadedPuzzle {
    var blocks: Puzzle? = nil
    var logic: LogicPuzzle? = nil
    var patterns: PatternsPuzzle? = nil
    var numbers: NumbersPuzzle? = nil
    var sums: SumsPuzzle? = nil
    var stars: StarsPuzzle? = nil
    var links: LinksPuzzle? = nil
}

/// Loads the puzzle off the main thread and runs the clock. A class, so the work does
/// not depend on SwiftUI restarting a `.task` (on Android a `.task` that loaded the
/// puzzle never delivered it, 22 November).
@Observable
final class PlayModel {
    let kind: PuzzleKind
    let day: Int
    var loaded: LoadedPuzzle? = nil
    var startedAt = Date()
    var now = Date()
    var finished = false
    var started = false
    /// The rules sheet is open: the clock waits.
    var rulesOpen = false
    /// The game as saved when the screen opened (board and time so far).
    var saved = SavedGame()
    /// Time played before the current stretch, and when the current stretch began.
    var accumulatedMilliseconds = 0
    var resumedAt: Date? = nil

    init(kind: PuzzleKind, day: Int) {
        self.kind = kind
        self.day = day
    }

    /// Called when the screen appears; SwiftUI creates many PlayView values (one per
    /// link), so nothing may start in `init`.
    func start() {
        if started { return }
        started = true
        let model = self
        Task {
            await model.load()
        }
        Task {
            await model.tick()
        }
    }

    func load() async {
        let kindValue = kind
        let dayValue = day
        #if SKIP
        let result = kotlinx.coroutines.withContext(kotlinx.coroutines.Dispatchers.Default) {
            PlayView.make(kind: kindValue, day: dayValue)
        }
        #else
        let result = await Task.detached {
            return PlayView.make(kind: kindValue, day: dayValue)
        }.value
        #endif
        saved = SavedGame.load(kind: kindValue, day: dayValue)
        accumulatedMilliseconds = saved.elapsedMilliseconds
        loaded = result
        now = Date()
        if !rulesOpen { resume() }
    }

    /// Time played, including the stretch that is running now.
    func elapsedMilliseconds(at moment: Date) -> Int {
        var total = accumulatedMilliseconds
        if let resumedAt {
            total += max(0, Int(moment.timeIntervalSince(resumedAt) * 1000.0))
        }
        return total
    }

    /// Starts or continues the clock, once the puzzle is there and the rules are closed.
    func resume() {
        if resumedAt != nil || loaded == nil || finished || rulesOpen { return }
        resumedAt = Date()
        now = Date()
    }

    /// Stops the clock and keeps the time with the saved game.
    func pause() {
        if finished { return }
        accumulatedMilliseconds = elapsedMilliseconds(at: Date())
        resumedAt = nil
        saved.elapsedMilliseconds = accumulatedMilliseconds
        if loaded != nil { saved.save(kind: kind, day: day) }
    }

    /// The board changed: keep it, so the puzzle can be continued later.
    func save(hints: Int, values: [Int], lists: [[Int]]) {
        if finished { return }
        saved.hints = hints
        saved.values = values
        saved.lists = lists
        saved.elapsedMilliseconds = elapsedMilliseconds(at: Date())
        saved.save(kind: kind, day: day)
    }

    /// Solved: the clock stops for good and the saved game goes.
    func finish() -> Int {
        let total = elapsedMilliseconds(at: Date())
        accumulatedMilliseconds = total
        resumedAt = nil
        finished = true
        SavedGame.clear(kind: kind, day: day)
        return total
    }

    func tick() async {
        while !finished {
            try? await Task.sleep(nanoseconds: 500_000_000)
            if !finished && resumedAt != nil { now = Date() }
        }
    }
}

/// Plays one puzzle of one day: clock, board, hints and the result. The first solve of a
/// day is final (ProgressBook); playing it again afterwards does not change the result.
struct PlayView: View {
    /// The puzzle this screen was opened for. The model keeps the one being played: SwiftUI
    /// may hand this view a new `kind` when the link that opened it changes (the home card
    /// moves on to the next puzzle after a solve), and "Next" swaps the model for the next
    /// puzzle, so everything below reads `model.kind`.
    let kind: PuzzleKind
    let day: Int
    @State var store = GameStore.shared
    @State var model: PlayModel
    @State var finishedMilliseconds: Int? = nil
    @State var finishedHints = 0
    @State var firstSolve = false
    @State var showRules = false
    /// The solved screen over the board; closed with "View board", reopened from the bar.
    @State var showSolved = true
    @Environment(\.scenePhase) var scenePhase

    init(kind: PuzzleKind, day: Int) {
        self.kind = kind
        self.day = day
        self._model = State(initialValue: PlayModel(kind: kind, day: day))
    }

    var body: some View {
        GeometryReader { geometry in
            // No ScrollView: the whole puzzle fits one screen, and a scroll view would steal
            // the drags of Blocks and Links. The board takes the room left under the header.
            let width = min(geometry.size.width - 32.0, 460.0)
            let boardHeight = geometry.size.height - 24.0 - 56.0 - 12.0
            VStack(spacing: 12.0) {
                header
                if let loaded = model.loaded {
                    ZStack(alignment: .bottom) {
                        board(loaded, width: width, height: boardHeight)
                        if let result = finishedMilliseconds {
                            if showSolved {
                                SolvedView(kind: model.kind, day: model.day, milliseconds: result, hints: finishedHints, firstSolve: firstSolve, onClose: { showSolved = false }, onNext: { next in play(next) })
                            } else {
                                solvedBar(milliseconds: result)
                            }
                        }
                    }
                } else {
                    Spacer()
                    ProgressView()
                    Text(T.s("Setting out today's puzzle…", "De puzzel wordt klaargezet…"))
                        .font(PibblesStyle.text(14.0))
                        .foregroundStyle(PibblesStyle.muted)
                }
                Spacer(minLength: 0.0)
            }
            .padding(.horizontal, 16.0)
            .padding(.vertical, 12.0)
            .frame(width: geometry.size.width, height: geometry.size.height)
        }
        .pibblesScreen()
        .navigationTitle(KindInfo.name(model.kind))
        .onAppear { begin() }
        .onDisappear { model.pause() }
        // The app goes to the background: the clock pauses, and continues on return.
        .onChange(of: scenePhase) {
            if scenePhase == ScenePhase.active {
                model.resume()
            } else {
                model.pause()
            }
        }
        .onChange(of: showRules) {
            if showRules {
                model.pause()
                model.rulesOpen = true
            } else {
                UserDefaults.standard.set(true, forKey: "rulesSeen-" + model.kind.rawValue)
                model.rulesOpen = false
                model.resume()
            }
        }
        .sheet(isPresented: $showRules) {
            rulesSheet
        }
    }

    /// The rules show the very first time a kind of puzzle is opened, and the clock waits
    /// for them. Decided when the screen appears, not in init: SwiftUI builds this view
    /// early (as the destination of a link), long before it opens.
    func begin() {
        let firstTime = !UserDefaults.standard.bool(forKey: "rulesSeen-" + model.kind.rawValue)
        model.rulesOpen = firstTime
        showRules = firstTime
        model.start()
        model.resume()
    }

    /// "Next" on the solved screen: today's next puzzle takes the place of the solved one
    /// in this same screen. Nothing is pushed, so back leads to where the first puzzle was
    /// opened from (home) and not through the puzzles solved on the way.
    func play(_ next: PuzzleKind) {
        model.pause()
        finishedMilliseconds = nil
        finishedHints = 0
        firstSolve = false
        showSolved = true
        model = PlayModel(kind: next, day: store.today)
        begin()
    }

    var header: some View {
        HStack(spacing: 12.0) {
            KindBadge(kind: model.kind, size: 40.0)
            VStack(alignment: .leading, spacing: 0.0) {
                Text(T.weekday(model.day) + " · " + T.difficulty(model.day))
                    .font(PibblesStyle.text(16.0, .semibold))
                    .foregroundStyle(PibblesStyle.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Text(PuzzleCalendar.dateKey(day: model.day))
                    .font(PibblesStyle.text(12.0))
                    .foregroundStyle(PibblesStyle.muted)
            }
            Spacer()
            ClockLabel(model: model, finishedMilliseconds: finishedMilliseconds)
            Button(T.s("Rules", "Regels")) { showRules = true }
                .font(PibblesStyle.text(14.0, .semibold))
                .foregroundStyle(PibblesStyle.purple)
        }
    }

    /// The rules in a sheet, so they never push the board off the screen.
    var rulesSheet: some View {
        VStack(alignment: .leading, spacing: 16.0) {
            HStack(spacing: 12.0) {
                ZStack {
                    Image("brushring", bundle: .module)
                        .resizable()
                        .frame(width: 64.0, height: 64.0)
                    KindBadge(kind: model.kind, size: 40.0)
                }
                Text(KindInfo.name(model.kind))
                    .font(PibblesStyle.title(24.0))
                    .foregroundStyle(PibblesStyle.ink)
                Spacer()
            }
            ForEach(KindInfo.rules(model.kind), id: \.self) { rule in
                Text("•  " + rule)
                    .font(PibblesStyle.text(16.0))
                    .foregroundStyle(PibblesStyle.ink)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            Spacer()
            Button(action: { showRules = false }) {
                Text(T.s("Play", "Spelen"))
                    .font(PibblesStyle.text(17.0, .semibold))
                    .foregroundStyle(Color.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14.0)
                    .background(PibblesStyle.purple)
                    .clipShape(Capsule())
            }
            .buttonStyle(.plain)
        }
        .padding(24.0)
        .background(PibblesStyle.background.ignoresSafeArea())
    }

    /// With the solved screen closed: a small bar to open it again.
    func solvedBar(milliseconds: Int) -> some View {
        Button(action: { showSolved = true }) {
            HStack(spacing: 10.0) {
                Text("✓ " + T.s("Solved", "Opgelost") + " · " + TimeText.clock(milliseconds: milliseconds))
                    .font(PibblesStyle.text(15.0, .semibold))
                    .foregroundStyle(PibblesStyle.good)
                Spacer()
                Text(T.s("Result", "Uitslag") + " ›")
                    .font(PibblesStyle.text(14.0, .semibold))
                    .foregroundStyle(PibblesStyle.purple)
            }
            .padding(14.0)
            .background(PibblesStyle.surface)
            .clipShape(RoundedRectangle(cornerRadius: 16.0))
            .shadow(color: Color.black.opacity(0.12), radius: 6.0)
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    func board(_ loaded: LoadedPuzzle, width: Double, height: Double) -> some View {
        if let puzzle = loaded.blocks {
            BlocksBoardView(puzzle: puzzle, width: width, height: height, model: model, onSolved: { hints, answer in solved(hints: hints, answer: answer) })
        } else if let puzzle = loaded.logic {
            LogicBoardView(puzzle: puzzle, width: width, height: height, model: model, onSolved: { hints, answer in solved(hints: hints, answer: answer) })
        } else if let puzzle = loaded.patterns {
            PatternsBoardView(puzzle: puzzle, width: width, height: height, model: model, onSolved: { hints, answer in solved(hints: hints, answer: answer) })
        } else if let puzzle = loaded.numbers {
            NumbersBoardView(puzzle: puzzle, width: width, height: height, model: model, onSolved: { hints, answer in solved(hints: hints, answer: answer) })
        } else if let puzzle = loaded.links {
            LinksBoardView(puzzle: puzzle, width: width, height: height, model: model, onSolved: { hints, answer in solved(hints: hints, answer: answer) })
        } else if let puzzle = loaded.stars {
            StarsBoardView(puzzle: puzzle, width: width, height: height, model: model, onSolved: { hints, answer in solved(hints: hints, answer: answer) })
        } else if let puzzle = loaded.sums {
            SumsBoardView(puzzle: puzzle, width: width, height: height, model: model, onSolved: { hints, answer in solved(hints: hints, answer: answer) })
        } else {
            Text(T.s("This puzzle is coming soon.", "Deze puzzel komt binnenkort."))
                .font(PibblesStyle.text(15.0))
                .foregroundStyle(PibblesStyle.muted)
                .frame(height: 200.0)
        }
    }


    func solved(hints: Int, answer: String) {
        if finishedMilliseconds != nil { return }
        let milliseconds = model.finish()
        finishedMilliseconds = milliseconds
        finishedHints = hints
        firstSolve = store.solved(kind: model.kind, day: model.day, milliseconds: milliseconds, hints: hints)
        if firstSolve && model.day == store.today {
            let kindValue = model.kind
            let dayValue = model.day
            Task {
                await ScoreUploader.submit(kind: kindValue, day: dayValue, milliseconds: milliseconds, hints: hints, answer: answer)
            }
        }
    }

    static func make(kind: PuzzleKind, day: Int) -> LoadedPuzzle {
        var result = LoadedPuzzle()
        switch kind {
        case PuzzleKind.blocks: result.blocks = Daily.blocks(day: day)
        case PuzzleKind.logic: result.logic = Daily.logic(day: day)
        case PuzzleKind.patterns: result.patterns = Daily.patterns(day: day)
        case PuzzleKind.numbers: result.numbers = Daily.numbers(day: day)
        case PuzzleKind.stars: result.stars = Daily.stars(day: day)
        case PuzzleKind.links: result.links = Daily.links(day: day)
        case PuzzleKind.sums: result.sums = Daily.sums(day: day)
        }
        return result
    }
}

/// The running clock. Its own view, so only this label redraws twice a second and the
/// board does not (redrawing the board while the clock ticked swallowed taps, 22 November).
struct ClockLabel: View {
    let model: PlayModel
    let finishedMilliseconds: Int?

    var body: some View {
        let running = model.elapsedMilliseconds(at: model.now)
        return Text(TimeText.clock(milliseconds: finishedMilliseconds ?? running))
            .font(PibblesStyle.text(18.0, .semibold))
            .foregroundStyle(PibblesStyle.ink)
    }
}

/// Buttons under a board: start over, one step back, and a hint with its count. After a
/// hint the reason takes their place until it is tapped away (or the next move is made).
struct BoardControls: View {
    let hints: Int
    var canUndo: Bool = false
    var step: HintStep? = nil
    let onHint: () -> Void
    var onUndo: () -> Void = {}
    let onClear: () -> Void
    var onDismiss: () -> Void = {}

    var body: some View {
        if let step {
            Button(action: onDismiss) {
                HStack(spacing: 10.0) {
                    AssetIcon(name: "icon-hint", size: 22.0, color: PibblesStyle.mustard)
                    Text(T.s(step.english, step.dutch))
                        .font(PibblesStyle.text(13.0))
                        .foregroundStyle(PibblesStyle.ink)
                        .multilineTextAlignment(.leading)
                        .lineLimit(4)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Text("OK")
                        .font(PibblesStyle.text(14.0, .semibold))
                        .foregroundStyle(PibblesStyle.purple)
                }
                .padding(.horizontal, 14.0)
                .frame(minHeight: 54.0)
                .background(PibblesStyle.surface)
                .clipShape(RoundedRectangle(cornerRadius: 16.0))
            }
            .buttonStyle(.plain)
        } else {
            HStack(spacing: 12.0) {
                labelled("icon-restart", T.s("Reset", "Opnieuw"), PibblesStyle.ink, onClear)
                labelled("icon-undo", T.s("Undo", "Stap terug"), canUndo ? PibblesStyle.ink : PibblesStyle.muted.opacity(0.5), onUndo)
                Button(action: onHint) {
                    HStack(spacing: 8.0) {
                        AssetIcon(name: "icon-hint", size: 24.0, color: PibblesStyle.mustard)
                        Text(hints == 0 ? T.s("Hint", "Hint") : "Hint · \(hints)")
                            .font(PibblesStyle.text(15.0, .semibold))
                            .foregroundStyle(PibblesStyle.ink)
                    }
                    .padding(.horizontal, 16.0)
                    .frame(height: 54.0)
                    .background(PibblesStyle.surface)
                    .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
    }

    func labelled(_ icon: String, _ title: String, _ color: Color, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 2.0) {
                if icon == "icon-undo" {
                    UndoArrow()
                        .stroke(color, style: StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round))
                        .frame(width: 22.0, height: 22.0)
                } else {
                    AssetIcon(name: icon, size: 22.0, color: color)
                }
                Text(title)
                    .font(PibblesStyle.text(11.0, .semibold))
                    .foregroundStyle(color)
                    .lineLimit(1)
            }
            .frame(width: 84.0, height: 54.0)
            .background(PibblesStyle.surface)
            .clipShape(RoundedRectangle(cornerRadius: 16.0))
        }
        .buttonStyle(.plain)
    }
}

/// A drawn "one step back" arrow: an arc that turns back to the left, with an arrowhead.
struct UndoArrow: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let w = rect.width
        let h = rect.height
        path.move(to: CGPoint(x: rect.minX + w * 0.42, y: rect.minY + h * 0.12))
        path.addLine(to: CGPoint(x: rect.minX + w * 0.12, y: rect.minY + h * 0.36))
        path.addLine(to: CGPoint(x: rect.minX + w * 0.42, y: rect.minY + h * 0.6))
        path.move(to: CGPoint(x: rect.minX + w * 0.12, y: rect.minY + h * 0.36))
        path.addLine(to: CGPoint(x: rect.minX + w * 0.6, y: rect.minY + h * 0.36))
        path.addQuadCurve(to: CGPoint(x: rect.minX + w * 0.6, y: rect.minY + h * 0.88),
                          control: CGPoint(x: rect.minX + w * 1.0, y: rect.minY + h * 0.62))
        path.addLine(to: CGPoint(x: rect.minX + w * 0.3, y: rect.minY + h * 0.88))
        return path
    }
}
