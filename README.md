# RollPop!

A modern, juicy take on the classic **Rollgo** (Pearanha Games, 2011) — twist colored
wheels so matching colors touch, link chains of 3+, and watch everything pop in
satisfying cascades.

Built with **SwiftUI + SpriteKit**, zero external assets: every sound is synthesized
live with `AVAudioEngine`, and all visuals are procedural gradients, shapes and particles.

> Unofficial fan tribute. Rollgo was created by Pearanha Games; this project is not
> affiliated with or endorsed by them.

---

## Features

- **Twist-to-match core** — tap wheels to spin their halves a quarter turn; matching
  touching halves link into glowing bonds; links of 3+ pop.
- **Cascades & combos** — gravity refills from above; chain reactions multiply score
  (`NICE! → GREAT! → AMAZING! → UNREAL! → LEGENDARY!`).
- **Special wheels** — rainbow **Prism** wildcards and tappable **Bomb** wheels (3x3 blast).
- **Three modes** — Classic (draining meter you refill by popping), Blitz (75s score
  attack), Zen (endless, no clock).
- **Progression** — lifetime "popped" counter levels you up on the menu; per-mode best scores.
- **Juice** — particle bursts, screen shake, shockwaves, floating score labels,
  haptics, synthesized SFX (rising pentatonic cascade ladder), animated bokeh background.
- **Smart board** — deadlock detection with automatic reshuffle; boards always spawn live.

## Repository layout

```
project.yml                  XcodeGen spec (single source of truth)
RollPop/                     All Swift sources
  RollPopApp.swift           @main SwiftUI entry
  RootView.swift             Menu, mode cards, level card
  HowToPlayView.swift        Interactive tutorial sheet + MiniWheel previews
  GameView.swift             SpriteView host, HUD, pause & game-over overlays
  GameScene.swift            SpriteKit scene: rendering, input, FX, resolution loop
  BoardEngine.swift          Pure logic: links, groups, gravity, specials, reshuffle
  Wheel.swift                Model types (Wheel / Axis / Special / GridPos)
  Theme.swift                Palette & fonts
  SoundPlayer.swift          Procedural AVAudioEngine synth
  Haptics.swift              UIFeedbackGenerator wrapper
  ScoreStore.swift           UserDefaults persistence (bests, level, settings)
.github/workflows/build-ipa.yml   macOS CI -> unsigned test IPA artifact + prerelease
```

## Getting a test IPA

Every push to `main` runs GitHub Actions on a macOS runner:

1. Generates the Xcode project with [XcodeGen](https://github.com/yonaskolb/XcodeGen).
2. Archives for generic iOS device **unsigned** (`CODE_SIGNING_ALLOWED=NO`).
3. Packages `Payload/RollPop.app` into `RollPop-test.ipa`.
4. Uploads it as a workflow **artifact** and attaches it to an auto-created
   **prerelease** (tagged `test-YYYYMMDD-N`).

Because the IPA is unsigned, install it via one of:

| Tool | Notes |
|------|-------|
| [AltStore](https://altstore.io) | Free 7-day resigning with any Apple ID |
| [Sideloadly](https://sideloadly.io) | One-off resign & install from PC/Mac |
| TrollStore | Permasign on supported iOS versions |
| Your own cert | Re-sign with `codesign` / Xcode if you have a Developer account |

## Local development

```bash
brew install xcodegen     # once
xcodegen generate         # creates RollPop.xcodeproj
open RollPop.xcodeproj    # set your team in Signing, run on device/simulator
```

## Roadmap ideas

- Game Center leaderboards, daily challenge seeds, more specials (magnet, freeze),
  iPad layout, App icon + launch assets, TestFlight distribution with proper signing.
