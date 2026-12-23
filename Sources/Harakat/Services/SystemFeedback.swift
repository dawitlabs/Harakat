import UIKit

enum SystemFeedback: String, CaseIterable, Identifiable {
    case selection, soft, light, medium, rigid, heavy, success, warning, error

    var id: String { rawValue }
    var title: String { rawValue.prefix(1).uppercased() + rawValue.dropFirst() }

    var detail: String {
        switch self {
        case .selection: "A value changed"
        case .soft: "A soft material"
        case .light: "A small object"
        case .medium: "A medium object"
        case .rigid: "A hard material"
        case .heavy: "A large object"
        case .success: "Something worked"
        case .warning: "Something needs care"
        case .error: "Something failed"
        }
    }

    func play() {
        switch self {
        case .selection: UISelectionFeedbackGenerator().selectionChanged()
        case .soft: UIImpactFeedbackGenerator(style: .soft).impactOccurred()
        case .light: UIImpactFeedbackGenerator(style: .light).impactOccurred()
        case .medium: UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        case .rigid: UIImpactFeedbackGenerator(style: .rigid).impactOccurred()
        case .heavy: UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
        case .success: UINotificationFeedbackGenerator().notificationOccurred(.success)
        case .warning: UINotificationFeedbackGenerator().notificationOccurred(.warning)
        case .error: UINotificationFeedbackGenerator().notificationOccurred(.error)
        }
    }
}
