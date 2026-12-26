import Foundation

/// Reading what a GitHub release says about itself.
public enum Release {
    /// The numbers in a version such as "0.10.2", or nothing when it is anything else.
    private static func parts(_ v: String) -> [UInt]? {
        let all = v.split(separator: ".", omittingEmptySubsequences: false).map { $0.allSatisfy(\.isNumber) ? UInt($0) : nil }
        return all.contains(nil) ? nil : all.compactMap { $0 }
    }

    /// Whether version `a` comes after `b`. False when either can't be read.
    public static func newer(_ a: String, than b: String) -> Bool {
        guard let x = parts(a), let y = parts(b) else { return false }
        for i in 0..<max(x.count, y.count) {
            let p = i < x.count ? x[i] : 0, q = i < y.count ? y[i] : 0
            if p != q { return p > q }
        }
        return false
    }

    /// A line of the notes, without its Markdown.
    public struct Part: Equatable, Sendable {
        public enum Kind: Sendable { case text, heading, bullet }
        public var kind: Kind
        public var text: String
    }

    /// The notes line by line, without links and what GitHub adds itself.
    public static func read(_ body: String) -> [Part] {
        body.split(whereSeparator: \.isNewline).compactMap { raw in
            var t = String(raw).trimmed
            if t.hasPrefix("<!--") || t.hasPrefix("**Full Changelog**") { return nil }
            var kind = Part.Kind.text
            if t.hasPrefix("#") {
                kind = .heading
                t = String(t.drop { $0 == "#" }).trimmed
            } else if t.hasPrefix("* ") || t.hasPrefix("- ") {
                kind = .bullet
                t = String(t.dropFirst(2)).trimmed
            }
            // "Faster search by @someone in https://…"
            if let by = t.range(of: " by @", options: .backwards), t[by.lowerBound...].contains(" in https://") { t = String(t[..<by.lowerBound]) }
            // "[text](address)" as "text".
            t = t.replacing(/\[(.*?)\]\(.*?\)/) { $0.1 }
            t = t.replacing("**", with: "").replacing("`", with: "")
            return t.isEmpty ? nil : Part(kind: kind, text: t)
        }
    }
}
