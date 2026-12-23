import SwiftUI

struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.semibold))
            .multilineTextAlignment(.center)
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, minHeight: Space.choiceHeight)
            .foregroundStyle(Color.onAccent)
            .background(Color.harakatAccent, in: .rect(cornerRadius: 16))
            .opacity(isEnabled ? (configuration.isPressed ? 0.75 : 1) : 0.4)
            .contentShape(.rect)
    }
}

struct QuietButtonStyle: ButtonStyle {
    var isSelected = false
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.colorSchemeContrast) private var contrast

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .multilineTextAlignment(.center)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, minHeight: Space.choiceHeight)
            .foregroundStyle(.primary)
            .background(Color(uiColor: .secondarySystemBackground), in: .rect(cornerRadius: 16))
            .overlay {
                if isSelected || contrast == .increased {
                    RoundedRectangle(cornerRadius: 16)
                        .strokeBorder(isSelected ? Color.harakatAccent : .secondary, lineWidth: isSelected ? 2 : 1)
                }
            }
            .opacity(isEnabled ? (configuration.isPressed ? 0.6 : 1) : 0.45)
            .contentShape(.rect)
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
                    Capsule()
                        .fill(fill(for: segment))
                        .frame(width: max(16, CGFloat(segment.milliseconds) * Self.pointsPerMillisecond), height: 8)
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
        if segment.id == activeID { return AnyShapeStyle(Color.primary) }
        if segment.isHeld { return AnyShapeStyle(Color.harakatAccent) }
        return AnyShapeStyle(segment.isConsonant ? Color.secondary : Color.secondary.opacity(0.45))
    }
}
