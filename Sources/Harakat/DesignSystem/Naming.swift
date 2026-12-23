import HarakatCore
import SwiftUI

extension Destination {
    var title: String {
        switch self {
        case .lessons: "Lessons"
        case .saved: "Saved"
        case .review: "Review"
        case .pronunciation: "Pronunciation"
        case .progress: "Progress"
        case .hapticsLab: "Haptics Lab"
        }
    }

    var symbol: String {
        switch self {
        case .lessons: "book"
        case .saved: "bookmark"
        case .review: "arrow.counterclockwise"
        case .pronunciation: "character.book.closed"
        case .progress: "chart.bar"
        case .hapticsLab: "hand.tap"
        }
    }
}

extension Appearance {
    var title: String {
        switch self {
        case .system: "Match iPhone"
        case .light: "Light"
        case .dark: "Dark"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}

extension Reading {
    var bars: [TimingStrip.SegmentBar] {
        segments.map { segment in
            TimingStrip.SegmentBar(
                id: segment.id, label: segment.sound, milliseconds: segment.illustrativeMilliseconds,
                isConsonant: segment.role == .consonant, isHeld: segment.isHeld, spoken: segment.spokenDescription
            )
        }
    }
}
