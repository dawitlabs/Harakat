import HarakatShared
import SwiftUI

enum Space {
    static let margin: CGFloat = 20
    static let related: CGFloat = 12
    static let section: CGFloat = 28
    static let choiceHeight: CGFloat = 52
    static let hitTarget: CGFloat = 44
    static let corner: CGFloat = 32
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
