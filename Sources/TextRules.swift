import Foundation

/// Tanilgan matnni yozishdan oldin tayyorlaydi: ortiqcha tovushlar, buyruqlar, tayyor matnlar, lug'at, bosh harf va nuqta.
struct TextRules {
    var removeFillers = true
    var commands = true
    var capitalize = true
    var finalDot = true
    /// Nuqta bo'lmasa, qo'yadi (rasmiy uslub).
    var forceDot = false
    var snippets: [Replacement] = []
    var dictionary: [Replacement] = []

    init(_ s: Settings, style: AppRule.Style? = nil, snippets: [Replacement] = [], dictionary: [Replacement] = []) {
        (removeFillers, commands, capitalize, finalDot) = (s.removeFillers, s.commands, s.capitalize, s.finalDot)
        (self.snippets, self.dictionary) = (snippets, dictionary)
        switch style {
        case .free: finalDot = false
        case .formal: (capitalize, finalDot, forceDot) = (true, true, true)
        case .exact: (removeFillers, commands, capitalize, finalDot, self.snippets) = (false, false, true, true, [])
        case nil: break
        }
    }

    private static let start = "(?<![\\p{L}\\p{N}'])", end = "(?![\\p{L}\\p{N}'])"

    private static func re(_ p: String) -> NSRegularExpression { try! NSRegularExpression(pattern: p, options: .caseInsensitive) }
    private static let fillers = re("\(start)(?:e{2,}m*|э{2,}м*|h+m+|хм+|m{3,}|м{3,}|a{3,}|а{3,}|uh+m*|um+)\(end)[,.…]*\\s*")
    private static let paragraph = re("[\\s,]*\(start)(?:yangi xatboshi|xatboshi|янги хатбоши|хатбоши|новый абзац|new paragraph)\(end)[\\s.,!?;:]*")
    private static let newline = re("[\\s,]*\(start)(?:yangi qator|янги қатор|новая строка|с новой строки|new line)\(end)[\\s.,!?;:]*")

    func apply(_ raw: String) -> String {
        var t = raw
        if removeFillers { t = Self.dropFillers(t) }
        // Butun gap tayyor matnning o'zi bo'lsa, unga hech narsa qo'shilmaydi.
        let bare = t.trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters)).lowercased()
        if let s = snippets.first(where: { $0.from.lowercased() == bare }) { return s.to }
        if commands {
            t = Self.replace(Self.paragraph, "\n\n", t)
            t = Self.replace(Self.newline, "\n", t)
            t = t.trimmingCharacters(in: CharacterSet(charactersIn: " "))
            t = Self.upper(t, after: "\n\\s*")
        }
        if !finalDot, t.hasSuffix("."), !t.hasSuffix("..") { t.removeLast() }
        if forceDot, let c = t.last, c.isLetter || c.isNumber { t += "." }
        if capitalize { t = Self.upper(t, after: "^\\s*") } else { t = Self.lowerFirst(t) }
        t = Self.apply(dictionary, to: t)
        for s in snippets {
            let p = s.from.split(separator: " ").map { NSRegularExpression.escapedPattern(for: String($0)) }.joined(separator: "[\\s,]+")
            t = Self.replace(Self.re(Self.start + p + Self.end), NSRegularExpression.escapedTemplate(for: s.to), t)
        }
        return t
    }

    /// Gapirayotganda ko'rsatiladigan matn.
    func live(_ raw: String) -> String {
        Self.apply(dictionary, to: removeFillers ? Self.dropFillers(raw) : raw)
    }

    private static func replace(_ re: NSRegularExpression, _ with: String, _ t: String) -> String {
        re.stringByReplacingMatches(in: t, range: NSRange(t.startIndex..., in: t), withTemplate: with)
    }

    /// "Eee, salom" → "Salom": bosh harf keyingi so'zga o'tadi.
    private static func dropFillers(_ text: String) -> String {
        let out = NSMutableString(string: text)
        for m in fillers.matches(in: text, range: NSRange(text.startIndex..., in: text)).reversed() {
            let wasUpper = (text as NSString).substring(with: NSRange(location: m.range.location, length: 1)).first!.isUppercase
            out.deleteCharacters(in: m.range)
            if wasUpper, m.range.location < out.length {
                let r = out.rangeOfComposedCharacterSequence(at: m.range.location)
                out.replaceCharacters(in: r, with: out.substring(with: r).uppercased())
            }
        }
        return (out as String).trimmingCharacters(in: .whitespaces)
    }

    private static func upper(_ t: String, after p: String) -> String {
        let out = NSMutableString(string: t)
        for m in re("(?:\(p))\\p{Ll}").matches(in: t, range: NSRange(t.startIndex..., in: t)) {
            let r = NSRange(location: m.range.upperBound - 1, length: 1)
            out.replaceCharacters(in: r, with: out.substring(with: r).uppercased())
        }
        return out as String
    }

    /// "Salom" → "salom", lekin "AQSH" o'zgarmaydi.
    private static func lowerFirst(_ t: String) -> String {
        guard let c = t.first, c.isUppercase, !(t.dropFirst().first?.isUppercase ?? false) else { return t }
        return c.lowercased() + t.dropFirst()
    }

    /// So'z boshidan moslaydi. 4 harfdan uzun so'zlarda qo'shimcha saqlanadi: "Gitxab → GitHub" bo'lsa, "Gitxabdan" → "GitHubdan".
    private static func apply(_ list: [Replacement], to text: String) -> String {
        var text = text
        for r in list {
            let p = "(?<![\\p{L}\\p{N}])" + NSRegularExpression.escapedPattern(for: r.from) + (r.from.count < 4 ? end : "")
            text = replace(re(p), NSRegularExpression.escapedTemplate(for: r.to), text)
        }
        return text
    }
}
