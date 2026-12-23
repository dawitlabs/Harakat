public struct ArabicLetter: Identifiable, Equatable, Sendable {
    public enum Family: String, Sendable { case sun, moon }

    public let character: String
    public let name: String
    public let sound: String
    public let family: Family
    public var id: String { character }
}

public enum LetterChart {
    public static let letters: [ArabicLetter] = [
        ArabicLetter(character: "ا", name: "alif", sound: "holds ā, or carries hamzah", family: .moon),
        ArabicLetter(character: "ب", name: "bāʾ", sound: "b", family: .moon),
        ArabicLetter(character: "ت", name: "tāʾ", sound: "t", family: .sun),
        ArabicLetter(character: "ث", name: "thāʾ", sound: "th, as in think", family: .sun),
        ArabicLetter(character: "ج", name: "jīm", sound: "j", family: .moon),
        ArabicLetter(character: "ح", name: "ḥāʾ", sound: "ḥ, a breathy h from the throat", family: .moon),
        ArabicLetter(character: "خ", name: "khāʾ", sound: "kh, as in loch", family: .moon),
        ArabicLetter(character: "د", name: "dāl", sound: "d", family: .sun),
        ArabicLetter(character: "ذ", name: "dhāl", sound: "dh, as in this", family: .sun),
        ArabicLetter(character: "ر", name: "rāʾ", sound: "r, lightly tapped", family: .sun),
        ArabicLetter(character: "ز", name: "zāy", sound: "z", family: .sun),
        ArabicLetter(character: "س", name: "sīn", sound: "s", family: .sun),
        ArabicLetter(character: "ش", name: "shīn", sound: "sh", family: .sun),
        ArabicLetter(character: "ص", name: "ṣād", sound: "ṣ, a heavy s", family: .sun),
        ArabicLetter(character: "ض", name: "ḍād", sound: "ḍ, a heavy d", family: .sun),
        ArabicLetter(character: "ط", name: "ṭāʾ", sound: "ṭ, a heavy t", family: .sun),
        ArabicLetter(character: "ظ", name: "ẓāʾ", sound: "ẓ, a heavy dh", family: .sun),
        ArabicLetter(character: "ع", name: "ʿayn", sound: "ʿ, squeezed in the throat", family: .moon),
        ArabicLetter(character: "غ", name: "ghayn", sound: "gh, like a gargle", family: .moon),
        ArabicLetter(character: "ف", name: "fāʾ", sound: "f", family: .moon),
        ArabicLetter(character: "ق", name: "qāf", sound: "q, a k from further back", family: .moon),
        ArabicLetter(character: "ك", name: "kāf", sound: "k", family: .moon),
        ArabicLetter(character: "ل", name: "lām", sound: "l", family: .sun),
        ArabicLetter(character: "م", name: "mīm", sound: "m", family: .moon),
        ArabicLetter(character: "ن", name: "nūn", sound: "n", family: .sun),
        ArabicLetter(character: "ه", name: "hāʾ", sound: "h", family: .moon),
        ArabicLetter(character: "و", name: "wāw", sound: "w, or holds ū", family: .moon),
        ArabicLetter(character: "ي", name: "yāʾ", sound: "y, or holds ī", family: .moon),
    ]

    public static let alifNote = """
        Alif is counted with the moon letters by convention. A word that seems to start with alif \
        really starts with hamzah, written أ or إ, and the l of al- stays clear before it.
        """
}
