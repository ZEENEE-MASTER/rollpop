import SwiftUI
import SpriteKit

/// Session state bridging the SpriteKit scene to SwiftUI overlays.
final class GameSession: ObservableObject {
    enum Phase { case playing, paused, over }

    @Published var phase: Phase = .playing
    @Published var score = 0
    @Published var timeLeft: Double = 60
    @Published var timeTotal: Double = 60
    @Published var timed = true
    @Published var finalScore = 0
    @Published var isRecord = false

    func reset(for mode: GameMode) {
        phase = .playing
        score = 0
        finalScore = 0
        isRecord = false
        timed = mode != .zen
        timeTotal = mode == .blitz ? 75 : 60
        timeLeft = timeTotal
    }
}

struct GameView: View {

    let mode: GameMode
    var onClose: () -> Void

    @StateObject private var session = GameSession()
    @ObservedObject private var store = ScoreStore.shared
    @State private var scene: GameScene?

    var body: some View {
        ZStack {
            GeometryReader { geo in
                ZStack {
                    if let s = scene {
                        SpriteView(scene: s, preferredFramesPerSecond: 120)
                    } else {
                        Theme.appBackground
                            .onAppear { ensureScene(size: geo.size) }
                    }
                }
            }
            .ignoresSafeArea()

            VStack(spacing: 0) {
                hud
                Spacer()
            }

            overlayLayer
                .transition(.opacity)
        }
        .animation(.easeInOut(duration: 0.25), value: session.phase)
    }

    // MARK: - Scene management

    private func ensureScene(size: CGSize) {
        guard scene == nil, size.width > 100 else { return }
        session.reset(for: mode)

        let s = GameScene(mode: mode, size: size)
        s.onStats = { score, left, total in
            session.score = score
            session.timeLeft = left
            session.timeTotal = total
            session.timed = total > 0
        }
        s.onGameOver = { score, pops in
            session.finalScore = score
            session.isRecord = store.submit(score: score, pops: pops, mode: mode)
            session.phase = .over
        }
        scene = s
    }

    private func restart() {
        SoundPlayer.shared.uiTap()
        scene = nil
    }

    private func resume() {
        SoundPlayer.shared.uiTap()
        scene?.isPaused = false
        session.phase = .playing
    }

    private func pause() {
        SoundPlayer.shared.uiTap()
        Haptics.impact(.light)
        scene?.isPaused = true
        session.phase = .paused
    }

    // MARK: - HUD

    private var hud: some View {
        HStack(spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: "sparkles")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(Theme.brandGradient)
                Text("\(session.score)")
                    .font(.system(size: 18, weight: .heavy, design: .rounded))
                    .monospacedDigit()
                    .foregroundColor(.white)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(Capsule().fill(.ultraThinMaterial))
            .overlay(Capsule().stroke(Color.white.opacity(0.09)))

            if session.timed {
                timerBar
            }

            Spacer(minLength: 0)

            Button(action: pause) {
                Image(systemName: "pause.fill")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(.white.opacity(0.85))
                    .frame(width: 38, height: 38)
                    .background(Circle().fill(.ultraThinMaterial))
                    .overlay(Circle().stroke(Color.white.opacity(0.09)))
            }
            .buttonStyle(ScaleButtonStyle(scale: 0.92))
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
    }

    private var timeFraction: Double {
        guard session.timeTotal > 0 else { return 1 }
        return min(1, max(0, session.timeLeft / session.timeTotal))
    }

    private var urgent: Bool { session.timed && timeFraction < 0.25 }

    private var timerBar: some View {
        ZStack(alignment: .leading) {
            Capsule().fill(Color.white.opacity(0.12))
            Capsule()
                .fill(LinearGradient(colors: urgent
                                        ? [Theme.swiftColor(0), Theme.swiftColor(1)]
                                        : [Theme.swiftColor(2), Theme.swiftColor(3)],
                                     startPoint: .leading, endPoint: .trailing))
                .scaleEffect(x: timeFraction == 0 ? 0.001 : timeFraction, anchor: .leading)
                .animation(.linear(duration: 0.15), value: timeFraction)
            Text("\(Int(session.timeLeft.rounded(.up)))s")
                .font(.system(size: 12, weight: .heavy, design: .rounded))
                .monospacedDigit()
                .foregroundColor(.white.opacity(0.92))
                .frame(maxWidth: .infinity)
        }
        .frame(height: 24)
        .frame(maxWidth: 150)
        .overlay(Capsule().stroke(Color.white.opacity(0.09)))
    }

    // MARK: - Overlays

    @ViewBuilder
    private var overlayLayer: some View {
        switch session.phase {
        case .paused:
            pauseOverlay
        case .over:
            gameOverOverlay
        default:
            EmptyView()
        }
    }

    private var pauseOverlay: some View {
        ZStack {
            Rectangle().fill(.ultraThinMaterial).ignoresSafeArea()
            VStack(spacing: 16) {
                Text("PAUSED")
                    .font(.system(size: 34, weight: .heavy, design: .rounded))
                    .foregroundStyle(Theme.brandGradient)
                Text(mode.title.uppercased())
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .tracking(3)
                    .foregroundColor(.white.opacity(0.5))

                bigButton("RESUME", primary: true) { resume() }
                bigButton("RESTART", primary: false) { restart() }
                bigButton("MENU", primary: false) { onClose() }
            }
            .padding(28)
            .background(RoundedRectangle(cornerRadius: 30).fill(Color(Theme.bgTop).opacity(0.85)))
            .overlay(RoundedRectangle(cornerRadius: 30).stroke(Color.white.opacity(0.1)))
            .padding(.horizontal, 40)
        }
    }

    private var gameOverOverlay: some View {
        ZStack {
            Rectangle().fill(.ultraThinMaterial).ignoresSafeArea()
            VStack(spacing: 18) {
                Text(mode == .zen ? "RUN COMPLETE" : "GAME OVER")
                    .font(.system(size: 26, weight: .heavy, design: .rounded))
                    .tracking(1)
                    .foregroundColor(.white.opacity(0.85))

                Text("\(session.finalScore)")
                    .font(.system(size: 64, weight: .heavy, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(Theme.brandGradient)

                HStack(spacing: 14) {
                    statBlock("BEST", "\(store.best(for: mode))")
                    statBlock("POPPED", "\(store.totalPops)")
                }

                if session.isRecord {
                    Text("NEW RECORD!")
                        .font(.system(size: 14, weight: .heavy, design: .rounded))
                        .tracking(2)
                        .foregroundColor(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(Capsule().fill(Theme.brandGradient))
                        .rotationEffect(.degrees(-2))
                }

                bigButton("PLAY AGAIN", primary: true) { restart() }
                bigButton("MENU", primary: false) { onClose() }
            }
            .padding(28)
            .background(RoundedRectangle(cornerRadius: 30).fill(Color(Theme.bgTop).opacity(0.88)))
            .overlay(RoundedRectangle(cornerRadius: 30).stroke(Color.white.opacity(0.1)))
            .padding(.horizontal, 40)
        }
        .onAppear {
            if session.isRecord {
                SoundPlayer.shared.fanfare()
                Haptics.success()
            }
        }
    }

    private func statBlock(_ label: String, _ value: String) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.system(size: 20, weight: .heavy, design: .rounded))
                .monospacedDigit()
                .foregroundColor(.white)
            Text(label)
                .font(.system(size: 10, weight: .bold, design: .rounded))
                .tracking(2)
                .foregroundColor(.white.opacity(0.45))
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 10)
        .background(RoundedRectangle(cornerRadius: 14).fill(Color.white.opacity(0.06)))
    }

    private func bigButton(_ title: String, primary: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 16, weight: .heavy, design: .rounded))
                .tracking(1.5)
                .foregroundColor(primary ? .white : .white.opacity(0.75))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(
                    RoundedRectangle(cornerRadius: 16)
                        .fill(primary
                                ? AnyShapeStyle(Theme.brandGradient)
                                : AnyShapeStyle(Color.white.opacity(0.08)))
                )
                .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.white.opacity(primary ? 0 : 0.12)))
        }
        .buttonStyle(ScaleButtonStyle(scale: 0.97))
    }
}
