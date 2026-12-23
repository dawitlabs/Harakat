import HarakatCore
import HarakatShared
import SwiftUI

nonisolated enum LessonSpace {
    static let name = "lesson"
}

enum BuildPiece: Hashable, Identifiable {
    case mark(Mark)
    case vowel(LongVowel)

    static let marks = Mark.allCases.map(BuildPiece.mark)
    static let vowels = LongVowel.allCases.map(BuildPiece.vowel)

    var id: String { name }

    var name: String {
        switch self {
        case .mark(let mark): mark.name
        case .vowel(let vowel): vowel.name
        }
    }

    var effect: String {
        switch self {
        case .mark(let mark): mark.effect
        case .vowel(let vowel): vowel.effect
        }
    }

    var outline: Path {
        switch self {
        case .mark(let mark): LetterForms.form("س\(Character(mark.scalar))").marks
        case .vowel(let vowel): LetterForms.form(String(vowel.letter)).letters
        }
    }
}

/// The letter with its marks loose underneath. A mark can be dragged onto a letter or tapped into place.
struct LetterBuilder: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @Binding var letterFrame: CGRect
    let check: () -> Void
    @State private var held: Held?
    @State private var isSettling = false
    @State private var usesKeyboard = false
    @State private var typed = ""
    @FocusState private var isTyping: Bool
    @GestureState private var isDragging = false

    private struct Held: Equatable {
        let piece: BuildPiece
        var place: CGPoint
        var target: Int?
    }

    private static let lift: CGFloat = 64
    private static let reach: CGFloat = 36
    private static let markOffset: CGFloat = 13
    private static let pieceBox = CGSize(width: 620, height: 520)

    private var editor: MarkEditor { model.session?.draft.editor ?? MarkEditor() }

    var body: some View {
        VStack(spacing: 8) {
            stage
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .frame(minHeight: typeSize.isAccessibilitySize ? 260 : nil)
                .padding(.horizontal, 24)
                .padding(.vertical, 28)
            if usesKeyboard { systemField } else { keys }
            Pill(title: "Check", action: check).disabled(editor.isEmpty)
        }
        .overlay { floatingPiece }
        .onChange(of: isDragging) { _, isDragging in
            if !isDragging { letGo() }
        }
    }

    private var stage: some View {
        let shown = preview
        let form = LetterForms.form(shown)
        let box = LetterForms.roomyBounds(shown)
        return ZStack {
            GlyphShape(outline: form.letters, box: box).fill(Color.ink)
            GlyphShape(outline: form.marks, box: box, swell: held?.target != nil || isSettling ? 1.16 : 1).fill(Color.mark)
        }
        .overlay { selectionLine(form, box: box) }
        .contentShape(.rect)
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(LessonSpace.name)) } action: { letterFrame = $0 }
        .gesture(SpatialTapGesture(coordinateSpace: .named(LessonSpace.name)).onEnded { select(at: $0.location) })
        .accessibilityElement()
        .accessibilityLabel(Text(verbatim: SpokenForm.describe(editor.text)))
        .accessibilityValue(Text(verbatim: selectedLetter.map { "Marks go on \($0)" } ?? ""))
        .accessibilityHint(editor.clusters.count > 1 ? "Swipe up or down to change the letter" : "")
        .accessibilityAdjustableAction { direction in
            guard let selection = editor.selection else { return }
            edit(haptic: false) { $0.select(direction == .increment ? selection + 1 : selection - 1) }
        }
    }

    private var preview: String {
        guard let held, let target = held.target else { return editor.text }
        var next = editor
        Self.place(held.piece, at: target, in: &next)
        return next.text
    }

    private var selectedLetter: String? {
        editor.selectedCluster.map { SpokenForm.describe(String($0.base)) }
    }

    @ViewBuilder
    private func selectionLine(_ form: LetterForm, box: CGRect) -> some View {
        if form.clusters.count > 1, let index = held?.target ?? editor.selection, form.clusters.indices.contains(index) {
            GeometryReader { geometry in
                let fit = LetterFit.transform(from: box, to: CGRect(origin: .zero, size: geometry.size))
                let left = CGPoint(x: form.clusters[index].lowerBound, y: 0).applying(fit).x
                let right = CGPoint(x: form.clusters[index].upperBound, y: 0).applying(fit).x
                Capsule()
                    .fill(Color.ink)
                    .frame(width: max(12, right - left - 8), height: 5)
                    .position(x: (left + right) / 2, y: CGPoint(x: 0, y: box.maxY).applying(fit).y + 16)
            }
            .accessibilityHidden(true)
        }
    }

    @ViewBuilder
    private var keys: some View {
        if typeSize.isAccessibilitySize {
            LazyVGrid(columns: Array(repeating: GridItem(spacing: 8), count: 2), spacing: 8) {
                ForEach(BuildPiece.marks + BuildPiece.vowels, content: key)
                tools
            }
        } else {
            VStack(spacing: 8) {
                HStack(spacing: 8) { ForEach(BuildPiece.marks, content: key) }
                HStack(spacing: 8) {
                    ForEach(BuildPiece.vowels, content: key)
                    tools
                }
            }
        }
    }

    @ViewBuilder
    private var tools: some View {
        tool("Undo", "arrow.uturn.backward") { edit { $0.undo() } }.disabled(!editor.canUndo)
        Menu {
            Button("Start over", systemImage: "arrow.counterclockwise") { startOver() }
            Button("Delete this letter", systemImage: "delete.left") { edit { $0.deleteBackward() } }
            Button("Use the Arabic keyboard", systemImage: "keyboard") { openKeyboard() }
        } label: {
            toolLabel("ellipsis")
        }
        .accessibilityLabel("More ways to edit")
    }

    private func key(_ piece: BuildPiece) -> some View {
        let isOn = isOn(piece)
        let isHeld = held?.piece == piece
        return Button { tap(piece) } label: {
            VStack(spacing: 4) {
                pieceShape(piece)
                    .fill(isOn ? Color.ground : piece.isMark ? .mark : .ink)
                    .offset(y: piece.side * Self.markOffset)
                    .opacity(isHeld ? 0.15 : 1)
                    .frame(height: 40)
                    .background {
                        if piece.isMark { Capsule().fill(isOn ? Color.ground : .ink).opacity(0.22).frame(width: 30, height: 4) }
                    }
                Text(verbatim: piece.name)
                    .font(.caption.weight(.medium))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
            .foregroundStyle(isOn ? Color.ground : .ink)
            .padding(.horizontal, 4)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, minHeight: 78)
            .background(isOn ? Color.ink : .surface, in: .rect(cornerRadius: 24, style: .continuous))
        }
        .buttonStyle(PressStyle())
        .simultaneousGesture(drag(piece))
        .accessibilityLabel(Text(verbatim: "\(piece.name), \(piece.effect)"))
        .accessibilityHint(Text(verbatim: selectedLetter.map { "Goes on \($0)" } ?? ""))
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    private func pieceShape(_ piece: BuildPiece) -> GlyphShape {
        let outline = piece.outline
        let own = outline.boundingRect
        let size = piece.isMark ? Self.pieceBox : CGSize(width: own.width, height: own.height)
        return GlyphShape(outline: outline, box: CGRect(
            x: own.midX - size.width / 2, y: own.midY - size.height / 2, width: size.width, height: size.height
        ))
    }

    private func tool(_ title: String, _ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) { toolLabel(symbol) }.buttonStyle(PressStyle()).accessibilityLabel(title)
    }

    private func toolLabel(_ symbol: String) -> some View {
        Image(systemName: symbol)
            .font(.title3.weight(.medium))
            .foregroundStyle(Color.ink)
            .frame(maxWidth: .infinity, minHeight: 78)
            .contentShape(.rect)
    }

    private var systemField: some View {
        HStack(spacing: 8) {
            TextField("Arabic", text: $typed)
                .font(.title)
                .multilineTextAlignment(.trailing)
                .focused($isTyping)
                .autocorrectionDisabled()
                .padding(.horizontal, 20)
                .frame(minHeight: 64)
                .background(Color.surface, in: .rect(cornerRadius: Space.corner, style: .continuous))
                .onChange(of: typed) { _, text in model.updateDraft { $0.editor.replace(with: text) } }
            IconButton(title: "Use the marks", symbol: "keyboard.chevron.compact.down") {
                isTyping = false
                usesKeyboard = false
            }
        }
    }

    @ViewBuilder
    private var floatingPiece: some View {
        if let held {
            GeometryReader { geometry in
                let origin = geometry.frame(in: .named(LessonSpace.name)).origin
                let scale = max(0.12, LetterFit.transform(from: LetterForms.roomyBounds(editor.text), to: letterFrame).a)
                let own = held.piece.outline.boundingRect
                GlyphShape(outline: held.piece.outline, box: own)
                    .fill(held.piece.isMark ? Color.mark : .ink)
                    .frame(width: own.width * scale, height: own.height * scale)
                    .scaleEffect(held.target == nil ? 1 : 0.7)
                    .opacity(held.target == nil ? 1 : 0)
                    .position(x: held.place.x - origin.x, y: held.place.y - origin.y)
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }

    private func drag(_ piece: BuildPiece) -> some Gesture {
        DragGesture(minimumDistance: 8, coordinateSpace: .named(LessonSpace.name))
            .updating($isDragging) { _, isDragging, _ in isDragging = true }
            .onChanged { value in
                move(piece, to: CGPoint(x: value.location.x, y: value.location.y - Self.lift))
            }
            .onEnded { _ in drop() }
    }

    private func move(_ piece: BuildPiece, to place: CGPoint) {
        let target = letter(at: place, within: Self.reach)
        let next = Held(piece: piece, place: place, target: target)
        guard held?.target != target || held == nil else {
            held = next
            return
        }
        if target != nil { model.play(.markPlaced) }
        withAnimation(reduceMotion ? nil : .press) { held = next }
    }

    private func drop() {
        guard let held, let target = held.target else { return letGo() }
        model.updateDraft { Self.place(held.piece, at: target, in: &$0.editor) }
        self.held = nil
        settle()
        announceText()
    }

    private func letGo() {
        guard held != nil else { return }
        withAnimation(reduceMotion ? nil : .press) { held = nil }
    }

    private func settle() {
        guard !reduceMotion else { return }
        isSettling = true
        withAnimation(.travel) { isSettling = false }
    }

    private func letter(at place: CGPoint, within reach: CGFloat) -> Int? {
        guard letterFrame.insetBy(dx: -reach, dy: -reach).contains(place), !editor.isEmpty else { return nil }
        let clusters = editor.clusters
        let form = LetterForms.form(editor.text)
        let fit = LetterFit.transform(from: LetterForms.roomyBounds(editor.text), to: letterFrame)
        let x = place.applying(fit.inverted()).x
        var nearest: (index: Int, distance: CGFloat)?
        for (index, span) in form.clusters.enumerated() where clusters.indices.contains(index) {
            guard Arabic.isLetter(clusters[index].base) else { continue }
            let distance = max(span.lowerBound - x, x - span.upperBound, 0)
            if distance < nearest?.distance ?? .infinity { nearest = (index, distance) }
        }
        return nearest?.index
    }

    private func select(at place: CGPoint) {
        guard let index = letter(at: place, within: 0) else { return }
        edit(haptic: false) { $0.select(index) }
        settle()
    }

    private func isOn(_ piece: BuildPiece) -> Bool {
        guard case .mark(let mark) = piece else { return false }
        return editor.selectedCluster?.has(mark) == true
    }

    private func tap(_ piece: BuildPiece) {
        guard held == nil else { return }
        switch piece {
        case .mark(let mark): edit { $0.toggle(mark) }
        case .vowel(let vowel): edit { $0.insert(vowel) }
        }
        settle()
        announceText()
    }

    private static func place(_ piece: BuildPiece, at index: Int, in editor: inout MarkEditor) {
        switch piece {
        case .mark(let mark): editor.place(mark, on: index)
        case .vowel(let vowel): editor.place(vowel, after: index)
        }
    }

    private func startOver() {
        guard let item = model.currentItem else { return }
        edit {
            $0.replace(with: item.buildStart)
            $0.select(0)
        }
    }

    private func openKeyboard() {
        typed = editor.text
        usesKeyboard = true
        isTyping = true
    }

    private func edit(haptic: Bool = true, _ change: (inout MarkEditor) -> Void) {
        let before = editor.text
        withAnimation(reduceMotion ? nil : .change) { model.updateDraft { change(&$0.editor) } }
        if haptic, editor.text != before { model.play(.markPlaced) }
    }

    private func announceText() {
        AccessibilityNotification.Announcement(SpokenForm.describe(editor.text)).post()
    }
}

private extension BuildPiece {
    var isMark: Bool {
        if case .mark = self { true } else { false }
    }

    /// Which side of the letter it sits on: the same stroke is fatḥah above and kasrah below.
    var side: CGFloat {
        switch self {
        case .mark(.kasrah): 1
        case .mark: -1
        case .vowel: 0
        }
    }
}
