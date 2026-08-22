import Foundation

// MARK: - Core model types

/// Split axis of a wheel.
/// `.h` = halves face UP/DOWN  (top half = c1, bottom half = c2)
/// `.v` = halves face LEFT/RIGHT (right half = c1, left half = c2)
/// The mapping is chosen so a twist is always a plain 90-degree rotation:
/// rotating `.h` clockwise by 90 degrees puts c1 on the right (`.v`).
enum Axis: Codable, Hashable {
    case h
    case v

    var flipped: Axis { self == .h ? .v : .h }
}

enum Special: Codable, Hashable {
    case none
    case prism   // wildcard: faces every direction, links with any color
    case bomb    // inert until tapped: detonates a 3x3 area
}

struct Wheel: Equatable {
    var c1: Int = 0
    var c2: Int = 0
    var axis: Axis = .h
    var special: Special = .none

    /// Single-colored wheel: links in all four directions regardless of axis.
    var isSingle: Bool { special == .none && c1 == c2 }

    static func random(paletteSize: Int) -> Wheel {
        let roll = Double.random(in: 0..<1)
        if roll < 0.015 {
            return Wheel(c1: Int.random(in: 0..<paletteSize),
                         c2: Int.random(in: 0..<paletteSize),
                         axis: Bool.random() ? .h : .v,
                         special: .prism)
        }
        if roll < 0.03 {
            return Wheel(c1: 0, c2: 0, axis: .h, special: .bomb)
        }
        let a = Int.random(in: 0..<paletteSize)
        if roll < 0.38 {
            return Wheel(c1: a, c2: a, axis: Bool.random() ? .h : .v)
        }
        var b = Int.random(in: 0..<paletteSize)
        if b == a { b = (b + 1 + Int.random(in: 0..<(paletteSize - 1))) % paletteSize }
        return Wheel(c1: a, c2: b, axis: Bool.random() ? .h : .v)
    }
}

enum Direction {
    case up, down, left, right
}

struct GridPos: Hashable {
    var row: Int
    var col: Int
}
