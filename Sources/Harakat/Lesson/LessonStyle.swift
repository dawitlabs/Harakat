import SwiftUI
import UIKit

extension Color {
    nonisolated static let lessonGround = adaptive(light: 0xF2F2F2, dark: 0x0C0C0C)
    nonisolated static let lessonInk = adaptive(light: 0x111111, dark: 0xF2F2F2)
    nonisolated static let lessonSurface = adaptive(light: 0xFFFFFF, dark: 0x202020)
    nonisolated static let lessonMark = adaptive(light: 0xFF4A1C, dark: 0xFF4A1C)
    nonisolated static let inkOnMark = adaptive(light: 0x111111, dark: 0x111111)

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

extension Animation {
    static let flood = Animation.spring(duration: 0.62, bounce: 0)
    static let drain = Animation.spring(duration: 0.5, bounce: 0)
    static let travel = Animation.spring(duration: 0.46, bounce: 0.28)
    static let press = Animation.spring(duration: 0.22, bounce: 0.2)
}

struct LessonPressStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .contentShape(.rect)
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.95 : 1)
            .opacity(configuration.isPressed && reduceMotion ? 0.7 : 1)
            .animation(.press, value: configuration.isPressed)
    }
}

struct LessonPill: View {
    let title: String
    var isFilled = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(verbatim: title)
                .font(.title3.weight(.semibold))
                .foregroundStyle(isFilled ? Color.white : Color.inkOnMark)
                .frame(maxWidth: .infinity, minHeight: 64)
                .background(isFilled ? Color.inkOnMark : Color.white.opacity(0.35), in: .capsule)
        }
        .buttonStyle(LessonPressStyle())
    }
}
