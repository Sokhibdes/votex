import CTinyASR
import Foundation

/// Nutq tili: qaysi model fayli va undagi qaysi til kodlari ishlatiladi.
enum SpeechMode: String, Codable, CaseIterable {
    case uzLatin, uzMixed, uzNewLatin, uzCyrillic, ruEn

    var title: String {
        switch self {
        case .uzLatin: return "O'zbekcha (o', g', sh, ch)"
        case .uzMixed: return "O'zbekcha + ruscha so'zlar kirillda"
        case .uzNewLatin: return "O'zbekcha, yangi alifbo (ö, ğ, ş, ç)"
        case .uzCyrillic: return "Ўзбекча, кирилл"
        case .ruEn: return "Русский / English"
        }
    }

    var short: String {
        switch self {
        case .uzLatin: return "O'zbekcha"
        case .uzMixed: return "O'zbekcha + ruscha"
        case .uzNewLatin: return "O'zbekcha, yangi alifbo"
        case .uzCyrillic: return "Ўзбекча"
        case .ruEn: return "Русский / English"
        }
    }

    var model: String { self == .ruEn ? "en-ru-uk" : "uz" }

    var langs: String {
        switch self {
        case .uzLatin, .uzNewLatin: return "uz-Latn"
        case .uzMixed: return "uz-Latin-Russian"
        case .uzCyrillic: return "uz-Cyrl"
        case .ruEn: return "ru,en"
        }
    }

    func format(_ text: String) -> String {
        self == .uzLatin || self == .uzMixed ? Alphabet.toCommonLatin(text) : text
    }
}

enum Alphabet {
    private static let map: [Character: String] = [
        "ş": "sh", "ç": "ch", "ğ": "g'", "ö": "o'", "Ş": "Sh", "Ç": "Ch", "Ğ": "G'", "Ö": "O'", "ʼ": "'",
    ]

    /// Model yangi lotin alifbosida yozadi; kundalik yozuvga o'tkazamiz (ş → sh, ö → o').
    static func toCommonLatin(_ text: String) -> String {
        let chars = Array(text.precomposedStringWithCanonicalMapping)
        var out = ""
        for (i, c) in chars.enumerated() {
            guard let r = map[c] else { out.append(c); continue }
            let nextUpper = i + 1 < chars.count && chars[i + 1].isUppercase
            let prevUpper = i > 0 && chars[i - 1].isUppercase
            let atEnd = i + 1 >= chars.count || !chars[i + 1].isLetter
            out += c.isUppercase && (nextUpper || (prevUpper && atEnd)) ? r.uppercased() : r
        }
        return out
    }
}

struct RecognizerError: Error, CustomStringConvertible { let description: String }

/// TinyASR ustidagi qobiq. Hamma metodlar bitta navbatdan (`queue`) chaqirilishi shart.
final class Recognizer {
    let queue = DispatchQueue(label: "ovoz.asr", qos: .userInteractive)
    private let modelsDir: URL
    /// Yuklangan modellar: ikkinchi til tugmasi bosilganda qayta yuklanmaydi.
    private var loaded: [String: OpaquePointer] = [:]
    private var models: OpaquePointer?
    /// Dvigatelning tejamkor rejimi: yuklama deyarli ikki barobar kam, matn gap o'rtasida biroz siyrakroq yangilanadi.
    var eco = true
    private var session: OpaquePointer?
    private var committed = ""

    init(modelsDir: URL) { self.modelsDir = modelsDir }

    var languages: [String] {
        (0..<tinyasr_lang_count(models)).compactMap { tinyasr_lang(models, $0).map { String(cString: $0) } }
    }

    func load(_ name: String) throws {
        if let m = loaded[name] { models = m; return }
        let asr = try Data(contentsOf: modelsDir.appendingPathComponent("\(name).tzf"), options: .mappedIfSafe)
        let vad = try Data(contentsOf: modelsDir.appendingPathComponent("silero_vad.onnx"))
        var err = [CChar](repeating: 0, count: 512)
        let new = asr.withUnsafeBytes { a in
            vad.withUnsafeBytes { v in
                tinyasr_load(a.bindMemory(to: UInt8.self).baseAddress, a.count,
                             v.bindMemory(to: UInt8.self).baseAddress, v.count, &err, err.count)
            }
        }
        guard let new else { throw RecognizerError(description: String(cString: err)) }
        loaded[name] = new
        models = new
        tinyasr_set_threads(new, 4)
    }

    func begin(_ mode: SpeechMode) throws {
        cancel()
        try load(mode.model)
        session = tinyasr_session_new(models, mode.langs, nil, nil, 0, eco ? 1 : 0)
        if session == nil { throw RecognizerError(description: "Sessiya ochilmadi") }
    }

    /// Ovoz bo'lagini beradi va hozirgacha eshitilgan matnni qaytaradi.
    func push(_ pcm: [Float]) -> String? {
        guard let session, let json = tinyasr_session_push(session, pcm, pcm.count) else { return nil }
        return apply(json)
    }

    func finish() -> String {
        defer { cancel() }
        guard let session, let json = tinyasr_session_finish(session) else { return "" }
        _ = apply(json)
        return committed.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    func cancel() {
        tinyasr_session_free(session)
        session = nil
        committed = ""
    }

    /// Xotirani bo'shatadi. Keyingi `begin` modelni qayta yuklaydi.
    func unload() {
        guard session == nil else { return }
        loaded.values.forEach { tinyasr_free($0) }
        (loaded, models) = ([:], nil)
    }

    private func apply(_ json: UnsafePointer<CChar>) -> String? {
        let data = Data(bytes: json, count: strlen(json))
        guard let events = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]], !events.isEmpty
        else { return nil }
        var preview: String?
        for e in events {
            switch e["type"] as? String {
            case "commit":
                Self.append(e["words"], to: &committed)
                preview = committed
            case "replace":
                committed = ""
                Self.append(e["words"], to: &committed)
                preview = committed
            case "partial":
                var live = committed
                Self.append(e["open"], to: &live)
                Self.append(e["tail"], to: &live)
                preview = live
            default: break
            }
        }
        return preview
    }

    private static func append(_ words: Any?, to text: inout String) {
        for w in words as? [[String: Any]] ?? [] {
            guard let t = w["text"] as? String else { continue }
            if !text.isEmpty && w["join"] as? Bool != true { text += " " }
            text += t
        }
    }
}
