import Foundation
import SwiftUI

enum GameMode: String, CaseIterable, Identifiable {
    case classic
    case blitz
    case zen

    var id: String { rawValue }

    var title: String {
        switch self {
        case .classic: return "Classic"
        case .blitz: return "Blitz"
        case .zen: return "Zen"
        }
    }

    var tagline: String {
        switch self {
        case .classic: return "Keep the meter alive"
        case .blitz: return "75 seconds. Score attack."
        case .zen: return "No clock. Endless calm."
        }
    }

    var symbolName: String {
        switch self {
        case .classic: return "hourglass"
        case .blitz: return "bolt.fill"
        case .zen: return "leaf.fill"
        }
    }
}

/// Persistent stats & settings backed by UserDefaults.
final class ScoreStore: ObservableObject {

    static let shared = ScoreStore()

    @Published private(set) var bestClassic: Int
    @Published private(set) var bestBlitz: Int
    @Published private(set) var bestZen: Int
    @Published private(set) var totalPops: Int
    @Published private(set) var gamesPlayed: Int
    @Published private(set) var tutorialSeen: Bool
    @Published var soundOn: Bool

    private let d = UserDefaults.standard

    private init() {
        bestClassic = d.integer(forKey: "rollpop.best.classic")
        bestBlitz = d.integer(forKey: "rollpop.best.blitz")
        bestZen = d.integer(forKey: "rollpop.best.zen")
        totalPops = d.integer(forKey: "rollpop.pops")
        gamesPlayed = d.integer(forKey: "rollpop.games")
        tutorialSeen = d.bool(forKey: "rollpop.tutorial.seen")
        soundOn = d.object(forKey: "rollpop.sound") as? Bool ?? true
    }

    func best(for mode: GameMode) -> Int {
        switch mode {
        case .classic: return bestClassic
        case .blitz: return bestBlitz
        case .zen: return bestZen
        }
    }

    private func setBest(_ value: Int, for mode: GameMode) {
        switch mode {
        case .classic: bestClassic = value; d.set(value, forKey: "rollpop.best.classic")
        case .blitz: bestBlitz = value; d.set(value, forKey: "rollpop.best.blitz")
        case .zen: bestZen = value; d.set(value, forKey: "rollpop.best.zen")
        }
    }

    /// Record a finished run. Returns true when it was a new personal best.
    @discardableResult
    func submit(score: Int, pops: Int, mode: GameMode) -> Bool {
        totalPops += pops
        d.set(totalPops, forKey: "rollpop.pops")
        let isRecord = score > best(for: mode) && score > 0
        if isRecord { setBest(score, for: mode) }
        objectWillChange.send()
        return isRecord
    }

    func markPlayed() {
        gamesPlayed += 1
        d.set(gamesPlayed, forKey: "rollpop.games")
    }

    func markTutorialSeen() {
        tutorialSeen = true
        d.set(true, forKey: "rollpop.tutorial.seen")
    }

    // MARK: Level (lifetime progression)

    static let popsPerLevel = 250

    var level: Int { 1 + totalPops / Self.popsPerLevel }

    var levelProgress: Double {
        Double(totalPops % Self.popsPerLevel) / Double(Self.popsPerLevel)
    }
}
