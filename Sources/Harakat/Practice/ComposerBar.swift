import HarakatCore
import SwiftUI

struct ComposerBar: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var typeSize
    @FocusState.Binding var isTyping: Bool

    var body: some View {
        if let session = model.session, let item = model.currentItem {
            let canAnswer = session.phase == .prompt || session.phase == .retry
            VStack(spacing: 0) {
                Divider()
                if canAnswer, session.draft.mode == .building {
                    MarkKeyboard(item: item, editor: session.draft.editor)
                } else {
                    bar(item: item, draft: session.draft, canAnswer: canAnswer)
                }
            }
            .background(.bar)
        }
    }

    private func bar(item: LessonItem, draft: Draft, canAnswer: Bool) -> some View {
        HStack(alignment: .bottom, spacing: 8) {
            IconButton(title: "Tools", symbol: "plus") {
                isTyping = false
                model.sheet = .plus
            }
            if canAnswer, item.acceptsBuiltAnswer {
                field(draft)
                if draft.typed.isEmpty, !isTyping {
                    if typeSize.isAccessibilitySize {
                        IconButton(title: "Build with marks", symbol: "character.cursor.ibeam", action: build)
                    } else {
                        Button("Build with marks", action: build)
                            .font(.subheadline.weight(.medium))
                            .fixedSize()
                            .frame(minHeight: Space.hitTarget)
                    }
                    IconButton(title: "Record yourself", symbol: "mic") { model.sheet = .recorder }
                }
            } else {
                Spacer()
                Button("Record yourself", systemImage: "mic") { model.sheet = .recorder }
                    .font(.subheadline)
                    .frame(minHeight: Space.hitTarget)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .readableWidth()
    }

    private func build() {
        isTyping = false
        model.updateDraft { $0.mode = .building }
    }

    private func field(_ draft: Draft) -> some View {
        HStack(alignment: .bottom, spacing: 4) {
            TextField("Type answer", text: typed, axis: .vertical)
                .lineLimit(1...4)
                .focused($isTyping)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .padding(.vertical, 11)
                .padding(.leading, 16)
                .submitLabel(.send)
                .accessibilityHint("Type the sound, or the Arabic")
            if !draft.typed.isEmpty {
                Button("Send answer", systemImage: "arrow.up", action: send)
                    .labelStyle(.iconOnly)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Color.onAccent)
                    .frame(width: 32, height: 32)
                    .background(Color.harakatAccent, in: .circle)
                    .frame(width: Space.hitTarget, height: Space.hitTarget)
                    .contentShape(.rect)
            }
        }
        .background(Color(uiColor: .secondarySystemBackground), in: .rect(cornerRadius: 22))
        .overlay { RoundedRectangle(cornerRadius: 22).strokeBorder(.separator) }
    }

    private var typed: Binding<String> {
        Binding { model.session?.draft.typed ?? "" } set: { text in
            if let current = model.session?.draft.typed, !current.isEmpty, text == current + "\n" {
                send()
                return
            }
            model.updateDraft {
                $0.typed = text
                $0.mode = text.isEmpty ? .choices : .typing
            }
        }
    }

    private func send() {
        let text = model.session?.draft.typed.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard !text.isEmpty else { return }
        model.submit(.typed(text))
    }
}

struct MarkKeyboard: View {
    @Environment(AppModel.self) private var model
    let item: LessonItem
    let editor: MarkEditor
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .caption2) private var keyWidth: CGFloat = 56
    @State private var usesSystemKeyboard = false
    @State private var typed = ""
    @FocusState private var isFocused: Bool

    var body: some View {
        if typeSize.isAccessibilitySize {
            ScrollView { keyboard }.frame(maxHeight: 340)
        } else {
            keyboard
        }
    }

    private var keyboard: some View {
        VStack(spacing: Space.related) {
            header
            if usesSystemKeyboard {
                systemField
            } else {
                clusterRow
                row(Mark.allCases) { mark in
                    key(mark.dottedCirclePreview, name: mark.name, effect: mark.effect, isOn: editor.selectedCluster?.has(mark) == true) {
                        edit { $0.toggle(mark) }
                    }
                }
                row(LongVowel.allCases) { vowel in
                    key(String(vowel.letter), name: vowel.name, effect: vowel.effect, isOn: false) {
                        edit { $0.insert(vowel) }
                    }
                }
            }
            Button("Check") { model.submit(.built(editor.text)) }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(editor.isEmpty)
        }
        .padding(.horizontal, Space.margin)
        .padding(.vertical, Space.related)
        .readableWidth()
    }

    private var header: some View {
        HStack(spacing: 4) {
            if item.kind != .read {
                Button("Back to choices") { model.updateDraft { $0.mode = .choices } }.font(.subheadline)
            } else {
                Text("Tap a letter, then its marks").font(.subheadline).foregroundStyle(.secondary)
            }
            Spacer()
            IconButton(title: "Undo", symbol: "arrow.uturn.backward") { edit { $0.undo() } }
                .disabled(!editor.canUndo)
            IconButton(title: "Delete letter", symbol: "delete.left") { edit { $0.deleteBackward() } }
                .disabled(editor.isEmpty)
            IconButton(title: "Clear", symbol: "xmark") { edit { $0.clear() } }
                .disabled(editor.isEmpty)
            IconButton(title: usesSystemKeyboard ? "Use the mark keys" : "Use the Arabic keyboard", symbol: "keyboard") {
                typed = editor.text
                usesSystemKeyboard.toggle()
                isFocused = usesSystemKeyboard
            }
        }
    }

    private var systemField: some View {
        TextField("Arabic", text: $typed)
            .font(.largeTitle)
            .multilineTextAlignment(.trailing)
            .focused($isFocused)
            .autocorrectionDisabled()
            .padding(.vertical, 8)
            .onChange(of: typed) { _, text in
                model.updateDraft { $0.editor.replace(with: text) }
            }
    }

    private var clusterRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(Array(editor.clusters.enumerated()), id: \.offset) { index, cluster in
                    Button { edit(haptic: false) { $0.select(index) } } label: {
                        ArabicText(cluster.text, size: 30)
                            .frame(minWidth: Space.hitTarget)
                            .overlay(alignment: .bottom) {
                                if index == editor.selection {
                                    Capsule().fill(Color.harakatAccent).frame(height: 3)
                                }
                            }
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(index == editor.selection ? .isSelected : [])
                }
            }
            .environment(\.layoutDirection, .rightToLeft)
            .frame(maxWidth: .infinity)
        }
        .defaultScrollAnchor(.trailing)
    }

    private func row<Key: Identifiable>(_ keys: [Key], @ViewBuilder label: @escaping (Key) -> some View) -> some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: keyWidth), spacing: 8)], spacing: 8) { ForEach(keys) { label($0) } }
    }

    private func key(_ glyph: String, name: String, effect: String, isOn: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 0) {
                Text(verbatim: glyph).font(.system(size: 28))
                Text(verbatim: name).font(.caption2).lineLimit(1).minimumScaleFactor(0.7)
            }
            .padding(.horizontal, -10)
        }
        .buttonStyle(QuietButtonStyle(isSelected: isOn))
        .accessibilityLabel(Text(verbatim: "\(name), \(effect)"))
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    private func edit(haptic: Bool = true, _ change: (inout MarkEditor) -> Void) {
        let before = editor.text
        model.updateDraft { change(&$0.editor) }
        if haptic, model.session?.draft.editor.text != before { model.play(.markPlaced) }
    }
}
