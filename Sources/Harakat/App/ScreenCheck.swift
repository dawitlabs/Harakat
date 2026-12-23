#if DEBUG
import HarakatCore
import HarakatShared
import SwiftUI

/// Opens one screen with made-up progress in a throwaway folder, for screenshots. Saved progress is never read or written.
enum ScreenCheck: String {
    case home, lesson, item, itemAnswer, wrong, answer, build, word, write, writeLong, writeWord, type, finish, answers, compare, words, lessons, example
    case review, progress, saved, more, chart, pronunciation, lab, settings, sidebar, picker, listening

    static func model(catalog: Catalog) -> AppModel? {
        let environment = ProcessInfo.processInfo.environment
        guard let screen = environment["HARAKAT_SCREEN"].flatMap(ScreenCheck.init) else { return nil }
        let folder = URL.temporaryDirectory.appending(path: "screen-check-\(UUID().uuidString)", directoryHint: .isDirectory)
        let model = AppModel(catalog: catalog, store: FileStateStore(directory: folder), haptics: CoreHapticsEngine())
        Task {
            while model.launch == .loading { try? await Task.sleep(for: .milliseconds(50)) }
            model.updatePreferences { $0.appearance = environment["HARAKAT_DARK"] == nil ? .light : .dark }
            screen.open(in: model)
            let symbols = environment["HARAKAT_SYMBOLS"]?.split(separator: ",").map(String.init) ?? []
            let missing = symbols.filter { UIImage(systemName: $0) == nil }
            if !symbols.isEmpty { model.recoveryMessage = "\(symbols.count) checked. Missing: \(missing)" }
        }
        return model
    }

    /// Draws the app in the space a smaller iPhone has, such as 375x647.
    static var size: CGSize? {
        let sides = ProcessInfo.processInfo.environment["HARAKAT_SIZE"]?.split(separator: "x").compactMap { Double($0) } ?? []
        return sides.count == 2 ? CGSize(width: sides[0], height: sides[1]) : nil
    }

    /// Screens that are only reached by a link, opened on their own.
    static var page: AnyView? {
        let page: AnyView? = switch ProcessInfo.processInfo.environment["HARAKAT_PAGE"] {
        case "topic": AnyView(TopicDetailView(topic: .shaddah))
        case "strength": AnyView(LadderView(kind: .strength))
        case "forms": AnyView(FourFormsView())
        case "palette": AnyView(SystemPaletteView())
        case "compare": AnyView(CompareView())
        case "effect": AnyView(EffectMakerView())
        case "composer": AnyView(ComposerView(recipe: FactoryRecipes.all[0]))
        case "recipes": AnyView(RecipeLibraryView())
        case "lessonHaptics": AnyView(LessonHapticsView())
        case "diagnostics": AnyView(DiagnosticsView())
        case "sync": AnyView(SyncTestView())
        case "spring": AnyView(SpringDemoView())
        default: nil
        }
        return page.map { page in AnyView(LoadedPage(page: page)) }
    }

    private struct LoadedPage: View {
        @Environment(AppModel.self) private var model
        let page: AnyView

        var body: some View {
            NavigationStack { page }
                .tint(.ink)
                .toggleStyle(MarkToggleStyle())
                .preferredColorScheme(model.preferences.appearance == .dark ? .dark : .light)
                .task { await model.load() }
        }
    }

    private func open(in model: AppModel) {
        switch self {
        case .lesson: break
        case .wrong: model.submit(.choice("si"))
        case .answer, .answers: answerFirst(in: model)
        case .item, .itemAnswer:
            model.practise([ProcessInfo.processInfo.environment["HARAKAT_ITEM"] ?? ""], title: "One question")
            if self == .itemAnswer { answerFirst(in: model) }
        case .build: model.practise(["both.s.a"], title: "Build")
        case .word, .writeWord: model.practise(["double.darrasa"], title: "Build")
        case .write: break
        case .writeLong: model.practise(["both.s.a"], title: "Write")
        case .type: model.updateDraft { $0.mode = .typing }
        case .finish: finishSet(in: model)
        default:
            finishSet(in: model)
            for topic in [Topic.shortVowels, .longVowels, .sukun] {
                model.startSet(topic)
                finishSet(in: model)
            }
            model.catalog.items.prefix(5).forEach { model.toggleSaved($0.id) }
            model.leavePractice()
        }
        show(in: model)
    }

    private func show(in model: AppModel) {
        switch self {
        case .build, .word: model.updateDraft { $0.mode = .building }
        case .write, .writeLong, .writeWord: model.updateDraft { $0.mode = .writing }
        case .answers: model.sheet = .answers
        case .compare: model.sheet = .lens(Reading(arabic: "سَا", romanised: "sā"), Reading(arabic: "سَّ", romanised: "ssa"))
        case .words:
            model.sheet = .lens(
                Reading(arabic: "دَرَسَ", romanised: "darasa", meaning: "he studied"),
                Reading(arabic: "دَرَّسَ", romanised: "darrasa", meaning: "he taught")
            )
        case .lessons: pin(.lessons, in: model)
        case .review: pin(.review, in: model)
        case .progress: pin(.progress, in: model)
        case .saved: pin(.saved, in: model)
        case .pronunciation: pin(.pronunciation, in: model)
        case .lab: pin(.hapticsLab, in: model)
        case .more: model.tab = .more
        case .chart: model.sheet = .letterChart
        case .settings: model.sheet = .settings
        case .listening: model.sheet = .listening
        case .picker: model.sheet = .topics
        case .example: model.sheet = .example("double.s.a")
        case .sidebar: model.isSidebarOpen = true
        default: break
        }
    }

    private func pin(_ destination: Destination, in model: AppModel) {
        model.updatePreferences { $0.pinned = [destination] }
        model.tab = .destination(destination)
    }

    private func answerFirst(in model: AppModel) {
        guard let choice = model.currentItem?.correctChoice else { return }
        model.submit(.choice(choice.id))
    }

    private func finishSet(in model: AppModel) {
        var isFirst = true
        while let session = model.session, !session.isComplete, let item = model.currentItem {
            if isFirst, let miss = item.choices.first(where: { !$0.isCorrect }) { model.submit(.choice(miss.id)) }
            isFirst = false
            guard let choice = item.correctChoice else { return }
            model.submit(.choice(choice.id))
            model.advance()
        }
    }
}
#endif
