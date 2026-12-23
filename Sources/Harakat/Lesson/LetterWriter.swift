import HarakatCore
import HarakatShared
import SwiftUI

/// The letter as a pale guide. Going over it turns it black, and each mark written near it becomes a printed one.
struct LetterWriter: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @Binding var letterFrame: CGRect
    let item: LessonItem
    let check: () -> Void
    @State private var trace = Trace()
    @State private var history: [Moment] = []
    @State private var live: [CGPoint] = []
    @State private var fading: [CGPoint] = []
    @State private var fadingOpacity = 0.0
    @State private var page = 0
    @State private var note: String?
    @State private var isSettling = false
    @GestureState private var isWriting = false

    struct Trace: Equatable {
        var strokes: [InkStroke] = []
        var progress: [Int: TraceProgress] = [:]
        var done: Set<Int> = []
    }

    private struct Moment {
        let trace: Trace
        let hasEdit: Bool
    }

    private static let vowelRoom: CGFloat = 700
    private static let tracingShare = 0.6
    private static let doneTracingShare = 0.9

    private var editor: MarkEditor { model.session?.draft.editor ?? MarkEditor() }
    private var pages: [Range<Int>] { WritingPages.pages(of: editor.text) }
    private var letters: Range<Int> { pages.indices.contains(page) ? pages[page] : 0..<0 }

    var body: some View {
        VStack(spacing: 8) {
            stage
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .frame(minHeight: typeSize.isAccessibilitySize ? 300 : nil)
                .padding(.horizontal, 24)
                .padding(.vertical, 28)
                .contentShape(.rect)
                .highPriorityGesture(writing)
            if pages.count > 1 { pager }
            tools
            Pill(title: "Check", action: check).disabled(editor.text == item.buildStart)
        }
        .onChange(of: isWriting) { _, isWriting in
            if !isWriting { live = [] }
        }
    }

    private var stage: some View {
        let box = box
        let scale = LetterFit.transform(from: box, to: letterFrame).a
        return ZStack {
            WrittenLetter(text: editor.text, box: box, trace: trace, scale: scale, swell: isSettling ? 1.16 : 1)
            ink(fading, scale: scale).opacity(fadingOpacity)
            ink(live, scale: scale)
        }
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(LessonSpace.name)) } action: { letterFrame = $0 }
        .accessibilityElement()
        .accessibilityLabel(Text(verbatim: SpokenForm.describe(editor.text)))
        .accessibilityHint("Write on it with one finger. Build it offers the same marks as buttons.")
        .accessibilityAddTraits(.allowsDirectInteraction)
    }

    private func ink(_ points: [CGPoint], scale: CGFloat) -> some View {
        let isTracing = points.first.map { overlap(of: InkStroke([unit($0)])) > 0 } ?? false
        return FingerInk(points: points.map { CGPoint(x: $0.x - letterFrame.minX, y: $0.y - letterFrame.minY) })
            .stroke(isTracing ? Color.ink : .mark, style: StrokeStyle(lineWidth: max(5, 96 * scale), lineCap: .round, lineJoin: .round))
            .allowsHitTesting(false)
    }

    private var tools: some View {
        HStack(spacing: 4) {
            Text(verbatim: note ?? opening)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Color.ink)
                .contentTransition(.opacity)
                .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
                .padding(.leading, 8)
            IconButton(title: "Undo", symbol: "arrow.uturn.backward", action: undo)
                .disabled(history.isEmpty && !editor.canUndo)
            IconButton(title: "Start over", symbol: "arrow.counterclockwise", action: startOver)
                .disabled(history.isEmpty && editor.text == item.buildStart)
        }
        .tint(.ink)
        .springs(on: note)
    }

    private var opening: String {
        editor.clusters.count == 1 ? "Trace the letter, then write what it needs." : "Trace the letters, then write what they need."
    }

    /// Arabic runs right to left, so the next letters are on the left.
    private var pager: some View {
        HStack(spacing: 0) {
            IconButton(title: "Next letters", symbol: "chevron.left") { turn(to: page + 1) }.disabled(page + 1 >= pages.count)
            Text(verbatim: "Part \(page + 1) of \(pages.count)")
                .font(.subheadline.weight(.medium))
                .monospacedDigit()
                .frame(minWidth: 110)
            IconButton(title: "Previous letters", symbol: "chevron.right") { turn(to: page - 1) }.disabled(page == 0)
        }
        .foregroundStyle(Color.ink)
    }

    private var box: CGRect {
        let roomy = LetterForms.roomyBounds(editor.text)
        guard pages.count > 1 else { return hasVowelRoom ? roomy.union(vowelSpace) : roomy }
        let spans = LetterForms.form(editor.text).clusters
        let shown = letters.filter(spans.indices.contains).map { spans[$0] }
        guard let left = shown.map(\.lowerBound).min(), let right = shown.map(\.upperBound).max() else { return roomy }
        return CGRect(x: left, y: roomy.minY, width: right - left, height: roomy.height)
    }

    /// The same for every question that starts from one letter, so the empty space never hints at the answer.
    private var hasVowelRoom: Bool { item.kind == .edit && Arabic.clusters(in: item.buildStart).count == 1 }

    private var vowelSpace: CGRect {
        let start = LetterForms.roomyBounds(item.buildStart)
        return CGRect(x: start.minX - Self.vowelRoom, y: start.minY, width: Self.vowelRoom, height: start.height)
    }

    private var writing: some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .named(LessonSpace.name))
            .updating($isWriting) { _, isWriting, _ in isWriting = true }
            .onChanged { value in
                if live.isEmpty { live = [value.startLocation] }
                live.append(value.location)
            }
            .onEnded { _ in finish() }
    }

    private func unit(_ place: CGPoint) -> InkPoint {
        let point = place.applying(LetterFit.transform(from: box, to: letterFrame).inverted())
        return InkPoint(point.x, point.y)
    }

    private func overlap(of stroke: InkStroke) -> Double {
        let samples = LetterForms.samples(editor.text)
        return TraceProgress.overlap(of: stroke, with: letters.filter(samples.indices.contains).flatMap { samples[$0] })
    }

    private func finish() {
        guard !live.isEmpty else { return }
        let stroke = InkStroke(live.map(unit))
        let drawn = live
        live = []
        let isTraced = letters.allSatisfy(trace.done.contains)
        if overlap(of: stroke) >= (isTraced ? Self.doneTracingShare : Self.tracingShare) {
            if !isTraced { follow(stroke) }
            return
        }
        let written = Handwriting.read(stroke, on: ground)
        letGo(of: drawn, slowly: !written.isPlaced)
        note = written.note
        switch written {
        case .mark(let mark, let index): edit { $0.place(mark, on: index) }
        case .vowel(let vowel, let index): edit { $0.place(vowel, after: index) }
        default: break
        }
        AccessibilityNotification.Announcement(written.note).post()
    }

    private func follow(_ stroke: InkStroke) {
        history.append(Moment(trace: trace, hasEdit: false))
        let samples = LetterForms.samples(editor.text)
        withAnimation(reduceMotion ? nil : .change) {
            trace.strokes.append(stroke)
            for index in letters where samples.indices.contains(index) && !trace.done.contains(index) {
                trace.progress[index, default: TraceProgress(targets: samples[index])].add(stroke)
                if trace.progress[index]?.isComplete == true { trace.done.insert(index) }
            }
        }
        if letters.allSatisfy(trace.done.contains) {
            note = letters.count == 1 ? "Now write what it needs." : "Now write what they need."
            model.play(.markPlaced)
        }
    }

    private var ground: WritingGround {
        let text = editor.text
        let form = LetterForms.form(text), samples = LetterForms.samples(text), clusters = editor.clusters
        let marks = LetterForms.points(along: form.marks)
        let onPage = letters.filter { form.clusters.indices.contains($0) && samples.indices.contains($0) && !samples[$0].isEmpty }
        return WritingGround(letters: onPage.map { index in
            let span = form.clusters[index]
            let heights = samples[index].map(\.y)
            let top = heights.min() ?? 0, bottom = heights.max() ?? 0
            let over = marks.filter { span.contains($0.x) && $0.y < top }.map(\.y).max()
            return WritingGround.Letter(
                index: index, left: span.lowerBound, right: span.upperBound, top: top, bottom: bottom,
                shaddah: clusters[index].has(.shaddah) ? over.map { $0 - 95 } : nil
            )
        }, openEnd: hasVowelRoom && clusters.count == 1 ? 0 : nil)
    }

    private func edit(_ change: (inout MarkEditor) -> Void) {
        let before = editor
        var next = before
        change(&next)
        guard next.text != before.text else { return settle() }
        history.append(Moment(trace: trace, hasEdit: true))
        withAnimation(reduceMotion ? nil : .change) {
            // A new letter reshapes the one before it, so ink on the old shape no longer fits.
            if next.clusters.count != before.clusters.count {
                trace = Trace(done: Set(next.clusters.indices))
            }
            model.updateDraft { $0.editor = next }
        }
        model.play(.markPlaced)
        settle()
    }

    private func undo() {
        note = nil
        withAnimation(reduceMotion ? nil : .change) {
            guard let last = history.popLast() else { return model.updateDraft { $0.editor.undo() } }
            trace = last.trace
            if last.hasEdit { model.updateDraft { $0.editor.undo() } }
        }
        AccessibilityNotification.Announcement(SpokenForm.describe(editor.text)).post()
    }

    private func startOver() {
        note = nil
        history = []
        withAnimation(reduceMotion ? nil : .change) {
            trace = Trace()
            page = 0
            model.updateDraft { $0.editor = MarkEditor(startingFrom: item.buildStart) }
        }
    }

    private func turn(to next: Int) {
        note = nil
        withAnimation(reduceMotion ? nil : .travel) { page = next }
    }

    private func letGo(of drawn: [CGPoint], slowly: Bool) {
        fading = drawn
        fadingOpacity = 1
        withAnimation(.easeOut(duration: slowly ? 0.7 : 0.18)) { fadingOpacity = 0 }
    }

    private func settle() {
        guard !reduceMotion else { return }
        isSettling = true
        withAnimation(.travel) { isSettling = false }
    }
}

/// Apart from the live ink, so the outlines are not worked out again for every finger movement.
private struct WrittenLetter: View {
    let text: String
    let box: CGRect
    let trace: LetterWriter.Trace
    let scale: CGFloat
    let swell: CGFloat

    var body: some View {
        let form = LetterForms.form(text)
        let isWhole = form.clusters.indices.allSatisfy(trace.done.contains)
        ZStack {
            GlyphShape(outline: form.letters, box: box).fill(Color.ink).opacity(0.16)
            GlyphShape(outline: form.letters, box: box)
                .fill(Color.ink)
                .mask {
                    ZStack {
                        ForEach(Array(trace.strokes.enumerated()), id: \.offset) { _, stroke in
                            FingerInk(points: stroke.points.map { CGPoint(x: $0.x, y: $0.y) }, box: box)
                                .stroke(style: StrokeStyle(lineWidth: 2 * TraceProgress.reach * scale, lineCap: .round, lineJoin: .round))
                        }
                        SpanShape(spans: isWhole ? [-20_000...20_000] : trace.done.sorted().map { form.clusters[$0] }, box: box)
                    }
                }
            GlyphShape(outline: form.marks, box: box, swell: swell).fill(Color.mark)
        }
    }
}

private nonisolated struct FingerInk: Shape {
    let layoutDirectionBehavior = LayoutDirectionBehavior.fixed
    var points: [CGPoint]
    var box: CGRect?

    func path(in rect: CGRect) -> Path {
        guard let first = points.first, let last = points.last else { return Path() }
        var path = Path()
        path.move(to: first)
        for (from, to) in zip(points, points.dropFirst()) {
            path.addQuadCurve(to: CGPoint(x: (from.x + to.x) / 2, y: (from.y + to.y) / 2), control: from)
        }
        path.addLine(to: last)
        return box.map { path.applying(LetterFit.transform(from: $0, to: rect)) } ?? path
    }
}

private nonisolated struct SpanShape: Shape {
    let layoutDirectionBehavior = LayoutDirectionBehavior.fixed
    var spans: [ClosedRange<CGFloat>]
    var box: CGRect

    func path(in rect: CGRect) -> Path {
        var path = Path()
        for span in spans {
            path.addRect(CGRect(x: span.lowerBound, y: box.minY - 1000, width: span.upperBound - span.lowerBound, height: box.height + 2000))
        }
        return path.applying(LetterFit.transform(from: box, to: rect))
    }
}

private extension Handwriting.Written {
    var isPlaced: Bool {
        switch self {
        case .mark, .vowel: true
        case .belongsAbove, .tooSmall, .unclear: false
        }
    }

    var note: String {
        switch self {
        case .mark(let mark, _): "\(mark.name.capitalisedFirst), \(mark.effect)."
        case .vowel(let vowel, _): "\(vowel.name.capitalisedFirst) \(vowel.effect)."
        case .belongsAbove(let mark): "\(mark.name.capitalisedFirst) goes above the letter."
        case .tooSmall: "Too small to read. Write it bigger."
        case .unclear: "That didn’t read as a mark. Try it once more."
        }
    }
}

private extension String {
    var capitalisedFirst: String { prefix(1).uppercased() + dropFirst() }
}
