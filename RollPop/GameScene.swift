import SpriteKit
import UIKit

final class GameScene: SKScene {

    // MARK: - Configuration

    static let cols = 7
    static let rows = 8

    let mode: GameMode

    /// Bridges state to the SwiftUI HUD.
    var onStats: ((Int, Double, Double) -> Void)?
    var onGameOver: ((Int, Int) -> Void)?

    // MARK: - Scene graph

    private let bgLayer = SKNode()
    private let decorLayer = SKNode()
    private let worldLayer = SKNode()
    private let linkLayer = SKNode()
    private let boardLayer = SKNode()
    private let fxLayer = SKNode()

    // MARK: - Engine / bookkeeping

    private let engine = BoardEngine(rows: GameScene.rows, cols: GameScene.cols)
    private var nodes: [GridPos: SKNode] = [:]

    private var cell: CGFloat = 54
    private var boardCenterY: CGFloat = 0

    private var busy = true
    private var finished = false
    private var reshuffleAttemptsThisTurn = 0

    private var score = 0
    private var piecesPopped = 0
    private var timeLeft: Double = 0
    private var timeTotal: Double = 0

    private var lastClock: TimeInterval?
    private var lastEmit: TimeInterval = 0

    private var dotTexture: SKTexture?
    private var bondTexture: SKTexture?

    // MARK: - Init

    init(mode: GameMode, size: CGSize) {
        self.mode = mode
        super.init(size: size)
        switch mode {
        case .classic: timeTotal = 60
        case .blitz: timeTotal = 75
        case .zen: timeTotal = 0
        }
        timeLeft = timeTotal
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    // MARK: - Lifecycle

    override func didMove(to view: SKView) {
        anchorPoint = CGPoint(x: 0.5, y: 0.5)
        addChild(bgLayer)
        addChild(decorLayer)
        worldLayer.addChild(linkLayer)
        worldLayer.addChild(boardLayer)
        addChild(worldLayer)
        addChild(fxLayer)

        layoutMetrics()
        buildBackground()
        makeCaches(view: view)
        buildPanel()
        spawnInitialBoard(view: view)

        onStats?(score, timeLeft, timeTotal)
    }

    private func layoutMetrics() {
        let availW = size.width - 26
        let availH = size.height * 0.56
        cell = min(availW / CGFloat(Self.cols), availH / CGFloat(Self.rows), 66)
        boardCenterY = -size.height * 0.045
    }

    // MARK: - Background

    private func buildBackground() {
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 8, height: 16))
        let img = renderer.image { ctx in
            let colors = [Theme.bgTop.cgColor, Theme.bgBottom.cgColor]
            if let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                     colors: colors as CFArray, locations: [0, 1]) {
                ctx.cgContext.drawLinearGradient(grad,
                                                 start: CGPoint(x: 0, y: 16),
                                                 end: CGPoint(x: 0, y: 0),
                                                 options: [])
            }
        }
        let bg = SKSpriteNode(texture: SKTexture(cgImage: img.cgImage))
        bg.size = CGSize(width: size.width * 1.2, height: size.height * 1.2)
        bg.zPosition = -100
        bgLayer.addChild(bg)

        // Drifting bokeh dots
        for i in 0..<14 {
            let r = CGFloat.random(in: 16..<54)
            let dot = SKShapeNode(circleOfRadius: r)
            dot.fillColor = Theme.color(i % Theme.palette.count).withAlphaComponent(0.10)
            dot.strokeColor = .clear
            dot.position = CGPoint(x: CGFloat.random(in: -size.width / 2...size.width / 2),
                                   y: CGFloat.random(in: -size.height / 2...size.height / 2))
            dot.zPosition = -90
            decorLayer.addChild(dot)

            let driftX = CGFloat.random(in: -70...70)
            let driftY = CGFloat.random(in: -50...50)
            let t = TimeInterval.random(in: 9..<18)
            let drift = SKAction.sequence([
                SKAction.moveBy(x: driftX, y: driftY, duration: t).eased(.easeInEaseOut),
                SKAction.moveBy(x: -driftX, y: -driftY, duration: t).eased(.easeInEaseOut)
            ])
            let breathe = SKAction.sequence([
                SKAction.fadeAlpha(to: 0.05, duration: t * 0.5),
                SKAction.fadeAlpha(to: 0.13, duration: t * 0.5)
            ])
            dot.run(SKAction.repeatForever(drift))
            dot.run(SKAction.repeatForever(breathe))
        }
    }

    private func makeCaches(view: SKView) {
        let dot = SKShapeNode(circleOfRadius: 11)
        dot.fillColor = .white
        dot.strokeColor = .clear
        dotTexture = view.texture(from: dot)

        let capsule = SKShapeNode(rectOf: CGSize(width: 64, height: 10), cornerRadius: 5)
        capsule.fillColor = .white
        capsule.strokeColor = .clear
        bondTexture = view.texture(from: capsule)
    }

    private func buildPanel() {
        let panelW = CGFloat(Self.cols) * cell + 20
        let panelH = CGFloat(Self.rows) * cell + 20
        let panel = SKShapeNode(roundedRect: CGRect(x: -panelW / 2, y: -panelH / 2,
                                                    width: panelW, height: panelH),
                                cornerRadius: 26)
        panel.fillColor = UIColor.white.withAlphaComponent(0.045)
        panel.strokeColor = UIColor.white.withAlphaComponent(0.09)
        panel.lineWidth = 1
        panel.position = CGPoint(x: 0, y: boardCenterY)
        panel.zPosition = -5
        worldLayer.addChild(panel)
    }

    // MARK: - Coordinates

    private func positionOf(_ p: GridPos) -> CGPoint {
        CGPoint(x: (CGFloat(p.col) - CGFloat(Self.cols - 1) / 2) * cell,
                y: boardCenterY + (CGFloat(Self.rows - 1) / 2 - CGFloat(p.row)) * cell)
    }

    private func cellAt(_ point: CGPoint) -> GridPos? {
        let col = Int((point.x / cell + CGFloat(Self.cols - 1) / 2).rounded())
        let row = Int(((boardCenterY - point.y) / cell + CGFloat(Self.rows - 1) / 2).rounded())
        let p = GridPos(row: row, col: col)
        return engine.inBounds(p) ? p : nil
    }

    // MARK: - Wheel rendering

    private enum Half { case top, bottom, left, right }

    private func halfPath(_ half: Half, radius r: CGFloat) -> CGPath {
        let path = CGMutablePath()
        switch half {
        case .top: path.addArc(center: .zero, radius: r, startAngle: 0, endAngle: .pi, clockwise: false)
        case .bottom: path.addArc(center: .zero, radius: r, startAngle: .pi, endAngle: 2 * .pi, clockwise: false)
        case .right: path.addArc(center: .zero, radius: r, startAngle: -.pi / 2, endAngle: .pi / 2, clockwise: false)
        case .left: path.addArc(center: .zero, radius: r, startAngle: .pi / 2, endAngle: 3 * .pi / 2, clockwise: false)
        }
        path.closeSubpath()
        return path
    }

    private func makeWheelNode(_ wheel: Wheel, at p: GridPos) -> SKNode {
        let container = SKNode()
        container.position = positionOf(p)

        let shadow = SKShapeNode(circleOfRadius: cell * 0.47)
        shadow.fillColor = UIColor.black.withAlphaComponent(0.30)
        shadow.strokeColor = .clear
        shadow.position = CGPoint(x: 0, y: -cell * 0.05)
        shadow.zPosition = -1
        container.addChild(shadow)

        let spinner = SKNode()
        spinner.name = "spinner"

        let base = SKShapeNode(circleOfRadius: cell * 0.44)
        base.fillColor = Theme.discBase
        base.strokeColor = UIColor.white.withAlphaComponent(0.10)
        base.lineWidth = 1
        spinner.addChild(base)

        switch wheel.special {
        case .none:
            spinner.addChild(halfNode(wheel.c1, half: .top))
            spinner.addChild(halfNode(wheel.c2, half: .bottom))
        case .prism:
            spinner.addChild(prismNode())
        case .bomb:
            spinner.addChild(bombCore())
        }

        let gloss = SKShapeNode(ellipseOf: CGSize(width: cell * 0.46, height: cell * 0.24))
        gloss.fillColor = UIColor.white.withAlphaComponent(0.16)
        gloss.strokeColor = .clear
        gloss.zRotation = -0.45
        gloss.position = CGPoint(x: -cell * 0.07, y: cell * 0.17)
        gloss.zPosition = 6
        container.addChild(spinner)
        container.addChild(gloss)
        return container
    }

    private func halfNode(_ colorIndex: Int, half: Half) -> SKShapeNode {
        let n = SKShapeNode(path: halfPath(half, radius: cell * 0.365))
        n.fillColor = Theme.color(colorIndex)
        n.strokeColor = .clear
        n.zPosition = 2
        return n
    }

    private func prismNode() -> SKNode {
        let holder = SKNode()
        holder.name = "shimmer"
        let seg = 2 * .pi / CGFloat(Theme.palette.count)
        let r = cell * 0.365
        for (i, _) in Theme.palette.enumerated() {
            let path = CGMutablePath()
            path.move(to: .zero)
            path.addArc(center: .zero, radius: r,
                        startAngle: CGFloat(i) * seg - .pi / 2,
                        endAngle: CGFloat(i + 1) * seg - .pi / 2,
                        clockwise: false)
            path.closeSubpath()
            let wedge = SKShapeNode(path: path)
            wedge.fillColor = Theme.palette[i]
            wedge.strokeColor = .clear
            wedge.zPosition = 2
            holder.addChild(wedge)
        }
        holder.run(SKAction.repeatForever(SKAction.rotate(byAngle: 2 * .pi, duration: 7)))
        return holder
    }

    private func bombCore() -> SKNode {
        let group = SKNode()
        group.name = "bombcore"
        let halo = SKShapeNode(circleOfRadius: cell * 0.30)
        halo.fillColor = UIColor(red: 1, green: 0.35, blue: 0.25, alpha: 0.30)
        halo.strokeColor = .clear
        group.addChild(halo)
        let core = SKShapeNode(circleOfRadius: cell * 0.21)
        core.fillColor = UIColor(red: 1, green: 0.32, blue: 0.24, alpha: 1)
        core.strokeColor = UIColor.white.withAlphaComponent(0.85)
        core.lineWidth = 1.5
        group.addChild(core)
        let pulse = SKAction.sequence([
            SKAction.scale(to: 1.12, duration: 0.5).eased(.easeInEaseOut),
            SKAction.scale(to: 0.92, duration: 0.5).eased(.easeInEaseOut)
        ])
        group.run(SKAction.repeatForever(pulse))
        return group
    }

    // MARK: - Board setup

    private func spawnInitialBoard(view: SKView) {
        for r in 0..<Self.rows {
            for c in 0..<Self.cols {
                guard let w = engine.wheel(at: GridPos(row: r, col: c)) else { continue }
                let p = GridPos(row: r, col: c)
                let n = makeWheelNode(w, at: p)
                n.alpha = 0
                n.setScale(0.55)
                boardLayer.addChild(n)
                nodes[p] = n
                let delay = TimeInterval(r * Self.cols + c) * 0.012
                n.run(SKAction.sequence([
                    SKAction.wait(forDuration: delay),
                    SKAction.group([
                        SKAction.fadeIn(withDuration: 0.22),
                        SKAction.scale(to: 1, duration: 0.26).eased(.easeOut)
                    ])
                ]))
            }
        }
        busy = true
        run(SKAction.wait(forDuration: 0.75)) { [weak self] in
            guard let self else { return }
            self.drawLinks()
            self.busy = false
        }
    }

    // MARK: - Links layer

    private func drawLinks() {
        linkLayer.removeAllChildren()
        for (a, b) in engine.allLinks() {
            let pa = positionOf(a), pb = positionOf(b)
            let mid = CGPoint(x: (pa.x + pb.x) / 2, y: (pa.y + pb.y) / 2)
            let dx = pb.x - pa.x, dy = pb.y - pa.y
            let len = sqrt(dx * dx + dy * dy) - cell * 0.52
            guard len > 4 else { continue }
            let angle = atan2(dy, dx)
            let shared = engine.sharedColor(a, b)
            let tint = shared.map { Theme.color($0) } ?? .white
            for spec in [(scale: CGFloat(1.0), alpha: CGFloat(0.75)),
                         (scale: CGFloat(2.1), alpha: CGFloat(0.14))] {
                let s = SKSpriteNode(texture: bondTexture, color: tint,
                                     size: CGSize(width: len, height: cell * 0.10 * spec.scale))
                s.colorBlendFactor = 1
                s.position = mid
                s.zRotation = angle
                s.alpha = spec.alpha
                linkLayer.addChild(s)
            }
        }
    }

    // MARK: - Input

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard !busy, !finished, let touch = touches.first else { return }
        let loc = touch.location(in: self)
        guard let p = cellAt(loc), engine.wheel(at: p) != nil else { return }
        handleTap(at: p)
    }

    private func handleTap(at p: GridPos) {
        guard let wheel = engine.wheel(at: p) else { return }
        if wheel.special == .bomb {
            detonateFlow(at: p)
        } else {
            twistFlow(at: p, wheel: wheel)
        }
    }

    private func twistFlow(at p: GridPos, wheel: Wheel) {
        guard let node = nodes[p] else { return }
        SoundPlayer.shared.twist()
        Haptics.impact(.light)

        if wheel.isSingle || wheel.special == .prism {
            // Pure delight wiggle — orientation-free wheels just bounce.
            node.run(SKAction.sequence([
                SKAction.scale(to: 1.10, duration: 0.06),
                SKAction.scale(to: 1.0, duration: 0.10)
            ]))
            return
        }

        guard let newWheel = engine.twist(at: p) else { return }
        guard let spinner = node.childNamed("spinner") else { return }
        let delta: CGFloat = newWheel.axis == .v ? -.pi / 2 : .pi / 2
        busy = true
        spinner.run(SKAction.rotate(byAngle: delta, duration: 0.20).eased(.easeOut))
        node.run(SKAction.sequence([
            SKAction.scale(to: CGSize(width: 1.07, height: 0.93), duration: 0.07),
            SKAction.scale(to: 1, duration: 0.12)
        ]))
        run(SKAction.wait(forDuration: 0.23)) { [weak self] in
            guard let self else { return }
            spinner.zRotation = spinner.zRotation.truncatingRemainder(dividingBy: 2 * .pi)
            self.resolveBoard(cascade: 1)
        }
    }

    private func detonateFlow(at p: GridPos) {
        guard nodes[p] != nil else { return }
        SoundPlayer.shared.bomb()
        Haptics.impact(.heavy)
        busy = true

        let cells = engine.blastArea(around: p)
        engine.removeCells(cells)
        piecesPopped += cells.count
        let gained = cells.count * 12
        score += gained
        if mode == .classic { addTime(Double(cells.count) * 0.6) }
        emitStats()

        shockwave(at: positionOf(p))
        flashScreen()
        shake(strength: 7)
        floatingLabel("+\(gained)", color: .white, at: positionOf(p), big: true)
        for q in cells {
            popBurst(at: positionOf(q), colorIndex: Int.random(in: 0..<Theme.palette.count))
            nodes[q]?.removeFromParent()
            nodes[q] = nil
        }

        run(SKAction.wait(forDuration: 0.30)) { [weak self] in
            self?.refill(cascade: 2)
        }
    }

    // MARK: - Resolution loop

    private func resolveBoard(cascade: Int) {
        let pops = engine.groups(minSize: 3)
        guard !pops.isEmpty else {
            drawLinks()
            settleComplete()
            return
        }
        executePops(groups: pops, cascade: cascade)
    }

    private func executePops(groups: [[GridPos]], cascade: Int) {
        busy = true
        var gained = 0
        var pieceCount = 0
        var biggest = 0
        var dominantAny = 0
        let cascadeMul = 1.0 + 0.5 * Double(max(0, cascade - 1))

        for group in groups {
            let size = group.count
            biggest = max(biggest, size)
            let sizeMul: Double = size >= 5 ? 2.0 : size == 4 ? 1.3 : 1.0
            let pts = Int((14 * Double(size) * cascadeMul * sizeMul).rounded())
            gained += pts
            pieceCount += size

            let dom = engine.dominantColor(in: group)
            dominantAny = dom
            var cx: CGFloat = 0, cy: CGFloat = 0
            for p in group {
                let pos = positionOf(p)
                cx += pos.x; cy += pos.y
            }
            let centroid = CGPoint(x: cx / CGFloat(size), y: cy / CGFloat(size))
            floatingLabel("+\(pts)", color: Theme.color(dom), at: centroid, big: size >= 4)

            for p in group {
                popBurst(at: positionOf(p), colorIndex: dom)
                nodes[p]?.removeFromParent()
                nodes[p] = nil
            }
            engine.removeCells(group)
        }

        score += gained
        piecesPopped += pieceCount
        if mode == .classic {
            addTime(Double(pieceCount) * 0.9 + (biggest >= 5 ? 1.5 : 0))
        }
        emitStats()

        SoundPlayer.shared.pop(cascadeLevel: cascade, big: biggest >= 5)
        Haptics.impact(cascade >= 3 ? .heavy : .medium)
        if cascade >= 2 {
            comboCallout(level: cascade)
        } else if biggest >= 5 {
            callout("MEGA POP!", color: Theme.color(dominantAny))
        }
        shake(strength: min(CGFloat(cascade), 5))

        run(SKAction.wait(forDuration: 0.17)) { [weak self] in
            self?.refill(cascade: cascade + 1)
        }
    }

    private func refill(cascade: Int) {
        let moves = engine.gravityRefill()
        var maxDelay: TimeInterval = 0.1

        for m in moves {
            if let from = m.from {
                guard let n = nodes[from] else { continue }
                nodes[from] = nil
                nodes[m.to] = n
                let dist = CGFloat(from.row - m.to.row)
                let dur = 0.10 + 0.04 * dist
                n.run(SKAction.move(to: positionOf(m.to), duration: dur).eased(.easeIn))
                n.run(SKAction.sequence([
                    SKAction.wait(forDuration: dur),
                    SKAction.scale(to: CGSize(width: 1.05, height: 0.95), duration: 0.05),
                    SKAction.scale(to: 1, duration: 0.08)
                ]))
                maxDelay = max(maxDelay, dur)
            } else {
                let dest = positionOf(m.to)
                let n = makeWheelNode(m.wheel, at: m.to)
                let startY = dest.y + cell * CGFloat(Self.rows + 1)
                n.position.y = startY
                boardLayer.addChild(n)
                nodes[m.to] = n
                let dur = 0.22 + 0.028 * CGFloat(Self.rows + 1)
                n.run(SKAction.move(to: dest, duration: dur).eased(.easeIn))
                n.run(SKAction.sequence([
                    SKAction.wait(forDuration: dur),
                    SKAction.scale(to: CGSize(width: 1.06, height: 0.94), duration: 0.06),
                    SKAction.scale(to: 1, duration: 0.09)
                ]))
                maxDelay = max(maxDelay, dur)
            }
        }

        run(SKAction.wait(forDuration: maxDelay + 0.08)) { [weak self] in
            self?.resolveBoard(cascade: cascade)
        }
    }

    private func settleComplete() {
        reshuffleAttemptsThisTurn = 0
        if !engine.hasPossibleMove() {
            reshuffleFlow()
            return
        }
        busy = false
    }

    private func reshuffleFlow() {
        reshuffleAttemptsThisTurn += 1
        if reshuffleAttemptsThisTurn > 2 {
            callout("NO MOVES!", color: .white)
            busy = false
            return
        }
        callout("RESHUFFLE!", color: .white)
        SoundPlayer.shared.reshuffle()
        engine.reshuffle()
        for (_, n) in nodes {
            n.run(SKAction.sequence([
                SKAction.group([SKAction.fadeOut(withDuration: 0.18),
                                SKAction.scale(to: 0.6, duration: 0.18)]),
                SKAction.removeFromParent()
            ]))
        }
        nodes.removeAll()
        run(SKAction.wait(forDuration: 0.22)) { [weak self] in
            guard let self else { return }
            for r in 0..<Self.rows {
                for c in 0..<Self.cols {
                    let p = GridPos(row: r, col: c)
                    guard let w = self.engine.wheel(at: p) else { continue }
                    let n = self.makeWheelNode(w, at: p)
                    n.alpha = 0
                    n.setScale(0.55)
                    self.boardLayer.addChild(n)
                    self.nodes[p] = n
                    n.run(SKAction.sequence([
                        SKAction.wait(forDuration: TimeInterval((r + c % 3)) * 0.02),
                        SKAction.group([SKAction.fadeIn(withDuration: 0.2),
                                        SKAction.scale(to: 1, duration: 0.24).eased(.easeOut)])
                    ]))
                }
            }
            self.run(SKAction.wait(forDuration: 0.45)) { [weak self] in
                self?.drawLinks()
                self?.busy = false
                if let self, !self.engine.hasPossibleMove() {
                    self.settleComplete()
                }
            }
        }
    }

    // MARK: - Timer / game over

    override func update(_ currentTime: TimeInterval) {
        guard !finished, mode != .zen else { return }
        var dt: TimeInterval = 0
        if let last = lastClock { dt = currentTime - last }
        lastClock = currentTime
        guard dt > 0, dt < 0.5 else { return }
        timeLeft -= dt
        if timeLeft <= 0 {
            timeLeft = 0
            emitStats()
            triggerGameOver()
            return
        }
        if currentTime - lastEmit > 0.12 {
            lastEmit = currentTime
            emitStats()
        }
    }

    private func addTime(_ seconds: Double) {
        let cap = max(timeTotal, 75)
        timeLeft = min(timeLeft + seconds, cap)
    }

    private func emitStats() {
        onStats?(score, timeLeft, timeTotal)
    }

    private func triggerGameOver() {
        finished = true
        busy = true
        SoundPlayer.shared.gameOver()
        Haptics.error()

        let dim = SKShapeNode(rectOf: CGSize(width: size.width * 1.2, height: size.height * 1.2))
        dim.fillColor = .black
        dim.strokeColor = .clear
        dim.alpha = 0
        dim.zPosition = 60
        fxLayer.addChild(dim)
        dim.run(SKAction.fadeAlpha(to: 0.45, duration: 0.4))

        callout(mode == .blitz ? "TIME'S UP!" : "OUT OF TIME!", color: Theme.color(0))
        run(SKAction.wait(forDuration: 1.0)) { [weak self] in
            guard let self else { return }
            self.onGameOver?(self.score, self.piecesPopped)
        }
    }

    // MARK: - FX

    private func popBurst(at pos: CGPoint, colorIndex: Int) {
        guard let dotTexture else { return }
        let e = SKEmitterNode()
        e.particleTexture = dotTexture
        e.particleColor = Theme.color(colorIndex)
        e.particleColorBlendFactor = 1
        e.numParticlesToEmit = 22
        e.particleLifetime = 0.5
        e.particleLifetimeRange = 0.2
        e.particleSpeed = cell * 4.5
        e.particleSpeedRange = cell * 1.5
        e.particleScale = 0.9
        e.particleScaleRange = 0.5
        e.particleScaleSpeed = -1.3
        e.particleAlpha = 1
        e.particleAlphaSpeed = -1.7
        e.particleBlendMode = .alpha
        e.position = pos
        e.zPosition = 40
        fxLayer.addChild(e)
        run(SKAction.wait(forDuration: 1.1)) { [weak e] in e?.removeFromParent() }
    }

    private func shockwave(at pos: CGPoint) {
        let ring = SKShapeNode(circleOfRadius: cell * 0.4)
        ring.strokeColor = UIColor.white.withAlphaComponent(0.9)
        ring.fillColor = .clear
        ring.lineWidth = 4
        ring.position = pos
        ring.zPosition = 41
        fxLayer.addChild(ring)
        ring.run(SKAction.sequence([
            SKAction.group([
                SKAction.scale(to: 3.2, duration: 0.38).eased(.easeOut),
                SKAction.fadeOut(withDuration: 0.38)
            ]),
            SKAction.removeFromParent()
        ]))
    }

    private func flashScreen() {
        let flash = SKShapeNode(rectOf: CGSize(width: size.width * 1.2, height: size.height * 1.2))
        flash.fillColor = .white
        flash.strokeColor = .clear
        flash.alpha = 0.16
        flash.zPosition = 59
        fxLayer.addChild(flash)
        flash.run(SKAction.sequence([
            SKAction.fadeOut(withDuration: 0.25),
            SKAction.removeFromParent()
        ]))
    }

    private func shake(strength: CGFloat) {
        let amp = strength * 2.4
        let seq = SKAction.sequence([
            SKAction.moveBy(x: amp, y: 0, duration: 0.04),
            SKAction.moveBy(x: -amp, y: -amp * 0.6, duration: 0.04),
            SKAction.moveBy(x: amp * 0.6, y: amp * 0.4, duration: 0.04),
            SKAction.moveBy(x: -amp * 0.4, y: -amp * 0.2, duration: 0.04),
            SKAction.moveBy(x: 0, y: 0, duration: 0.03)
        ])
        worldLayer.run(seq)
    }

    private func floatingLabel(_ text: String, color: UIColor, at pos: CGPoint, big: Bool) {
        let lbl = SKLabelNode(fontNamed: Theme.sceneFont())
        lbl.text = text
        lbl.fontSize = big ? 27 : 19
        lbl.fontColor = color
        lbl.verticalAlignmentMode = .center
        lbl.position = pos
        lbl.zPosition = 45
        fxLayer.addChild(lbl)
        lbl.run(SKAction.sequence([
            SKAction.group([
                SKAction.moveBy(x: 0, y: 42, duration: 0.65).eased(.easeOut),
                SKAction.sequence([
                    SKAction.wait(forDuration: 0.28),
                    SKAction.fadeOut(withDuration: 0.35)
                ])
            ]),
            SKAction.removeFromParent()
        ]))
    }

    private func comboCallout(level: Int) {
        let texts: [Int: String] = [2: "NICE!", 3: "GREAT!", 4: "AMAZING!",
                                    5: "UNREAL!", 6: "LEGENDARY!"]
        let text = texts[min(level, 6)] ?? "LEGENDARY!"
        callout(text, color: Theme.color(level % Theme.palette.count))
    }

    private func callout(_ text: String, color: UIColor) {
        let lbl = SKLabelNode(fontNamed: Theme.sceneFont())
        lbl.text = text
        lbl.fontSize = 38
        lbl.fontColor = color
        lbl.verticalAlignmentMode = .center
        let topY = boardCenterY + CGFloat(Self.rows) / 2 * cell + 44
        lbl.position = CGPoint(x: 0, y: topY)
        lbl.zPosition = 50
        lbl.setScale(0.4)
        lbl.alpha = 0
        fxLayer.addChild(lbl)
        lbl.run(SKAction.sequence([
            SKAction.group([
                SKAction.fadeIn(withDuration: 0.14),
                SKAction.scale(to: 1.1, duration: 0.18).eased(.easeOut)
            ]),
            SKAction.scale(to: 1, duration: 0.09),
            SKAction.wait(forDuration: 0.42),
            SKAction.group([
                SKAction.moveBy(x: 0, y: 26, duration: 0.3),
                SKAction.fadeOut(withDuration: 0.3)
            ]),
            SKAction.removeFromParent()
        ]))
    }
}

// MARK: - Helpers

private extension SKAction {
    func eased(_ mode: SKActionTimingMode) -> SKAction {
        timingMode = mode
        return self
    }
}
