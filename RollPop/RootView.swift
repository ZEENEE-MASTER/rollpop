import SwiftUI

struct RootView: View {

    @State private var activeMode: GameMode?
    @ObservedObject private var store = ScoreStore.shared

    var body: some View {
        ZStack {
            Theme.appBackground.ignoresSafeArea()
            if let mode = activeMode {
                GameView(mode: mode,
                         onClose: { withAnimation(.easeInOut(duration: 0.3)) { activeMode = nil } })
                    .transition(.asymmetric(
                        insertion: .move(edge: .trailing).combined(with: .opacity),
                        removal: .move(edge: .trailing).combined(with: .opacity)))
            } else {
                MenuView(onStart: { mode in
                    store.markPlayed()
                    withAnimation(.easeInOut(duration: 0.3)) { activeMode = mode }
                })
                .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.3), value: activeMode)
    }
}

// MARK: - Menu

struct MenuView: View {

    @ObservedObject private var store = ScoreStore.shared
    var onStart: (GameMode) -> Void
    @State private var showHelp = false

    var body: some View {
        VStack(spacing: 18) {
            Spacer().frame(height: 24)

            VStack(spacing: 8) {
                Text("ROLLPOP!")
                    .font(.system(size: 52, weight: .heavy, design: .rounded))
                    .foregroundStyle(Theme.brandGradient)
                Text("TWIST · MATCH · POP")
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .tracking(5)
                    .foregroundColor(.white.opacity(0.5))
            }

            levelCard

            ForEach(GameMode.allCases) { mode in
                modeCard(mode)
            }

            HStack(spacing: 12) {
                circleButton(icon: "questionmark") { showHelp = true }
                circleButton(icon: store.soundOn ? "speaker.wave.2.fill" : "speaker.slash.fill") {
                    store.soundOn.toggle()
                    SoundPlayer.shared.enabled = store.soundOn
                }
                Spacer()
            }
            .padding(.top, 2)

            Spacer()

            Text("An unofficial tribute to Rollgo by Pearanha Games")
                .font(.caption2)
                .foregroundColor(.white.opacity(0.35))
        }
        .padding(.horizontal, 24)
        .sheet(isPresented: $showHelp) { HowToPlayView() }
        .onAppear {
            if !store.tutorialSeen {
                showHelp = true
                store.markTutorialSeen()
            }
        }
    }

    private var levelCard: some View {
        HStack {
            VStack(alignment: .leading, spacing: 6) {
                Text("LEVEL \(store.level)")
                    .font(.system(size: 15, weight: .heavy, design: .rounded))
                    .foregroundColor(.white)
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.white.opacity(0.10))
                        Capsule()
                            .fill(Theme.brandGradient)
                            .frame(width: max(8, geo.size.width * store.levelProgress))
                    }
                }
                .frame(height: 7)
            }
            Spacer()
            VStack(spacing: 0) {
                Text("\(store.totalPops)")
                    .font(.system(size: 17, weight: .heavy, design: .rounded))
                    .monospacedDigit()
                    .foregroundColor(.white)
                Text("POPPED")
                    .font(.system(size: 9, weight: .bold, design: .rounded))
                    .tracking(1.5)
                    .foregroundColor(.white.opacity(0.45))
            }
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 18).fill(.ultraThinMaterial))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(Color.white.opacity(0.08)))
    }

    private func modeCard(_ mode: GameMode) -> some View {
        Button {
            SoundPlayer.shared.uiTap()
            onStart(mode)
        } label: {
            HStack(spacing: 14) {
                ZStack {
                    Circle()
                        .fill(LinearGradient(colors: [accent(mode).opacity(0.9),
                                                      accent(mode).opacity(0.55)],
                                             startPoint: .topLeading, endPoint: .bottomTrailing))
                    Image(systemName: mode.symbolName)
                        .font(.system(size: 19, weight: .bold))
                        .foregroundColor(.white)
                }
                .frame(width: 46, height: 46)

                VStack(alignment: .leading, spacing: 3) {
                    Text(mode.title)
                        .font(.system(size: 20, weight: .heavy, design: .rounded))
                        .foregroundColor(.white)
                    Text(mode.tagline)
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundColor(.white.opacity(0.55))
                }

                Spacer()

                VStack(spacing: 1) {
                    Text("BEST")
                        .font(.system(size: 9, weight: .bold, design: .rounded))
                        .tracking(1.5)
                        .foregroundColor(.white.opacity(0.4))
                    Text("\(store.best(for: mode))")
                        .font(.system(size: 16, weight: .heavy, design: .rounded))
                        .monospacedDigit()
                        .foregroundColor(accent(mode))
                }
            }
            .padding(14)
            .background(RoundedRectangle(cornerRadius: 20).fill(.ultraThinMaterial))
            .overlay(RoundedRectangle(cornerRadius: 20).stroke(Color.white.opacity(0.09)))
        }
        .buttonStyle(PressableCardStyle())
    }

    private func accent(_ mode: GameMode) -> Color {
        switch mode {
        case .classic: return Theme.swiftColor(3)
        case .blitz: return Theme.swiftColor(1)
        case .zen: return Theme.swiftColor(2)
        }
    }

    private func circleButton(icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .bold))
                .foregroundColor(.white.opacity(0.85))
                .frame(width: 42, height: 42)
                .background(Circle().fill(.ultraThinMaterial))
                .overlay(Circle().stroke(Color.white.opacity(0.09)))
        }
        .buttonStyle(ScaleButtonStyle(scale: 0.92))
    }
}

// MARK: - Button styles

struct ScaleButtonStyle: ButtonStyle {
    var scale: CGFloat = 0.96
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? scale : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

struct PressableCardStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .opacity(configuration.isPressed ? 0.9 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}
