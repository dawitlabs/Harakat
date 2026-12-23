import HarakatCore
import HarakatShared
import SwiftUI

struct RecipeLibraryView: View {
    @Environment(AppModel.self) private var model
    @State private var editing: HapticRecipe?
    @State private var export: HapticDocument?
    @State private var exportName = ""
    @State private var isImporting = false
    @State private var problem: String?
    @State private var confirmsRestore = false

    var body: some View {
        List {
            let favourites = model.state.favouriteRecipes.compactMap { model.state.recipe($0) }
            if !favourites.isEmpty {
                Section("Favourites") { ForEach(favourites) { row($0) } }
            }
            Section("Yours") {
                if model.state.recipes.isEmpty {
                    Text("Save one from the touch pad, the effect maker or the composer.").foregroundStyle(.secondary)
                }
                ForEach(model.state.recipes) { row($0) }
                Button("Import a haptic file", systemImage: "square.and.arrow.down") { isImporting = true }
            }
            Section("Built in") { ForEach(FactoryRecipes.all) { row($0) } }
            Section {
                Button("Restore built-in choices", systemImage: "arrow.counterclockwise") { confirmsRestore = true }
            } footer: {
                Text("Built-in recipes never change. Editing one makes a copy.")
            }
        }
        .labScreen("Recipes")
        .navigationDestination(item: $editing) { ComposerView(recipe: $0) }
        .fileExporter(
            isPresented: Binding { export != nil } set: { if !$0 { export = nil } },
            document: export, contentType: .ahap, defaultFilename: exportName
        ) { result in
            export = nil
            if case .failure = result { problem = "The file wasn’t saved. Check that there’s space, then export it again." }
        }
        .fileImporter(isPresented: $isImporting, allowedContentTypes: [.ahap, .json]) { result in
            switch result {
            case .success(let url): read(url)
            case .failure: problem = "That file couldn’t be opened. Choose another one."
            }
        }
        .alert("Haptic file", isPresented: Binding { problem != nil } set: { if !$0 { problem = nil } }) {
            Button("OK") { problem = nil }
        } message: {
            Text(verbatim: problem ?? "")
        }
        .confirmationDialog("Restore built-in choices?", isPresented: $confirmsRestore, titleVisibility: .visible) {
            Button("Restore") {
                model.updatePreferences {
                    $0.lessonHaptics = LessonHaptics()
                    $0.soundLensRecipe = nil
                    $0.rhythmStyle = Preferences().rhythmStyle
                }
            }
        } message: {
            Text("Lessons and Sound Lens go back to how they first felt. Your own recipes stay.")
        }
    }

    private func row(_ recipe: HapticRecipe) -> some View {
        Button { model.lab.play(LabStep(id: recipe.id, label: recipe.name, pattern: recipe.pattern)) } label: {
            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: recipe.name)
                    if !recipe.note.isEmpty {
                        Text(verbatim: recipe.note).font(.subheadline).foregroundStyle(.secondary)
                    }
                }
                Spacer(minLength: 8)
                PatternShape(pattern: recipe.pattern).frame(width: 72, height: 32)
                Image(systemName: model.lab.run?.id == recipe.id ? "hand.tap.fill" : "play").foregroundStyle(Color.harakatAccent)
            }
            .frame(minHeight: Space.hitTarget)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "Play \(recipe.name). \(recipe.note)"))
        .accessibilityAddTraits(.isButton)
        .contextMenu { actions(recipe) }
        .swipeActions(edge: .trailing) {
            if !recipe.isFactory {
                Button("Delete", systemImage: "trash") { model.deleteRecipe(recipe.id) }.tint(.red)
            }
            Button("Edit", systemImage: "slider.horizontal.3") { editing = recipe }.tint(.harakatAccent)
        }
        .swipeActions(edge: .leading) { favouriteButton(recipe).tint(.harakatAccent) }
    }

    @ViewBuilder
    private func actions(_ recipe: HapticRecipe) -> some View {
        Button(recipe.isFactory ? "Edit a copy" : "Edit", systemImage: "slider.horizontal.3") { editing = recipe }
        favouriteButton(recipe)
        Button("Duplicate", systemImage: "plus.square.on.square") {
            model.saveRecipe(recipe.duplicated(), beats: model.state.recipeBeats[recipe.id] ?? [])
        }
        Button("Use as A", systemImage: "a.circle") { model.lab.versionA = recipe }
        Button("Use as B", systemImage: "b.circle") { model.lab.versionB = recipe }
        if SoundRhythm.Texture(recipe.pattern) != nil {
            Button("Use in Sound Lens", systemImage: "waveform") {
                model.updatePreferences { $0.soundLensRecipe = recipe.id }
            }
        }
        Button("Export", systemImage: "square.and.arrow.up") { share(recipe) }
        if !recipe.isFactory {
            Button("Delete", systemImage: "trash", role: .destructive) { model.deleteRecipe(recipe.id) }
        }
    }

    private func favouriteButton(_ recipe: HapticRecipe) -> some View {
        let isFavourite = model.state.favouriteRecipes.contains(recipe.id)
        return Button(isFavourite ? "Remove favourite" : "Favourite", systemImage: isFavourite ? "star.slash" : "star") {
            model.updateState { state in
                if isFavourite {
                    state.favouriteRecipes.removeAll { $0 == recipe.id }
                } else {
                    state.favouriteRecipes.append(recipe.id)
                }
            }
        }
    }

    private func share(_ recipe: HapticRecipe) {
        do {
            exportName = recipe.name
            export = HapticDocument(data: try HapticFile.export(recipe.pattern, name: recipe.name))
        } catch let error as HapticFileProblem {
            problem = error.guidance
        } catch {
            problem = "This recipe can’t be exported. Open it in the composer and check its events."
        }
    }

    private func read(_ url: URL) {
        let isScoped = url.startAccessingSecurityScopedResource()
        defer { if isScoped { url.stopAccessingSecurityScopedResource() } }
        do {
            let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
            guard size <= HapticLimits.maximumFileBytes else { throw HapticFileProblem.tooLarge(size) }
            let pattern = try HapticFile.read(Data(contentsOf: url))
            let recipe = HapticRecipe(name: url.deletingPathExtension().lastPathComponent, pattern: pattern, note: "Imported")
            model.saveRecipe(recipe)
        } catch let error as HapticFileProblem {
            problem = error.guidance
        } catch {
            problem = "That file couldn’t be read. Choose another one."
        }
    }
}
