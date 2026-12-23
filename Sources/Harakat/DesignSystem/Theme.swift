import SwiftUI
import UIKit

enum Space {
    static let margin: CGFloat = 20
    static let related: CGFloat = 12
    static let section: CGFloat = 28
    static let choiceHeight: CGFloat = 52
    static let hitTarget: CGFloat = 44
}

extension Color {
    nonisolated static let harakatAccent = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0x73 / 255, green: 0xE3 / 255, blue: 0xCE / 255, alpha: 1)
            : UIColor(red: 0x00 / 255, green: 0x69 / 255, blue: 0x5F / 255, alpha: 1)
    })

    nonisolated static let onAccent = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark ? .black : .white
    })
}

extension Animation {
    static let change = Animation.spring(duration: 0.24, bounce: 0.12)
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

    func readableWidth() -> some View {
        frame(maxWidth: 620).frame(maxWidth: .infinity)
    }
}
