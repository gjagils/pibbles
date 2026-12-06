import Foundation

/// Pencil notes in Signs: per square the numbers the player still thinks possible. One
/// number per square, row by row: note `value` counts 2^(value − 1), 0 = no notes. Plain
/// sums instead of bit operators, so the Kotlin translation stays the same.
public enum NumbersNotes {
    public static func empty(size: Int) -> [Int] {
        return Array(repeating: 0, count: size * size)
    }

    public static func isEmpty(_ notes: [Int]) -> Bool {
        for note in notes {
            if note != 0 { return false }
        }
        return true
    }

    /// 2^(value − 1); 0 when `value` is not a number a square can hold.
    static func weight(_ value: Int) -> Int {
        if value < 1 || value > 20 { return 0 }
        var result = 1
        var step = 1
        while step < value {
            result *= 2
            step += 1
        }
        return result
    }

    public static func has(_ notes: [Int], cell: Int, value: Int) -> Bool {
        let weight = NumbersNotes.weight(value)
        if weight == 0 || cell < 0 || cell >= notes.count { return false }
        return (notes[cell] / weight) % 2 == 1
    }

    /// Adds the note when it is not there, removes it when it is.
    public static func toggled(_ notes: [Int], cell: Int, value: Int) -> [Int] {
        let weight = NumbersNotes.weight(value)
        if weight == 0 || cell < 0 || cell >= notes.count { return notes }
        var copy = notes
        if has(notes, cell: cell, value: value) {
            copy[cell] = notes[cell] - weight
        } else {
            copy[cell] = notes[cell] + weight
        }
        return copy
    }

    public static func cleared(_ notes: [Int], cell: Int) -> [Int] {
        if cell < 0 || cell >= notes.count { return notes }
        var copy = notes
        copy[cell] = 0
        return copy
    }

    /// After `value` went into `cell`: that square's notes go, and `value` leaves the notes
    /// of its row and column, where it can no longer stand. Erasing (0) changes nothing.
    public static func afterEntering(_ notes: [Int], size: Int, cell: Int, value: Int) -> [Int] {
        if value < 1 || size <= 0 || cell < 0 || cell >= notes.count || notes.count != size * size { return notes }
        var copy = notes
        copy[cell] = 0
        let row = cell / size
        let col = cell % size
        var k = 0
        while k < size {
            let inRow = row * size + k
            if has(copy, cell: inRow, value: value) { copy = toggled(copy, cell: inRow, value: value) }
            let inCol = k * size + col
            if has(copy, cell: inCol, value: value) { copy = toggled(copy, cell: inCol, value: value) }
            k += 1
        }
        return copy
    }
}
