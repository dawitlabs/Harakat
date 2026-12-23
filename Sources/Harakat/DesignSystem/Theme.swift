import SwiftUI
import UIKit

enum Space {
    static let margin: CGFloat = 20
    static let related: CGFloat = 12
    static let section: CGFloat = 28
    static let choiceHeight: CGFloat = 52
    static let hitTarget: CGFloat = 44
    static let corner: CGFloat = 32
}

extension Color {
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

extension Animation {
    static let change = Animation.spring(duration: 0.24, bounce: 0.12)
    static let flood = Animation.spring(duration: 0.62, bounce: 0)
    static let drain = Animation.spring(duration: 0.5, bounce: 0)
    static let travel = Animation.spring(duration: 0.46, bounce: 0.28)
    static let press = Animation.spring(duration: 0.22, bounce: 0.2)
}

struct DisplayText: ViewModifier {
    @ScaledMetric private var size: CGFloat

    init(size: CGFloat) { _size = ScaledMetric(wrappedValue: size, relativeTo: .largeTitle) }

    func body(content: Content) -> some View {
        content.font(.system(size: size, weight: .semibold)).tracking(-size * 0.012)
    }
}

struct MotionAware<Value: Equatable>: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let value: Value

    func body(content: Content) -> some View {
        content.animation(reduceMotion ? nil : .change, value: value)
    }
}

extension View {
    func springs(on value: some Equatable) -> some View {
        modifier(MotionAware(value: value))
    }

    func display(_ size: CGFloat) -> some View { modifier(DisplayText(size: size)) }

    func card(_ fill: Color = .surface) -> some View {
        padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(fill, in: .rect(cornerRadius: Space.corner, style: .continuous))
            .contentShape(.rect(cornerRadius: Space.corner, style: .continuous))
    }

    func readableWidth() -> some View {
        frame(maxWidth: 620).frame(maxWidth: .infinity)
    }

    func groundedList() -> some View {
        scrollContentBackground(.hidden).background(Color.ground.ignoresSafeArea())
    }
}
