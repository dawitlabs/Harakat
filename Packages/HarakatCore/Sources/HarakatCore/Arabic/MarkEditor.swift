public struct MarkEditor: Codable, Equatable, Sendable {
    public private(set) var text: String
    public private(set) var selection: Int?
    private var history: [String] = []

    private static let historyLimit = 50

    public init(text: String = "") {
        self.text = Arabic.canonical(text)
        selection = Arabic.clusters(in: text).indices.last
    }

    /// A word to mark is worked through from its first letter. Typing carries on from the last.
    public init(startingFrom text: String) {
        self.init(text: text)
        select(0)
    }

    public var clusters: [ArabicCluster] { Arabic.clusters(in: text) }
    public var canUndo: Bool { !history.isEmpty }
    public var isEmpty: Bool { text.isEmpty }

    public var selectedCluster: ArabicCluster? {
        guard let selection, clusters.indices.contains(selection) else { return nil }
        return clusters[selection]
    }

    public mutating func select(_ index: Int) {
        guard clusters.indices.contains(index) else { return }
        selection = index
    }

    public mutating func toggle(_ mark: Mark) {
        edit { cluster in cluster.has(mark) ? cluster.removing(mark) : cluster.applying(mark) }
    }

    public mutating func apply(_ mark: Mark) {
        edit { $0.applying(mark) }
    }

    public mutating func place(_ mark: Mark, on index: Int) {
        select(index)
        apply(mark)
    }

    public mutating func place(_ vowel: LongVowel, after index: Int) {
        select(index)
        insert(vowel)
    }

    public mutating func remove(_ mark: Mark) {
        edit { $0.removing(mark) }
    }

    public mutating func insert(_ letter: Unicode.Scalar) {
        guard Arabic.isLetter(letter) || letter == " " else { return }
        var next = clusters
        let position = min(selection.map { $0 + 1 } ?? next.endIndex, next.endIndex)
        next.insert(ArabicCluster(base: letter, marks: []), at: position)
        commit(next, selecting: position)
    }

    public mutating func insert(_ vowel: LongVowel) {
        insert(vowel.letter)
    }

    public mutating func deleteBackward() {
        guard let selection, clusters.indices.contains(selection) else { return }
        var next = clusters
        next.remove(at: selection)
        commit(next, selecting: next.isEmpty ? nil : max(0, selection - 1))
    }

    public mutating func replace(with newText: String) {
        let next = Arabic.clusters(in: newText)
        commit(next, selecting: next.indices.last)
    }

    public mutating func clear() {
        guard !text.isEmpty else { return }
        commit([], selecting: nil)
    }

    public mutating func undo() {
        guard let previous = history.popLast() else { return }
        text = previous
        let count = clusters.count
        selection = count == 0 ? nil : min(selection ?? count - 1, count - 1)
    }

    private mutating func edit(_ transform: (ArabicCluster) -> ArabicCluster) {
        guard let selection, clusters.indices.contains(selection) else { return }
        var next = clusters
        guard Arabic.isLetter(next[selection].base) else { return }
        next[selection] = transform(next[selection])
        commit(next, selecting: selection)
    }

    private mutating func commit(_ next: [ArabicCluster], selecting index: Int?) {
        let updated = Arabic.text(from: next)
        selection = index
        guard !updated.unicodeScalars.elementsEqual(text.unicodeScalars) else { return }
        history.append(text)
        if history.count > Self.historyLimit { history.removeFirst() }
        text = updated
    }
}
