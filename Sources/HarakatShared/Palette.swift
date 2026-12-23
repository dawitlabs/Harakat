import SwiftUI
import UIKit

public extension Color {
    nonisolated static let ground = adaptive(light: 0xF2F2F2, dark: 0x0C0C0C)
    nonisolated static let ink = adaptive(light: 0x111111, dark: 0xF2F2F2)
    nonisolated static let night = adaptive(light: 0x111111, dark: 0x000000)
    nonisolated static let surface = adaptive(light: 0xFFFFFF, dark: 0x202020)

    /// The vowel mark, and the colour that floods the screen. Large shapes only.
    nonisolated static let mark = adaptive(light: 0xF5410F, dark: 0xFF4A1C)
    nonisolated static let inkOnMark = adaptive(light: 0x111111, dark: 0x111111)

    /// The same colour at a strength that small text and thin marks can use.
    nonisolated static let harakatAccent = adaptive(light: 0xC9330A, dark: 0xFF7A55)

    private nonisolated static func adaptive(light: UInt32, dark: UInt32) -> Color {
        Color(uiColor: UIColor { traits in
            let hex = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(
                red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                blue: CGFloat(hex & 0xFF) / 255, alpha: 1
            )
        })
    }
}
