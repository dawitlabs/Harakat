import HarakatShared
import SwiftUI

struct PressStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .contentShape(.rect)
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.95 : 1)
            .opacity(configuration.isPressed && reduceMotion ? 0.7 : 1)
            .animation(.press, value: configuration.isPressed)
    }
}

struct PrimaryButtonStyle: ButtonStyle {
    var isOnMark = false
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.title3.weight(.semibold))
            .multilineTextAlignment(.center)
            .padding(.horizontal, 24)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, minHeight: 64)
            .foregroundStyle(isOnMark ? Color.white : .ground)
            .background(isOnMark ? Color.inkOnMark : .ink, in: .rect(cornerRadius: Space.corner, style: .continuous))
            .opacity(isEnabled ? 1 : 0.3)
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.96 : 1)
            .opacity(configuration.isPressed && reduceMotion ? 0.75 : 1)
            .animation(.press, value: configuration.isPressed)
            .contentShape(.rect)
    }
}

struct QuietButtonStyle: ButtonStyle {
    var isSelected = false
    var isOnMark = false
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .fontWeight(.medium)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, minHeight: 56)
            .foregroundStyle(ink)
            .background(fill, in: .rect(cornerRadius: 28, style: .continuous))
            .overlay {
                if contrast == .increased {
                    RoundedRectangle(cornerRadius: 28, style: .continuous).strokeBorder(ink, lineWidth: 1)
                }
            }
            .opacity(isEnabled ? 1 : 0.4)
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.96 : 1)
            .opacity(configuration.isPressed && reduceMotion ? 0.7 : 1)
            .animation(.press, value: configuration.isPressed)
            .contentShape(.rect)
    }

    private var ink: Color {
        if isOnMark { return .inkOnMark }
        return isSelected ? .ground : .ink
    }

    private var fill: Color {
        if isOnMark { return .white.opacity(0.32) }
        return isSelected ? .ink : .surface
    }
}

struct ChipButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.callout.weight(.semibold))
            .foregroundStyle(Color.ink)
            .padding(.horizontal, 16)
            .frame(minHeight: Space.hitTarget)
            .background(Color.surface, in: .capsule)
            .opacity(isEnabled ? 1 : 0.4)
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.95 : 1)
            .opacity(configuration.isPressed && reduceMotion ? 0.7 : 1)
            .animation(.press, value: configuration.isPressed)
            .contentShape(.capsule)
    }
}

struct Pill: View {
    let title: String
    var isFilled = true
    var isOnMark = false
    let action: () -> Void

    var body: some View {
        if isFilled {
            Button(title, action: action).buttonStyle(PrimaryButtonStyle(isOnMark: isOnMark))
        } else {
            Button(title, action: action).buttonStyle(QuietButtonStyle(isOnMark: isOnMark))
        }
    }
}

/// Counts drawn as strokes, the same ones that stand for a consonant.
struct TickProgress: View {
    let count: Int
    let total: Int
    var ink = Color.ink

    var body: some View {
        FlowLayout(spacing: 4) {
            ForEach(0..<total, id: \.self) { index in
                Capsule().fill(ink).opacity(index < count ? 1 : 0.18).frame(width: 4, height: 20)
            }
        }
        .accessibilityHidden(true)
    }
}

struct MarkToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View { Toggle(configuration).tint(.mark) }
}

/// Two lines, the lower one shorter. SF Symbols has no two-line menu.
struct MenuGlyph: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            Capsule().frame(width: 22, height: 2.5)
            Capsule().frame(width: 14, height: 2.5)
        }
        .frame(width: 24, height: 24)
    }
}

struct IconButton: View {
    let title: String
    let symbol: String
    let action: () -> Void

    var body: some View {
        Button(title, systemImage: symbol, action: action)
            .labelStyle(.iconOnly)
            .font(.body)
            .frame(minWidth: Space.hitTarget, minHeight: Space.hitTarget)
            .contentShape(.rect)
            .buttonStyle(.plain)
    }
}

struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    nonisolated func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        arrange(subviews, width: proposal.width ?? .infinity).size
    }

    nonisolated func placeSubviews(
        in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()
    ) {
        let arrangement = arrange(subviews, width: bounds.width)
        for (subview, frame) in zip(subviews, arrangement.frames) {
            subview.place(
                at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY),
                proposal: ProposedViewSize(frame.size)
            )
        }
    }

    private nonisolated func arrange(_ subviews: Subviews, width: CGFloat) -> (size: CGSize, frames: [CGRect]) {
        var frames: [CGRect] = []
        var origin = CGPoint.zero
        var rowHeight: CGFloat = 0
        var widest: CGFloat = 0
        for subview in subviews {
            var size = subview.sizeThatFits(.unspecified)
            if size.width > width { size = subview.sizeThatFits(ProposedViewSize(width: width, height: nil)) }
            if origin.x > 0, origin.x + size.width > width {
                origin = CGPoint(x: 0, y: origin.y + rowHeight + spacing)
                rowHeight = 0
            }
            frames.append(CGRect(origin: origin, size: size))
            origin.x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
            widest = max(widest, origin.x - spacing)
        }
        return (CGSize(width: widest, height: origin.y + rowHeight), frames)
    }
}

struct TimingStrip: View {
    let segments: [SegmentBar]
    var activeID: Int?

    struct SegmentBar: Identifiable, Equatable {
        let id: Int
        let label: String
        let milliseconds: Int
        let isConsonant: Bool
        let isHeld: Bool
        let spoken: String
    }

    private static let pointsPerMillisecond: CGFloat = 0.22

    var body: some View {
        FlowLayout(spacing: 4) {
            ForEach(segments) { segment in
                VStack(alignment: .leading, spacing: 4) {
                    Group {
                        if segment.isConsonant { TickShape().fill(fill(for: segment)) } else {
                            RoundedRectangle(cornerRadius: 9, style: .continuous).fill(fill(for: segment))
                        }
                    }
                    .frame(width: max(14, CGFloat(segment.milliseconds) * Self.pointsPerMillisecond), height: 28)
                    HStack(spacing: 2) {
                        Text(verbatim: segment.label).font(.footnote.weight(segment.isHeld ? .semibold : .regular))
                        if segment.isHeld { Text("held").font(.caption2) }
                    }
                    .foregroundStyle(segment.isHeld ? Color.harakatAccent : .secondary)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(verbatim: segment.spoken))
            }
        }
        .environment(\.layoutDirection, .leftToRight)
    }

    private func fill(for segment: SegmentBar) -> AnyShapeStyle {
        let colour = segment.isConsonant ? Color.ink : .mark
        return AnyShapeStyle(colour.opacity(activeID == nil || segment.id == activeID ? 1 : 0.3))
    }
}
