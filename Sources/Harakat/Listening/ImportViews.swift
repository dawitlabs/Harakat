import HarakatCore
import PhotosUI
import SwiftUI
import UIKit
import UniformTypeIdentifiers
import Vision

struct ImportTextView: View {
    enum Source { case paste, file }

    @Environment(\.dismiss) private var dismiss
    let source: Source
    @State private var text = ""
    @State private var problem: String?
    @State private var picksFile = false

    var body: some View {
        NavigationStack {
            WordReview(text: $text) {
                switch source {
                case .paste:
                    PasteButton(payloadType: String.self) { strings in
                        text = strings.joined(separator: "\n")
                    }
                case .file:
                    Button("Choose a text file", systemImage: "doc.text") { picksFile = true }
                }
                if let problem { Text(verbatim: problem).font(.subheadline) }
            }
            .navigationTitle(source == .paste ? "Paste Arabic" : "Import text")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
            .fileImporter(isPresented: $picksFile, allowedContentTypes: [.plainText]) { result in
                switch result {
                case .success(let url): read(url)
                case .failure: problem = "That file couldn’t be opened. Choose another one."
                }
            }
        }
    }

    private func read(_ url: URL) {
        let isScoped = url.startAccessingSecurityScopedResource()
        defer { if isScoped { url.stopAccessingSecurityScopedResource() } }
        let size = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
        guard size <= 200_000 else {
            problem = "That file is too long. Use one under 200 KB."
            return
        }
        guard let contents = try? String(contentsOf: url, encoding: .utf8) else {
            problem = "That file isn’t plain UTF-8 text. Export it again as plain text."
            return
        }
        problem = nil
        text = contents
    }
}

struct WordReview<Header: View>: View {
    @Environment(AppModel.self) private var model
    @Binding var text: String
    @ViewBuilder let header: Header
    @State private var added: Set<String> = []

    var body: some View {
        let words = TextImport.words(in: text, catalog: model.catalog)
        List {
            Section {
                header
                TextField("Arabic text", text: $text, axis: .vertical)
                    .font(.title3)
                    .lineLimit(2...6)
                    .multilineTextAlignment(.trailing)
            } footer: {
                Text("Check the text and correct it here before you use it.")
            }
            if !text.isEmpty, words.isEmpty {
                Text("No Arabic words found. Check that the text includes Arabic letters.").foregroundStyle(.secondary)
            }
            if !words.isEmpty {
                Section {
                    ForEach(words) { word in row(word) }
                } footer: {
                    Text("Words Harakat doesn’t teach become personal notes. They aren’t graded.")
                }
            }
        }
        .groundedList()
    }

    private func row(_ word: TextImport.Word) -> some View {
        HStack {
            if let match = word.matches.first {
                NavigationLink { ExampleView(itemID: match) } label: {
                    HStack {
                        Text("In a lesson").font(.subheadline).foregroundStyle(.secondary)
                        Spacer()
                        ArabicParagraph(text: word.text)
                    }
                }
            } else {
                Button(added.contains(word.text) ? "Added" : "Add as note") {
                    model.addNote(word.text)
                    added.insert(word.text)
                }
                .disabled(added.contains(word.text))
                .buttonStyle(ChipButtonStyle())
                Spacer()
                ArabicParagraph(text: word.text)
            }
        }
    }
}

nonisolated enum WordScanner {
    static let isSupported = !arabicLanguages.isEmpty

    private static var arabicLanguages: [String] {
        let languages = (try? VNRecognizeTextRequest().supportedRecognitionLanguages()) ?? []
        return languages.filter { $0.hasPrefix("ar") }
    }

    @concurrent
    static func text(in data: Data) async throws -> String {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.recognitionLanguages = arabicLanguages
        request.usesLanguageCorrection = false
        try VNImageRequestHandler(data: data).perform([request])
        return (request.results ?? []).compactMap { $0.topCandidates(1).first?.string }.joined(separator: "\n")
    }
}

struct ScanWordView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var photo: PhotosPickerItem?
    @State private var text = ""
    @State private var problem: String?
    @State private var isReading = false
    @State private var usesCamera = false
    @State private var capture: Data?

    var body: some View {
        NavigationStack {
            WordReview(text: $text) {
                PhotosPicker("Choose a photo", selection: $photo, matching: .images)
                if UIImagePickerController.isSourceTypeAvailable(.camera) {
                    Button("Take a photo", systemImage: "camera") { usesCamera = true }
                }
                if isReading { ProgressView("Reading the photo") }
                if let problem { Text(verbatim: problem).font(.subheadline) }
                Text("Scanning often misses small vowel marks. Add them back before you rely on a word.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .navigationTitle("Scan a word")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
            .task(id: photo) {
                guard let photo else { return }
                await read { try await photo.loadTransferable(type: Data.self) }
            }
            .task(id: capture) {
                guard let capture else { return }
                await read { capture }
            }
            .fullScreenCover(isPresented: $usesCamera) {
                CameraCapture { data in
                    usesCamera = false
                    capture = data
                }
                .ignoresSafeArea()
            }
        }
    }

    private func read(_ load: () async throws -> Data?) async {
        isReading = true
        defer { isReading = false }
        do {
            guard let data = try await load() else {
                problem = "That photo couldn’t be opened. Choose another one."
                return
            }
            let found = try await WordScanner.text(in: data)
            guard !Task.isCancelled else { return }
            problem = found.isEmpty ? "No text found. Try a closer, sharper photo of one word." : nil
            text = found
        } catch {
            problem = "That photo couldn’t be read. Try a closer, sharper photo."
        }
    }
}

private struct CameraCapture: UIViewControllerRepresentable {
    let onFinish: (Data?) -> Void

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ controller: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(onFinish: onFinish) }

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        private let onFinish: (Data?) -> Void

        init(onFinish: @escaping (Data?) -> Void) { self.onFinish = onFinish }

        func imagePickerController(
            _ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]
        ) {
            onFinish((info[.originalImage] as? UIImage)?.jpegData(compressionQuality: 0.9))
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { onFinish(nil) }
    }
}
