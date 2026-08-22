import UIKit
import SwiftUI

enum Theme {

    // MARK: Palette — vivid on dark
    static let palette: [UIColor] = [
        UIColor(red: 1.00, green: 0.36, blue: 0.47, alpha: 1),   // 0 coral
        UIColor(red: 1.00, green: 0.70, blue: 0.24, alpha: 1),   // 1 amber
        UIColor(red: 0.18, green: 0.90, blue: 0.66, alpha: 1),   // 2 mint
        UIColor(red: 0.30, green: 0.64, blue: 1.00, alpha: 1),   // 3 sky
        UIColor(red: 0.72, green: 0.38, blue: 1.00, alpha: 1)    // 4 violet
    ]

    static func color(_ i: Int) -> UIColor {
        let n = palette.count
        return palette[((i % n) + n) % n]
    }

    static func swiftColor(_ i: Int) -> Color {
        Color(color(i))
    }

    // MARK: Backgrounds / surfaces
    static let bgTop = UIColor(red: 0.043, green: 0.047, blue: 0.098, alpha: 1)
    static let bgBottom = UIColor(red: 0.118, green: 0.055, blue: 0.220, alpha: 1)
    static let discBase = UIColor(red: 0.086, green: 0.086, blue: 0.145, alpha: 1)

    static var appBackground: LinearGradient {
        LinearGradient(colors: [Color(bgTop), Color(bgBottom)],
                       startPoint: .top, endPoint: .bottom)
    }

    static let brandGradient = LinearGradient(
        colors: [Color(palette[0]), Color(palette[4])],
        startPoint: .topLeading, endPoint: .bottomTrailing)

    // MARK: Fonts
    static func sceneFont(bold: Bool = true) -> String {
        if UIFont(name: "SFProRounded-Heavy", size: 10) != nil {
            return bold ? "SFProRounded-Heavy" : "SFProRounded-Regular"
        }
        return bold ? "AvenirNext-Bold" : "AvenirNext-Regular"
    }
}
