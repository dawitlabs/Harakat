public enum SpokenForm {
    private static let extraNames: [String: String] = [
        "أ": "alif carrying hamzah above", "إ": "alif carrying hamzah below", "آ": "alif with maddah",
        "ٱ": "joining alif", "ء": "hamzah", "ؤ": "wāw carrying hamzah", "ئ": "yāʾ carrying hamzah",
        "ة": "tāʾ marbūṭah", "ى": "alif maqṣūrah", " ": "space",
    ]

    public static func describe(_ arabic: String) -> String {
        Arabic.clusters(in: arabic).map(describe).joined(separator: ", ")
    }

    private static func describe(_ cluster: ArabicCluster) -> String {
        let letter = String(cluster.base)
        let name = LetterChart.letters.first { $0.character == letter }?.name ?? extraNames[letter] ?? letter
        var shapes: [String] = []
        if cluster.has(.shaddah) { shapes.append("a small w shape") }
        if cluster.has(.fathah) { shapes.append("a stroke above") }
        if cluster.has(.kasrah) { shapes.append("a stroke below") }
        if cluster.has(.dammah) { shapes.append("a curl above") }
        if cluster.has(.sukun) { shapes.append("a small circle above") }
        return shapes.isEmpty ? name : "\(name) with \(shapes.joined(separator: " and "))"
    }
}
