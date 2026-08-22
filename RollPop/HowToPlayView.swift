import SwiftUI

struct HowToPlayView: View {

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 26) {
                    hero
                    ruleRow(title: "TWIST",
                            desc: "Tap any wheel to spin its halves a quarter turn. Aim colors at neighbors.")
                    demoTwist
                    ruleRow(title: "LINK & POP",
                            desc: "Matching halves that touch LINK up. Link 3 or more wheels and the whole chain POPS.")
                    ruleRow(title: "CASCADES",
                            desc: "New wheels drop in from above. Chain reactions in one move multiply your score — keep the meter fed!")
                    specialsSection
                    modesSection
                    legendNote
                }
                .padding(22)
            }
            .background(Theme.appBackground)
            .navigationTitle("How to Play")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("GOT IT") {
                        SoundPlayer.shared.uiTap()
                        dismiss()
                    }
                    .font(.system(size: 14, weight: .heavy, design: .rounded))
                    .foregroundStyle(Theme.brandGradient)
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    private var hero: some View {
        VStack(spacing: 10) {
            ZStack {
                MiniWheel(c1: 3, c2: 2, axis: .h, size: 64)
                    .offset(x: -34, y: 10)
                MiniWheel(c1: 3, c2: 0, axis: .h, size: 64)
                MiniWheel(c1: 4, c2: 3, axis: .v, size: 64)
                    .offset(x: 34, y: -8)
            }
            Text("Spin wheels so matching colors touch. That's it — that's the whole game.")
                .font(.system(size: 14, weight: .medium, design: .rounded))
                .foregroundColor(.white.opacity(0.7))
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
    }

    private var demoTwist: some View {
        HStack(spacing: 14) {
            MiniWheel(c1: 0, c2: 2, axis: .h, size: 46)
            Image(systemName: "arrow.right")
                .font(.system(size: 15, weight: .bold))
                .foregroundColor(.white.opacity(0.5))
            MiniWheel(c1: 0, c2: 2, axis: .v, size: 46)
            Spacer()
            Text("One tap = quarter turn")
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .foregroundColor(.white.opacity(0.55))
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 16).fill(Color.white.opacity(0.05)))
    }

    private func ruleRow(title: String, desc: String) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title)
                .font(.system(size: 15, weight: .heavy, design: .rounded))
                .tracking(2)
                .foregroundStyle(Theme.brandGradient)
            Text(desc)
                .font(.system(size: 13.5, weight: .medium, design: .rounded))
                .foregroundColor(.white.opacity(0.72))
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var specialsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            ruleRow(title: "SPECIAL WHEELS",
                    desc: "Rare wheels fall from above with powers of their own.")
            HStack(spacing: 14) {
                Circle()
                    .fill(AngularGradient(colors: Theme.palette.map(Theme.swiftColor),
                                          center: .center))
                    .frame(width: 42, height: 42)
                VStack(alignment: .leading, spacing: 2) {
                    Text("PRISM")
                        .font(.system(size: 13, weight: .heavy, design: .rounded))
                        .foregroundColor(.white)
                    Text("Wild — links with every color")
                        .font(.system(size: 11.5, weight: .medium, design: .rounded))
                        .foregroundColor(.white.opacity(0.6))
                }
                Spacer()
                ZStack {
                    Circle().fill(Theme.discBase)
                        .frame(width: 42, height: 42)
                    Circle().fill(Color(red: 1, green: 0.32, blue: 0.24))
                        .frame(width: 20, height: 20)
                    Circle().stroke(Color.white.opacity(0.85), lineWidth: 1.5)
                        .frame(width: 30, height: 30)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text("BOMB")
                        .font(.system(size: 13, weight: .heavy, design: .rounded))
                        .foregroundColor(.white)
                    Text("Tap to blast a 3x3 area")
                        .font(.system(size: 11.5, weight: .medium, design: .rounded))
                        .foregroundColor(.white.opacity(0.6))
                }
            }
            .padding(14)
            .background(RoundedRectangle(cornerRadius: 16).fill(Color.white.opacity(0.05)))
        }
    }

    private var modesSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            ruleRow(title: "MODES", desc: "")
            ForEach(GameMode.allCases) { mode in
                HStack(spacing: 10) {
                    Image(systemName: mode.symbolName)
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(.white)
                        .frame(width: 28, height: 28)
                        .background(Circle().fill(Color.white.opacity(0.08)))
                    Text(mode.title)
                        .font(.system(size: 13, weight: .heavy, design: .rounded))
                        .foregroundColor(.white)
                        .frame(width: 66, alignment: .leading)
                    Text(mode.tagline)
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundColor(.white.opacity(0.6))
                    Spacer()
                }
            }
        }
    }

    private var legendNote: some View {
        Text("Single-color wheels connect on all four sides — use them as bridges between chains.")
            .font(.system(size: 12.5, weight: .medium, design: .rounded))
            .foregroundColor(.white.opacity(0.5))
            .padding(12)
            .frame(maxWidth: .infinity)
            .background(RoundedRectangle(cornerRadius: 14).fill(Color.white.opacity(0.04)))
    }
}

// MARK: - Mini wheel preview

struct HalfShape: Shape {
    enum Side { case top, bottom, left, right }
    var side: Side

    func path(in rect: CGRect) -> Path {
        switch side {
        case .top: return Path(CGRect(x: rect.minX, y: rect.minY,
                                      width: rect.width, height: rect.height / 2))
        case .bottom: return Path(CGRect(x: rect.minX, y: rect.midY,
                                         width: rect.width, height: rect.height / 2))
        case .left: return Path(CGRect(x: rect.minX, y: rect.minY,
                                       width: rect.width / 2, height: rect.height))
        case .right: return Path(CGRect(x: rect.midX, y: rect.minY,
                                        width: rect.width / 2, height: rect.height))
        }
    }
}

/// SwiftUI replica of an in-game wheel for menus & tutorial.
struct MiniWheel: View {
    var c1: Int          // top (or right) half
    var c2: Int          // bottom (or left) half
    var axis: Axis = .h
    var special: Special = .none
    var size: CGFloat = 44

    var body: some View {
        ZStack {
            if special == .prism {
                Circle().fill(AngularGradient(colors: Theme.palette.map(Theme.swiftColor),
                                              center: .center))
            } else if special == .bomb {
                Circle().fill(Color(Theme.discBase))
                Circle()
                    .fill(Color(red: 1, green: 0.32, blue: 0.24))
                    .frame(width: size * 0.45, height: size * 0.45)
                Circle()
                    .stroke(Color.white.opacity(0.85), lineWidth: 1.5)
                    .frame(width: size * 0.68, height: size * 0.68)
            } else {
                Circle().fill(Theme.swiftColor(c2))
                Group {
                    switch axis {
                    case .h: HalfShape(side: .top)
                    case .v: HalfShape(side: .right)
                    }
                }
                .fill(Theme.swiftColor(c1))
            }
            Circle().stroke(Color.white.opacity(0.14), lineWidth: 1)
        }
        .frame(width: size, height: size)
    }
}
