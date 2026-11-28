import Foundation

/// One move a player can reason out, with the reason in words. Every kind of puzzle has a
/// reasoner that gives the next such move from the board as it is; the generator uses the
/// same reasoner to accept only puzzles that can be solved step by step, without guessing.
public struct HintStep: Hashable, Sendable {
    /// What the move changes. For the grid puzzles: board cells (row × size + col). Links
    /// and Blocks describe their own meaning in their reasoner.
    public let cells: [Int]
    /// The new value of each of `cells`, in the puzzle's own numbers.
    public let values: [Int]
    /// The cells the reason is about (a row, a pair, a region): the board marks them.
    public let because: [Int]
    public let english: String
    public let dutch: String
    /// How hard the step is to see: 1 direct, 2 takes a look ahead, 3 the hardest allowed.
    public let level: Int
    /// True when the move repairs something on the board that is wrong.
    public let isFix: Bool

    public init(cells: [Int], values: [Int], because: [Int], english: String, dutch: String, level: Int, isFix: Bool = false) {
        self.cells = cells
        self.values = values
        self.because = because
        self.english = english
        self.dutch = dutch
        self.level = level
        self.isFix = isFix
    }
}

/// How hard a whole puzzle is for its reasoner.
public struct PuzzleGrade: Hashable, Sendable {
    /// The hardest step needed.
    public let level: Int
    /// The number of steps in all, and how many were above level 1.
    public let steps: Int
    public let hardSteps: Int

    public init(level: Int, steps: Int, hardSteps: Int) {
        self.level = level
        self.steps = steps
        self.hardSteps = hardSteps
    }
}

/// Which rules made the puzzle of a day. Edition 1: the first generators (unique, but
/// sometimes only by trying). Edition 2, from 26 November 2026: every puzzle can be reasoned
/// out with its reasoner, and the weekday limits how hard the steps may be. Old days keep
/// their edition, so the archive and the server's week packs do not change.
public enum PuzzleEdition {
    /// Thursday 26 November 2026.
    public static let logicalFromDay = 325

    /// Edition 3, from Sunday 29 November 2026: the same reasoners, gentler limits per
    /// weekday and boards that grow at most once a week (Links twice). Each generator keeps
    /// its edition 2 tables in places 0…6 and the edition 3 ones in 7…13.
    public static let gentleFromDay = 328

    public static func of(day: Int) -> Int {
        if day >= gentleFromDay { return 3 }
        return day >= logicalFromDay ? 2 : 1
    }
}
