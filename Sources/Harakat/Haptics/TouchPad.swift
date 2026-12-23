import HarakatCore
import HarakatShared
import SwiftUI
import UIKit

struct TouchSurface: UIViewRepresentable {
    enum Phase { case began, moved, ended, cancelled }

    let onTouch: (Phase, CGPoint, CGSize) -> Void

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.backgroundColor = .clear
        let press = UILongPressGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handle))
        press.minimumPressDuration = 0
        press.allowableMovement = .greatestFiniteMagnitude
        view.addGestureRecognizer(press)
        return view
    }

    func updateUIView(_ view: UIView, context: Context) { context.coordinator.onTouch = onTouch }

    func makeCoordinator() -> Coordinator { Coordinator(onTouch: onTouch) }

    final class Coordinator: NSObject {
        var onTouch: (Phase, CGPoint, CGSize) -> Void

        init(onTouch: @escaping (Phase, CGPoint, CGSize) -> Void) { self.onTouch = onTouch }

        @objc func handle(_ press: UILongPressGestureRecognizer) {
            guard let view = press.view else { return }
            let phase: Phase
            switch press.state {
            case .began: phase = .began
            case .changed: phase = .moved
            case .ended: phase = .ended
            case .cancelled, .failed: phase = .cancelled
            default: return
            }
            onTouch(phase, press.location(in: view), view.bounds.size)
        }
    }
}

struct TouchPad: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var samples: [TouchSample] = []
    @State private var holding: Task<Void, Never>?
    @State private var isTouching = false

    var body: some View {
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: Space.corner, style: .continuous)
                .fill(isTouching ? Color.mark : .surface)
            axes
            Canvas { context, size in
                drawField(in: context, size: size)
                drawTrail(in: context, size: size)
            }
            TouchSurface(onTouch: touch)
        }
        .frame(height: 340)
        .clipShape(.rect(cornerRadius: Space.corner, style: .continuous))
        .accessibilityElement()
        .accessibilityLabel("Touch pad")
        .accessibilityHint("Left is round, right is crisp. Up is stronger. The sliders below do the same thing.")
        .accessibilityDirectTouch(true, options: .requiresActivation)
        .onDisappear(perform: cancel)
        .onChange(of: model.haptics.isEnabled) { _, isEnabled in
            if !isEnabled { cancel() }
        }
    }

    private var axes: some View {
        VStack {
            HStack {
                Text("Stronger").frame(maxWidth: .infinity, alignment: .leading)
                if let last = samples.last {
                    Text(verbatim: "Strength \(number(last.intensity))   Texture \(number(last.sharpness))").monospacedDigit()
                }
            }
            Spacer()
            HStack {
                Text("Silent, round")
                Spacer()
                Text("Crisp")
            }
        }
        .font(.footnote)
        .foregroundStyle(isTouching ? Color.inkOnMark : .secondary)
        .padding(20)
        .accessibilityHidden(true)
    }

    /// Round to crisp from left to right, faint to full from bottom to top, so the pad shows what each spot feels like.
    private func drawField(in context: GraphicsContext, size: CGSize) {
        let columns = 11, rows = 8
        let area = CGRect(origin: .zero, size: size).insetBy(dx: 32, dy: 60)
        let finger = isTouching ? samples.last.map { CGPoint(x: $0.sharpness * size.width, y: (1 - $0.intensity) * size.height) } : nil
        for row in 0..<rows {
            let strength = 1 - Double(row) / Double(rows - 1)
            for column in 0..<columns {
                let crispness = Double(column) / Double(columns - 1)
                let centre = CGPoint(x: area.minX + crispness * area.width, y: area.minY + (1 - strength) * area.height)
                let distance = finger.map { hypot($0.x - centre.x, $0.y - centre.y) } ?? .infinity
                let swell = reduceMotion ? 1 : 1 + max(0, 1 - distance / 110)
                let scale = (0.3 + 0.7 * strength) * swell
                let width = (12 - 9 * crispness) * scale, height = (12 + 8 * crispness) * scale
                let piece = CGRect(x: centre.x - width / 2, y: centre.y - height / 2, width: width, height: height)
                let shade = isTouching ? Color.inkOnMark.opacity(0.35) : Color.ink.opacity(0.1 + 0.25 * strength)
                context.fill(Path(roundedRect: piece, cornerRadius: width / 2), with: .color(shade))
            }
        }
    }

    private func drawTrail(in context: GraphicsContext, size: CGSize) {
        let points = samples.map { CGPoint(x: $0.sharpness * size.width, y: (1 - $0.intensity) * size.height) }
        guard let last = points.last else { return }
        if points.count > 1 {
            var trail = Path()
            trail.addLines(points)
            context.stroke(
                trail, with: .color(isTouching ? .white : .mark.opacity(0.5)),
                style: StrokeStyle(lineWidth: isTouching ? 14 : 8, lineCap: .round, lineJoin: .round)
            )
        }
        var cross = Path()
        cross.move(to: CGPoint(x: last.x, y: 0))
        cross.addLine(to: CGPoint(x: last.x, y: size.height))
        cross.move(to: CGPoint(x: 0, y: last.y))
        cross.addLine(to: CGPoint(x: size.width, y: last.y))
        context.stroke(cross, with: .color(isTouching ? .inkOnMark.opacity(0.35) : .secondary.opacity(0.5)), lineWidth: 1)
        let radius = isTouching ? 34.0 : 10
        context.fill(
            Path(ellipseIn: CGRect(x: last.x - radius, y: last.y - radius, width: radius * 2, height: radius * 2)),
            with: .color(isTouching ? .inkOnMark : .mark)
        )
    }

    private func touch(_ phase: TouchSurface.Phase, _ point: CGPoint, _ size: CGSize) {
        guard size.width > 0, size.height > 0 else { return }
        let sample = TouchSample(
            time: LabModel.now(), intensity: 1 - point.y / size.height, sharpness: point.x / size.width
        )
        switch phase {
        case .began:
            model.lab.stop()
            samples = [sample]
            isTouching = true
            holding = Task {
                try? await Task.sleep(for: .seconds(GestureCapture.tapThreshold))
                guard !Task.isCancelled, let latest = samples.last else { return }
                await model.haptics.beginHold(intensity: latest.intensity, sharpness: latest.sharpness)
            }
        case .moved:
            record(sample)
            model.haptics.updateHold(intensity: sample.intensity, sharpness: sample.sharpness)
        case .ended:
            record(sample)
            finish()
        case .cancelled:
            cancel()
        }
    }

    private func record(_ sample: TouchSample) {
        guard let first = samples.first, sample.time - first.time <= HapticLimits.holdSeconds else { return }
        samples.append(sample)
    }

    private func finish() {
        holding?.cancel()
        holding = nil
        isTouching = false
        model.haptics.stop()
        guard let pattern = GestureCapture.pattern(from: samples) else { return }
        model.lab.captured = pattern
        if pattern.events.first?.kind == .tap {
            model.lab.play(LabStep(id: "pad", label: "Touch pad", pattern: pattern))
        }
    }

    private func cancel() {
        holding?.cancel()
        holding = nil
        guard isTouching else { return }
        isTouching = false
        samples = []
        model.haptics.stop()
    }

    private func number(_ value: Double) -> String { value.formatted(.number.precision(.fractionLength(2))) }
}

struct TouchPadControls: View {
    @Environment(AppModel.self) private var model
    @State private var strength = 0.5
    @State private var texture = 0.5

    var body: some View {
        DisclosureGroup("Use sliders instead") {
            VStack(spacing: 16) {
                LevelSlider(title: "Strength", low: "Silent", high: "Full", value: $strength)
                LevelSlider(title: "Texture", low: "Round", high: "Crisp", value: $texture)
                HStack(spacing: Space.related) {
                    Button("Play a tap") { play(HapticPattern([.tap(strength, texture)])) }
                    Button("Play one second") { play(HapticPattern([.sustained(for: 1, strength, texture)])) }
                }
                .buttonStyle(QuietButtonStyle())
            }
            .padding(.top, 12)
        }
    }

    private func play(_ pattern: HapticPattern) {
        model.lab.captured = pattern
        model.lab.play(LabStep(id: "pad", label: "Sliders", pattern: pattern))
    }
}
