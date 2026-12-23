import HarakatCore
import HarakatShared
import SwiftUI

struct HomeView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @AccessibilityFocusState private var isHistoryFocused: Bool
    @State private var topic: Topic?
    @State private var height: CGFloat = 0

    private static let letterHeight: ClosedRange<CGFloat> = 150...270

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                pager
                pageTicks
                Pill(title: "Start") { model.startSet(topic ?? suggested) }
                    .accessibilityHint(Text(verbatim: (topic ?? suggested).title))
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .padding(.bottom, 12)
                VStack(spacing: 12) {
                    if let session = model.resumable { resume(session) }
                    review
                    met
                }
                .padding(.horizontal, 16)
            }
            .padding(.bottom, 24)
            .readableWidth()
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
        .background(Color.ground.ignoresSafeArea())
        .toolbar { bar }
        .onAppear { if topic == nil { topic = suggested } }
        .onChange(of: model.isSidebarOpen) { _, isOpen in
            if !isOpen { isHistoryFocused = true }
        }
    }

    private var suggested: Topic { model.planner.suggestedTopic(review: model.state.review) }

    private var pager: some View {
        ScrollView(.horizontal) {
            HStack(alignment: .top, spacing: 0) {
                ForEach(Topic.allCases) { topic in
                    page(topic).containerRelativeFrame(.horizontal).id(topic)
                }
            }
            .scrollTargetLayout()
        }
        .scrollTargetBehavior(.paging)
        .scrollPosition(id: $topic)
        .scrollIndicators(.hidden)
        .sensoryFeedback(trigger: topic) { old, _ in
            old != nil && model.haptics.canPlay ? .selection : nil
        }
    }

    private func page(_ topic: Topic) -> some View {
        VStack(spacing: 0) {
            LetterView(text: topic.sample)
                .frame(height: letterHeight)
                .padding(.horizontal, 48)
                .padding(.vertical, 24)
                .scrollTransition(.interactive, axis: .horizontal) { [reduceMotion] content, phase in
                    content
                        .scaleEffect(reduceMotion || phase.isIdentity ? 1 : 0.6)
                        .opacity(phase.isIdentity ? 1 : 0)
                }
            VStack(alignment: .leading, spacing: 4) {
                Text(verbatim: topic.title).display(42).minimumScaleFactor(0.7).lineLimit(2)
                Text(verbatim: topic.preview).font(.title3).foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 24)
        }
        .foregroundStyle(Color.ink)
        .contentShape(.rect)
        .onTapGesture { model.startSet(topic) }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityHint("Starts five questions")
    }

    /// Leaves room for Start above the tab bar on a small iPhone.
    private var letterHeight: CGFloat {
        guard !typeSize.isAccessibilitySize else { return 180 }
        return min(max(height * 0.35, Self.letterHeight.lowerBound), Self.letterHeight.upperBound)
    }

    private var pageTicks: some View {
        HStack(spacing: 6) {
            ForEach(Topic.allCases) { one in
                let isShown = one == (topic ?? suggested)
                Capsule()
                    .fill(isShown ? Color.mark : .ink.opacity(0.18))
                    .frame(width: isShown ? 28 : 5, height: 5)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 24)
        .springs(on: topic)
        .accessibilityHidden(true)
    }

    private func resume(_ session: PracticeSession) -> some View {
        let item = session.currentStep.flatMap { model.catalog[$0.itemID] }
        return Button { model.resume(session.id) } label: {
            HStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Resume").font(.title2.weight(.semibold))
                    Text(verbatim: "\(session.title), \(session.progressLabel)").foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                if let shown = item?.displayedArabic { LetterView(text: shown).frame(width: 96, height: 72) }
            }
            .foregroundStyle(Color.ink)
            .card()
        }
        .buttonStyle(PressStyle())
    }

    @ViewBuilder
    private var review: some View {
        let due = model.state.review.due(on: model.today).compactMap { model.catalog[$0] }
        if due.isEmpty {
            VStack(alignment: .leading, spacing: 4) {
                Text("Review").font(.title2.weight(.semibold))
                Text(verbatim: model.state.review.emptyMessage(today: model.today)).foregroundStyle(.secondary)
            }
            .foregroundStyle(Color.ink)
            .card()
            .accessibilityElement(children: .combine)
        } else {
            Button { model.startReview() } label: {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(verbatim: "\(due.count) to review").display(30)
                        Text(due.count > SetPlanner.setSize ? "This does five" : "Takes a minute or two")
                    }
                    Spacer(minLength: 0)
                    ForEach(due.filter(\.isFragment).prefix(2)) { item in
                        LetterView(text: item.arabic, ink: .inkOnMark, mark: .white).frame(width: 56, height: 64)
                    }
                    .accessibilityHidden(true)
                }
                .foregroundStyle(Color.inkOnMark)
                .card(.mark)
            }
            .buttonStyle(PressStyle())
        }
    }

    private var met: some View {
        let states = model.state.review.states
        return NavigationLink { LearningProgressView() } label: {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .firstTextBaseline) {
                    Text("Readings met").font(.title2.weight(.semibold))
                    Spacer(minLength: 8)
                    Text(verbatim: "\(model.catalog.items.filter { states[$0.id] != nil }.count) of \(model.catalog.items.count)")
                        .foregroundStyle(.secondary)
                }
                TickProgress(
                    count: model.catalog.items.filter { states[$0.id] != nil }.count, total: model.catalog.items.count
                )
            }
            .foregroundStyle(Color.ink)
            .card()
        }
        .buttonStyle(PressStyle())
        .accessibilityHint("Opens your progress")
    }

    @ToolbarContentBuilder
    private var bar: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            Button { model.isSidebarOpen = true } label: { MenuGlyph() }
                .accessibilityLabel("History")
                .accessibilityFocused($isHistoryFocused)
        }
        ToolbarItem(placement: .topBarTrailing) {
            Button("New set", systemImage: "square.and.pencil") { model.startSet(topic ?? suggested) }
        }
        ToolbarItem(placement: .topBarTrailing) {
            Menu("More", systemImage: "ellipsis") {
                Button("Choose a lesson", systemImage: "book") { model.sheet = .topics }
                Button("Private practice", systemImage: "eye.slash") {
                    model.startSet(topic ?? suggested, isPrivate: true)
                }
                Button("Tools", systemImage: "plus.circle") { model.sheet = .plus }
                Button("Settings", systemImage: "gearshape") { model.sheet = .settings }
            }
        }
    }
}

extension ReviewBook {
    func emptyMessage(today: LocalDay) -> String {
        guard let nextDue else { return "Nothing yet. What you practise comes back here the next day." }
        if nextDue == today.adding(days: 1) { return "Nothing today. The next ones are due tomorrow." }
        return "Nothing today. The next ones are due on \(nextDue.formatted)."
    }
}

extension LocalDay {
    var formatted: String {
        let parts = DateComponents(calendar: Calendar(identifier: .gregorian), year: year, month: month, day: day)
        guard let date = parts.date else { return "\(day)/\(month)" }
        return date.formatted(.dateTime.day().month(.wide).locale(Locale(identifier: "en")))
    }
}
