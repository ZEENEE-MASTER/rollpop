import Foundation

/// Pure game logic: links, chain groups, gravity, specials, deadlock detection.
/// No SpriteKit dependencies so it stays fast and testable.
final class BoardEngine {

    struct FallMove {
        let from: GridPos?   // nil => freshly spawned above the board
        let to: GridPos
        let wheel: Wheel
    }

    let rows: Int
    let cols: Int
    private(set) var grid: [[Wheel?]]   // grid[row][col], row 0 = top

    init(rows: Int = 8, cols: Int = 7, paletteSize: Int = 5) {
        self.rows = rows
        self.cols = cols
        self.paletteSize = paletteSize
        grid = Array(repeating: Array(repeating: nil, count: cols), count: rows)
        reset()
    }

    private let paletteSize: Int

    // MARK: - Setup

    func reset() {
        for r in 0..<rows {
            for c in 0..<cols {
                var tries = 0
                repeat {
                    grid[r][c] = Wheel.random(paletteSize: paletteSize)
                    tries += 1
                } while createsGroup(at: GridPos(row: r, col: c), minSize: 3) && tries < 40
            }
        }
        var attempts = 0
        while !hasPossibleMove() && attempts < 60 {
            reshuffle()
            attempts += 1
        }
    }

    // MARK: - Accessors

    func wheel(at p: GridPos) -> Wheel? {
        guard inBounds(p) else { return nil }
        return grid[p.row][p.col]
    }

    private func setWheel(_ w: Wheel?, at p: GridPos) {
        guard inBounds(p) else { return }
        grid[p.row][p.col] = w
    }

    func inBounds(_ p: GridPos) -> Bool {
        p.row >= 0 && p.row < rows && p.col >= 0 && p.col < cols
    }

    func neighbor(_ p: GridPos, _ dir: Direction) -> GridPos? {
        switch dir {
        case .up:    return inBounds(GridPos(row: p.row - 1, col: p.col)) ? GridPos(row: p.row - 1, col: p.col) : nil
        case .down:  return inBounds(GridPos(row: p.row + 1, col: p.col)) ? GridPos(row: p.row + 1, col: p.col) : nil
        case .left:  return inBounds(GridPos(row: p.row, col: p.col - 1)) ? GridPos(row: p.row, col: p.col - 1) : nil
        case .right: return inBounds(GridPos(row: p.row, col: p.col + 1)) ? GridPos(row: p.row, col: p.col + 1) : nil
        }
    }

    // MARK: - Linking rules

    /// Color a wheel presents toward `to`, or nil when it faces away.
    /// -1 means wildcard (prism).
    private func facingColor(_ w: Wheel, from: GridPos, to: GridPos) -> Int? {
        if w.special == .bomb { return nil }
        if w.special == .prism { return -1 }
        if w.isSingle { return w.c1 }
        if to.row < from.row { return w.axis == .h ? w.c1 : nil }
        if to.row > from.row { return w.axis == .h ? w.c2 : nil }
        if to.col > from.col { return w.axis == .v ? w.c1 : nil }
        return w.axis == .v ? w.c2 : nil
    }

    /// True when two adjacent wheels present matching colors toward each other.
    func linkBetween(_ a: GridPos, _ b: GridPos) -> Bool {
        guard abs(a.row - b.row) + abs(a.col - b.col) == 1,
              let wa = wheel(at: a), let wb = wheel(at: b),
              wa.special != .bomb, wb.special != .bomb else { return false }
        guard let fa = facingColor(wa, from: a, to: b),
              let fb = facingColor(wb, from: b, to: a) else { return false }
        return fa < 0 || fb < 0 || fa == fb
    }

    /// Shared color of a link (nil => wildcard bond, render as white).
    func sharedColor(_ a: GridPos, _ b: GridPos) -> Int? {
        guard let wa = wheel(at: a), let wb = wheel(at: b) else { return nil }
        if wa.special == .prism || wb.special == .prism { return nil }
        if a.col == b.col { return wa.axis == .h && a.row < b.row ? wa.c2 : wa.c1 }
        return a.col < b.col ? wa.c2 : wa.c1
    }

    /// All linked pairs (each reported once).
    func allLinks() -> [(GridPos, GridPos)] {
        var out: [(GridPos, GridPos)] = []
        for r in 0..<rows {
            for c in 0..<cols {
                let p = GridPos(row: r, col: c)
                if let dn = neighbor(p, .down), linkBetween(p, dn) { out.append((p, dn)) }
                if let rt = neighbor(p, .right), linkBetween(p, rt) { out.append((p, rt)) }
            }
        }
        return out
    }

    // MARK: - Groups / pops

    /// Connected components of linked wheels with at least `minSize` members.
    func groups(minSize: Int) -> [[GridPos]] {
        var seen = Set<GridPos>()
        var result: [[GridPos]] = []
        for r in 0..<rows {
            for c in 0..<cols {
                let start = GridPos(row: r, col: c)
                guard grid[r][c] != nil, !seen.contains(start) else { continue }
                var component: [GridPos] = []
                var stack = [start]
                seen.insert(start)
                while let cur = stack.popLast() {
                    component.append(cur)
                    for dir in [Direction.up, .down, .left, .right] {
                        guard let n = neighbor(cur, dir),
                              !seen.contains(n),
                              grid[n.row][n.col] != nil,
                              linkBetween(cur, n) else { continue }
                        seen.insert(n)
                        stack.append(n)
                    }
                }
                if component.count >= minSize { result.append(component) }
            }
        }
        return result
    }

    /// Most common non-wildcard color inside a group (for FX tinting).
    func dominantColor(in group: [GridPos]) -> Int {
        var counts = [Int: Int]()
        for p in group {
            if let w = wheel(at: p), w.special == .none {
                counts[w.c1, default: 0] += 1
                counts[w.c2, default: 0] += 1
            }
        }
        return counts.max(by: { $0.value < $1.value })?.key ?? 0
    }

    private func createsGroup(at p: GridPos, minSize: Int) -> Bool {
        groups(minSize: minSize).contains { $0.contains(p) }
    }

    // MARK: - Moves

    /// Twist the wheel at `p`. Returns the updated wheel, or nil when not twistable.
    @discardableResult
    func twist(at p: GridPos) -> Wheel? {
        guard var w = wheel(at: p), w.special == .none else { return nil }
        w.axis = w.axis.flipped
        setWheel(w, at: p)
        return w
    }

    /// Cells removed by detonating the bomb at `p` (3x3 area). Does not mutate.
    func blastArea(around p: GridPos) -> [GridPos] {
        var out: [GridPos] = []
        for dr in -1...1 {
            for dc in -1...1 {
                let q = GridPos(row: p.row + dr, col: p.col + dc)
                if inBounds(q), wheel(at: q) != nil { out.append(q) }
            }
        }
        return out
    }

    func removeCells(_ cells: [GridPos]) {
        for p in cells { setWheel(nil, at: p) }
    }

    /// Compact every column downward and spawn new wheels on top.
    func gravityRefill() -> [FallMove] {
        var moves: [FallMove] = []
        var bombsOnBoard = 0, prismsOnBoard = 0
        for r in 0..<rows {
            for c in 0..<cols {
                if let w = grid[r][c] {
                    if w.special == .bomb { bombsOnBoard += 1 }
                    if w.special == .prism { prismsOnBoard += 1 }
                }
            }
        }
        for c in 0..<cols {
            var writeRow = rows - 1
            for readRow in stride(from: rows - 1, through: 0, by: -1) {
                if let w = grid[readRow][c] {
                    if writeRow != readRow {
                        grid[writeRow][c] = w
                        grid[readRow][c] = nil
                        moves.append(FallMove(from: GridPos(row: readRow, col: c),
                                              to: GridPos(row: writeRow, col: c),
                                              wheel: w))
                    }
                    writeRow -= 1
                }
            }
            for r in stride(from: writeRow, through: 0, by: -1) {
                let w = Self.spawnWheel(paletteSize: paletteSize,
                                        bombsOnBoard: &bombsOnBoard,
                                        prismsOnBoard: &prismsOnBoard)
                grid[r][c] = w
                moves.append(FallMove(from: nil, to: GridPos(row: r, col: c), wheel: w))
            }
        }
        return moves
    }

    private static func spawnWheel(paletteSize: Int,
                                   bombsOnBoard: inout Int,
                                   prismsOnBoard: inout Int) -> Wheel {
        let roll = Double.random(in: 0..<1)
        if roll < 0.02 && prismsOnBoard < 2 {
            prismsOnBoard += 1
            return Wheel(c1: 0, c2: 0, axis: .h, special: .prism)
        }
        if roll < 0.033 && bombsOnBoard < 1 {
            bombsOnBoard += 1
            return Wheel(c1: 0, c2: 0, axis: .h, special: .bomb)
        }
        return Wheel.random(paletteSize: paletteSize)
    }

    // MARK: - Deadlock handling

    /// Any bomb on board counts as an available action; otherwise some dual
    /// wheel twist must produce a pop.
    func hasPossibleMove() -> Bool {
        for r in 0..<rows {
            for c in 0..<cols {
                guard let w = grid[r][c] else { continue }
                if w.special == .bomb { return true }
                guard w.special == .none, !w.isSingle else { continue }
                var t = w
                t.axis = t.axis.flipped
                grid[r][c] = t
                let ok = !groups(minSize: 3).isEmpty
                grid[r][c] = w
                if ok { return true }
            }
        }
        return false
    }

    /// Shuffle colors/axes of all ordinary wheels until the board is live.
    func reshuffle() {
        var pool: [(Int, Int, Axis)] = []
        for r in 0..<rows {
            for c in 0..<cols {
                if let w = grid[r][c], w.special == .none {
                    pool.append((w.c1, w.c2, w.axis))
                }
            }
        }
        var attempts = 0
        repeat {
            pool.shuffle()
            var i = 0
            for r in 0..<rows {
                for c in 0..<cols {
                    guard let w = grid[r][c], w.special == .none else { continue }
                    let entry = pool[i]; i += 1
                    grid[r][c] = Wheel(c1: entry.0, c2: entry.1, axis: entry.2)
                }
            }
            attempts += 1
        } while ((!groups(minSize: 3).isEmpty || !hasPossibleMove()) && attempts < 120)
    }
}
