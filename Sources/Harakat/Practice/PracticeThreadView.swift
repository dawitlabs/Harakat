import HarakatCore
import SwiftUI

struct PracticeThreadView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AccessibilityFocusState private var focus: ThreadFocus?
    @FocusState private var isTyping: Bool
    @State private var viewportHeight: CGFloat = 0
    @State private var distanceToEnd: CGFloat = 0
    @State private var hasRestored = false

    enum ThreadFocus: Hashable { case history, task, next }

    private static let end = "end"
    private static let nearEnd: CGFloat = 120

    var body: some View {
        if let session = model.session {
            thread(session)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar { toolbar(session) }
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    if !session.isComplete { ComposerBar(isTyping: $isTyping) }
                }
                .onChange(of: model.isSidebarOpen) { _, isOpen in
                    if !isOpen { focus = .history }
                }
        }
    }

    private func thread(_ session: PracticeSession) -> some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: Space.section) {
                    if session.isPrivate { privateNotice }
                    ForEach(session.steps.prefix(session.currentIndex)) { step in
                        PastStepView(step: step, entries: entries(of: step, in: session))
                            .id(step.id)
                            .modifier(VisibleStep(entryID: session.transcript.first { $0.stepID == step.id }?.id))
                    }
                    if session.isComplete {
                        if let last = session.currentStep {
                            PastStepView(step: last, entries: entries(of: last, in: session))
                        }
                        CompletionView(session: session)
                    } else if let step = session.currentStep, let item = model.currentItem {
                        CurrentStepView(
                            session: session, step: step, item: item,
                            entries: entries(of: step, in: session), focus: $focus
                        )
                        .id(step.id)
                        .modifier(VisibleStep(entryID: session.transcript.last { $0.stepID == step.id }?.id))
                    }
                    Color.clear.frame(height: 1).id(Self.end)
                        .onGeometryChange(for: CGFloat.self) { geometry in
                            geometry.frame(in: .named("thread")).maxY
                        } action: { distanceToEnd = $0 - viewportHeight }
                }
                .padding(.horizontal, Space.margin)
                .padding(.vertical, 16)
                .readableWidth()
            }
            .coordinateSpace(.named("thread"))
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { viewportHeight = $0 }
            .scrollDismissesKeyboard(.interactively)
            .overlay(alignment: .bottom) {
                if distanceToEnd > Self.nearEnd {
                    Button("Go to the newest answer", systemImage: "arrow.down") {
                        scroll(proxy, to: Self.end, anchor: .bottom)
                    }
                    .labelStyle(.iconOnly)
                    .frame(width: Space.hitTarget, height: Space.hitTarget)
                    .background(.regularMaterial, in: .circle)
                    .overlay { Circle().strokeBorder(.separator) }
                    .padding(.bottom, 8)
                }
            }
            .onAppear { restore(session, proxy) }
            .onChange(of: session.id) { _, _ in
                hasRestored = false
                restore(session, proxy)
            }
            .onChange(of: session.transcript.count) { _, _ in
                announceFeedback(session)
                follow(session, proxy)
            }
            .onChange(of: session.phase) { _, _ in follow(session, proxy) }
            .onChange(of: isTyping) { _, typing in
                if typing { follow(session, proxy) }
            }
        }
    }

    private func announceFeedback(_ session: PracticeSession) {
        focus = session.phase == .feedback || session.phase == .reveal ? .next : .task
        guard let entry = session.transcript.last, let words = entry.spoken(in: model.catalog) else { return }
        var announcement = AttributedString(words)
        announcement.accessibilitySpeechAnnouncementPriority = .high
        AccessibilityNotification.Announcement(announcement).post()
    }

    private var privateNotice: some View {
        Label("Private practice. Nothing here is saved.", systemImage: "eye.slash")
            .font(.subheadline)
            .foregroundStyle(.secondary)
    }

    private func entries(of step: Step, in session: PracticeSession) -> [Entry] {
        session.transcript.filter { $0.stepID == step.id }
    }

    private func restore(_ session: PracticeSession, _ proxy: ScrollViewProxy) {
        guard !hasRestored else { return }
        hasRestored = true
        let visible = session.transcript.first { $0.id == session.lastVisibleEntry }?.stepID
        Task {
            if let visible, visible != session.currentStep?.id {
                proxy.scrollTo(visible, anchor: .top)
            } else {
                proxy.scrollTo(Self.end, anchor: .bottom)
            }
        }
    }

    private func follow(_ session: PracticeSession, _ proxy: ScrollViewProxy) {
        guard distanceToEnd < max(Self.nearEnd, viewportHeight / 2) else { return }
        Task { scroll(proxy, to: Self.end, anchor: .bottom) }
    }

    private func scroll(_ proxy: ScrollViewProxy, to id: String, anchor: UnitPoint) {
        withAnimation(reduceMotion ? nil : .change) { proxy.scrollTo(id, anchor: anchor) }
    }

    @ToolbarContentBuilder
    private func toolbar(_ session: PracticeSession) -> some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            Button("History", systemImage: "line.2.horizontal") { model.isSidebarOpen = true }
                .accessibilityFocused($focus, equals: .history)
        }
        ToolbarItem(placement: .principal) {
            Button { model.sheet = .topics } label: {
                VStack(spacing: 0) {
                    HStack(spacing: 4) {
                        Text(verbatim: session.title).font(.headline).lineLimit(1)
                        Image(systemName: "chevron.down").font(.caption2.weight(.semibold))
                    }
                    Text(verbatim: session.isComplete ? "Finished" : session.progressLabel)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .buttonStyle(.plain)
            .accessibilityHint("Opens the lesson picker")
        }
        ToolbarItem(placement: .topBarTrailing) {
            Menu("New set", systemImage: "square.and.pencil") {
                Button("New set", systemImage: "square.and.pencil") { model.startSet(session.topic) }
                Button("Private practice", systemImage: "eye.slash") { model.startSet(session.topic, isPrivate: true) }
            } primaryAction: {
                model.startSet(session.topic)
            }
        }
        ToolbarItem(placement: .topBarTrailing) {
            Menu("More actions", systemImage: "ellipsis") {
                if !session.isPrivate { SessionActions(session: session) }
                Button("Close set", systemImage: "xmark") { model.leavePractice() }
            }
        }
    }
}

private struct VisibleStep: ViewModifier {
    @Environment(AppModel.self) private var model
    let entryID: UUID?

    private nonisolated static let readingLine: CGFloat = 80

    func body(content: Content) -> some View {
        content.onGeometryChange(for: Bool.self) { geometry in
            let frame = geometry.frame(in: .named("thread"))
            return frame.minY <= Self.readingLine && frame.maxY > Self.readingLine
        } action: { isOnReadingLine in
            if isOnReadingLine { model.rememberVisibleEntry(entryID) }
        }
    }
}
