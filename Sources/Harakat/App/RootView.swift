import HarakatCore
import HarakatShared
import SwiftUI
import UIKit

struct RootView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        Group {
            switch model.launch {
            case .loading: Color.ground.ignoresSafeArea()
            case .ready: MainView()
            case .blocked(let title, let message):
                ContentUnavailableView(title, systemImage: "externaldrive.badge.exclamationmark", description: Text(verbatim: message))
            }
        }
        .tint(.ink)
        .toggleStyle(MarkToggleStyle())
        .preferredColorScheme(model.preferences.appearance.colorScheme)
        .environment(\.layoutDirection, .leftToRight)
        .environment(\.locale, Locale(identifier: "en"))
        .task { await model.load() }
        .onOpenURL { AppLink($0).map(model.follow) }
        .onChange(of: scenePhase) { _, phase in
            guard phase != .active else { return model.shareProgress() }
            model.stopSensoryOutput()
            model.recorder.stopRecording()
            model.lab.frames.stop()
            if phase == .background { saveInBackground() }
        }
    }

    private func saveInBackground() {
        let application = UIApplication.shared
        let task = application.beginBackgroundTask()
        Task {
            await model.finishSaving()
            application.endBackgroundTask(task)
        }
    }
}

struct MainView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        SidebarContainer(isOpen: $model.isSidebarOpen, allowsEdgeSwipe: model.tab == .home && !model.isPractising) {
            tabs
        } sidebar: {
            SidebarView()
        }
        .sheet(item: $model.sheet) { SheetContent(sheet: $0) }
        .modifier(SessionDialogs())
        .modifier(SaveProblemBanner())
        .alert("Progress recovered", isPresented: recoveryShown) {
            Button("Continue") { model.recoveryMessage = nil }
        } message: {
            Text(verbatim: model.recoveryMessage ?? "")
        }
    }

    private var recoveryShown: Binding<Bool> {
        Binding { model.recoveryMessage != nil } set: { if !$0 { model.recoveryMessage = nil } }
    }

    private var tabs: some View {
        @Bindable var model = model
        return TabView(selection: $model.tab) {
            HomeTab()
                .tabItem { Label("Home", systemImage: "house") }
                .tag(AppModel.Tab.home)
            ForEach(model.preferences.pinned) { destination in
                NavigationStack { DestinationView(destination: destination) }
                    .tabItem { Label(destination.title, systemImage: destination.symbol) }
                    .tag(AppModel.Tab.destination(destination))
            }
            MoreView()
                .tabItem { Label("More", systemImage: "ellipsis") }
                .tag(AppModel.Tab.more)
        }
    }
}

struct HomeTab: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        NavigationStack {
            if model.isPractising, model.session != nil {
                LetterLessonView(model: model)
                    .toolbar(.hidden, for: .tabBar)
            } else {
                HomeView()
            }
        }
    }
}

struct DestinationView: View {
    let destination: Destination

    var body: some View {
        switch destination {
        case .lessons: LessonsView()
        case .saved: SavedView()
        case .review: ReviewView()
        case .pronunciation: PronunciationView()
        case .progress: LearningProgressView()
        case .hapticsLab: HapticsLabView()
        }
    }
}

struct SheetContent: View {
    let sheet: AppModel.Sheet

    var body: some View {
        content.toggleStyle(MarkToggleStyle())
    }

    @ViewBuilder
    private var content: some View {
        switch sheet {
        case .topics: TopicPicker()
        case .plus: PlusTray()
        case .listening: SheetStack { ListeningView() }
        case .settings: SettingsView()
        case .letterChart: SheetStack { LetterChartView() }
        case .savedPicker: SavedPicker()
        case .pasteWord: ImportTextView(source: .paste)
        case .importText: ImportTextView(source: .file)
        case .scan: ScanWordView()
        case .recorder: RecorderView()
        case .romanisationKey: SheetStack { RomanisationKeyView() }
        case .answers: AnswersView()
        case .lens(let first, let second, let hides): SoundLensView(first: first, second: second, hidesFirstSound: hides)
        case .addToNotebook(let item, let session): NotebookPicker(itemID: item, sessionID: session)
        case .report(let item): ReportIssueView(itemID: item)
        case .example(let item): SheetStack { ExampleView(itemID: item) }
        }
    }
}

struct SheetStack<Content: View>: View {
    @Environment(\.dismiss) private var dismiss
    @ViewBuilder let content: Content

    var body: some View {
        NavigationStack {
            content.toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
    }
}
