import Foundation

/// Where to look for what isn't an app. Cue itself sends nothing: the browser opens the page.
public enum Engine: String, Codable, CaseIterable, Sendable {
    case google = "Google", duck = "DuckDuckGo", bing = "Bing", off = "Off"

    /// The page with the results for `text`.
    func url(_ text: String) -> URL? {
        let page: String
        switch self {
        case .google: page = "https://www.google.com/search?q="
        case .duck: page = "https://duckduckgo.com/?q="
        case .bing: page = "https://www.bing.com/search?q="
        case .off: return nil
        }
        // Only what is always safe stays as it is: a "+" would come out as a space.
        let safe = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-._~")
        return text.addingPercentEncoding(withAllowedCharacters: safe).flatMap { URL(string: page + $0) }
    }
}
