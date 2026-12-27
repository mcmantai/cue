import Foundation

/// Works out sums such as "18*24" or "(3 + 4) / 2".
enum Sums {
    /// What `text` comes to, or nil when it isn't a whole sum. A number on its own isn't one. `decimal` is what
    /// this Mac writes before the decimals, "." or ",".
    static func answer(_ text: String, decimal: String = ".") -> String? {
        var text = text.trimmed
        if text.hasSuffix("=") { text.removeLast() }
        guard text.utf8.count <= 200 else { return nil }
        var sum = Sum(Array(text.filter { !$0.isWhitespace }), decimal: decimal == "," ? "," : ".")
        guard let value = sum.terms(), sum.done, sum.worked else { return nil }
        return write(value, sum.decimal)
    }

    /// With up to ten decimals, or as many digits when it is smaller than one. Nothing too long to be shown whole.
    private static func write(_ value: Decimal, _ decimal: Character) -> String? {
        var value = value, out = Decimal()
        let size = abs(value)
        guard size < Decimal(sign: .plus, exponent: 30, significand: 1) else { return nil }
        var places = 10
        if size > 0 { while places < 30 && size < Decimal(sign: .plus, exponent: 9 - places, significand: 1) { places += 1 } }
        NSDecimalRound(&out, &value, places, .plain)
        return "\(out)".replacingOccurrences(of: ".", with: String(decimal))
    }

    /// Reads a sum from left to right. Each part answers nil when what is there makes no sense.
    private struct Sum {
        let text: [Character], decimal: Character
        var at = 0
        /// Whether there was anything to work out.
        var worked = false

        init(_ text: [Character], decimal: Character) { self.text = text; self.decimal = decimal }

        var done: Bool { at == text.count }

        private mutating func take(_ any: String) -> Bool {
            guard at < text.count && any.contains(text[at]) else { return false }
            at += 1
            return true
        }

        /// Too large a number is none.
        private func sane(_ d: Decimal) -> Decimal? { d.isNaN || d.isInfinite ? nil : d }

        mutating func terms() -> Decimal? {
            guard var left = factors()?.value else { return nil }
            while true {
                let plus = take("+")
                guard plus || take("-−–") else { return left }
                guard let right = factors() else { return nil }
                worked = true
                // As on a calculator, 200 + 10% is 220.
                let by = right.percent ? left * right.value : right.value
                guard let next = sane(plus ? left + by : left - by) else { return nil }
                left = next
            }
        }

        /// `percent` when it is nothing but a percentage.
        private mutating func factors() -> (value: Decimal, percent: Bool)? {
            guard var left = signed() else { return nil }
            while true {
                let times = take("*×xX")
                guard times || take("/÷") else { return left }
                guard let right = signed()?.value, times || right != 0 else { return nil }
                worked = true
                guard let next = sane(times ? left.value * right : left.value / right) else { return nil }
                left = (next, false)
            }
        }

        private mutating func signed() -> (value: Decimal, percent: Bool)? {
            if take("-−–") { return signed().map { (-$0.value, $0.percent) } }
            if take("+") { return signed() }
            guard var value = power() else { return nil }
            guard take("%") else { return (value, false) }
            worked = true
            value /= 100
            return (value, true)
        }

        private mutating func power() -> Decimal? {
            guard let base = single() else { return nil }
            guard take("^") else { return base }
            // 2^3^2 is 2^9, and 2^-1 is a half.
            var minus = false
            while take("-−–") { minus.toggle() }
            guard let size = power() else { return nil }
            worked = true
            return raise(base, minus ? -size : size)
        }

        private func raise(_ base: Decimal, _ by: Decimal) -> Decimal? {
            let n = NSDecimalNumber(decimal: by).doubleValue
            guard abs(n) <= 1000 else { return nil }
            if n != n.rounded() {
                let d = pow(NSDecimalNumber(decimal: base).doubleValue, n)
                return d.isFinite && abs(d) < 1e30 ? sane(Decimal(d)) : nil
            }
            if n < 0 && base == 0 { return nil }
            var out = Decimal(1)
            for _ in 0..<Int(abs(n)) {
                guard let next = sane(out * base) else { return nil }
                out = next
            }
            return n < 0 ? (out == 0 ? nil : sane(1 / out)) : out
        }

        private mutating func single() -> Decimal? {
            guard take("(") else { return number() }
            guard let value = terms(), take(")") else { return nil }
            return value
        }

        /// The other mark, "," or ".", may only be between thousands, so that 1,5 is never taken for 15.
        private mutating func number() -> Decimal? {
            let group: Character = decimal == "." ? "," : "."
            var whole = [digits()]
            while at < text.count && text[at] == group { at += 1; whole.append(digits()) }
            if whole.count > 1 && !((1...3).contains(whole[0].count) && whole.dropFirst().allSatisfy { $0.count == 3 }) { return nil }
            var part = ""
            if at < text.count && text[at] == decimal { at += 1; part = digits() }
            let all = whole.joined()
            guard all.count + part.count <= 30, !(all + part).isEmpty else { return nil }
            return Decimal(string: "\(all.isEmpty ? "0" : all).\(part.isEmpty ? "0" : part)", locale: Locale(identifier: "en_US_POSIX"))
        }

        private mutating func digits() -> String {
            let from = at
            while at < text.count && ("0"..."9").contains(text[at]) { at += 1 }
            return String(text[from..<at])
        }
    }
}
