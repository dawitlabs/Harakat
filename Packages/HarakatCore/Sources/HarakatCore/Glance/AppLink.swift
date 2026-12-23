import Foundation

/// Where a widget or a notification leads. The address is only ever handed to Harakat itself, so no URL scheme is registered.
public enum AppLink: Equatable, Sendable {
    case review(first: String?)
    case answer(itemID: String, choiceID: String)

    private static let scheme = "harakat"

    public init?(_ url: URL) {
        guard url.scheme == Self.scheme, let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return nil }
        let values = Dictionary(parts.queryItems?.map { ($0.name, $0.value ?? "") } ?? [], uniquingKeysWith: { first, _ in first })
        switch parts.host {
        case "review": self = .review(first: values["item"])
        case "answer":
            guard let item = values["item"], let choice = values["choice"] else { return nil }
            self = .answer(itemID: item, choiceID: choice)
        default: return nil
        }
    }

    public var url: URL? {
        var parts = URLComponents()
        parts.scheme = Self.scheme
        switch self {
        case .review(let first):
            parts.host = "review"
            parts.queryItems = first.map { [URLQueryItem(name: "item", value: $0)] }
        case .answer(let item, let choice):
            parts.host = "answer"
            parts.queryItems = [URLQueryItem(name: "item", value: item), URLQueryItem(name: "choice", value: choice)]
        }
        return parts.url
    }
}
