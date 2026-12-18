import AppKit

/// Diktovka tugmasi: o'ng tomondagi modifikator, fn yoki F-qator. Chapdagilar kundalik ⌘C kabi amallarga xalaqit beradi.
struct KeySpec: Codable, Hashable {
    var code: UInt16

    static let rightOption = KeySpec(code: 61), rightCommand = KeySpec(code: 54), fn = KeySpec(code: 63)
    static let presets = [rightOption, rightCommand, fn]

    private static let modifiers: [UInt16: (symbol: String, name: String, bit: UInt, flag: NSEvent.ModifierFlags)] = [
        61: ("⌥", "option", 0x40, .option), 54: ("⌘", "command", 0x10, .command),
        62: ("⌃", "control", 0x2000, .control), 60: ("⇧", "shift", 0x04, .shift),
        63: ("fn", "globus", NSEvent.ModifierFlags.function.rawValue, .function),
    ]
    private static let fKeys: [UInt16: Int] = [122: 1, 120: 2, 99: 3, 118: 4, 96: 5, 97: 6, 98: 7, 100: 8, 101: 9, 109: 10, 103: 11,
                                               111: 12, 105: 13, 107: 14, 113: 15, 106: 16, 64: 17, 79: 18, 80: 19, 90: 20]

    var isAllowed: Bool { Self.modifiers[code] != nil || Self.fKeys[code] != nil }
    var isModifier: Bool { Self.modifiers[code] != nil }
    var symbol: String { Self.modifiers[code]?.symbol ?? "F\(Self.fKeys[code] ?? 0)" }
    var name: String { isModifier ? (self == .fn ? "globus" : "o'ng \(Self.modifiers[code]!.name)") : "tugmasi" }
    var title: String { isModifier && self != .fn ? "O'ng \(symbol)" : self == .fn ? "Fn" : symbol }
    /// O'ng tomondagi tugmani chapdagisidan ajratadigan bit.
    var bit: UInt { Self.modifiers[code]?.bit ?? 0 }
    var flag: NSEvent.ModifierFlags { Self.modifiers[code]?.flag ?? [] }
}

struct Settings: Codable, Equatable {
    enum Press: String, Codable, CaseIterable { case hold, tap, both }
    enum Theme: String, Codable, CaseIterable { case system, light, dark }

    var key = KeySpec.rightOption
    var press = Press.both
    var escCancels = true
    var maxMinutes = 5
    var mode = SpeechMode.uzLatin
    var key2: KeySpec?
    var mode2 = SpeechMode.ruEn

    var microphone: String?
    var whisper = false
    var sounds = true
    var soundVolume = 0.4
    var duck = true

    var removeFillers = true
    var capitalize = true
    var finalDot = true
    var commands = true
    var trailingSpace = true
    var pressEnter = false
    var keepClipboard = false
    var typeLetters = false

    var palette = 0
    var size = 0
    var liveText = true
    var check = true
    var glow = true
    var shade = 0.86
    var theme = Theme.dark

    var dock = false
    var eco = true
    var freeAfter = 10
    var keepHistory = true
    var keepDays = 0

    /// Saqlangan qiymatlarni standartlar ustiga qo'yadi: keyingi versiyada yangi maydon qo'shilsa ham eskisi o'qiladi.
    static func decode(_ data: Data) -> Settings? {
        guard let saved = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let base = try? JSONEncoder().encode(Settings()),
              var merged = try? JSONSerialization.jsonObject(with: base) as? [String: Any] else { return nil }
        merged.merge(saved) { $1 }
        guard let all = try? JSONSerialization.data(withJSONObject: merged),
              var s = try? JSONDecoder().decode(Settings.self, from: all) else { return nil }
        if !s.key.isAllowed { s.key = .rightOption }
        if let k = s.key2, !k.isAllowed || k == s.key { s.key2 = nil }
        s.palette = min(max(0, s.palette), Palette.all.count - 1)
        s.size = min(max(0, s.size), 2)
        s.shade = min(max(0, s.shade), 1)
        s.soundVolume = min(max(0, s.soundVolume), 1)
        s.maxMinutes = min(max(1, s.maxMinutes), 60)
        return s
    }
}

struct Replacement: Codable, Identifiable, Equatable {
    var id = UUID()
    var from: String
    var to: String
}

/// Bitta ilova uchun til va uslub.
struct AppRule: Codable, Identifiable, Equatable {
    enum Style: String, Codable, CaseIterable {
        case free, formal, exact
        var title: String { [.free: "Erkin", .formal: "Rasmiy", .exact: "Aynan"][self]! }
        var note: String {
            switch self {
            case .free: return "Oxirida nuqta qo'yilmaydi"
            case .formal: return "Bosh harf va oxirgi nuqta doim bo'ladi"
            case .exact: return "Qanday aytilsa, shunday yoziladi"
            }
        }
    }
    var id: String { bundle }
    var bundle: String
    var name: String
    /// nil: asosiy til.
    var mode: SpeechMode?
    var style = Style.free
    var on = true
}

/// To'lqin ranglari: to'q, asosiy, och. Binafshada ekran cheti kamalak rangida qoladi.
struct Palette {
    let name: String
    let deep, mid, light: SIMD3<Float>

    static let all = [
        Palette(name: "Binafsha", deep: [0.29, 0.275, 1], mid: [0.435, 0.42, 1], light: [0.663, 0.643, 1]),
        Palette(name: "Kamalak", deep: [1, 0.357, 0.784], mid: [0.435, 0.608, 1], light: [1, 0.647, 0.302]),
        Palette(name: "Muz", deep: [0.04, 0.65, 0.79], mid: [0.21, 0.83, 0.9], light: [0.71, 0.95, 1]),
        Palette(name: "Olov", deep: [1, 0.31, 0.23], mid: [1, 0.54, 0.24], light: [1, 0.816, 0.54]),
        Palette(name: "Oq", deep: [0.55, 0.565, 0.68], mid: [0.79, 0.796, 0.88], light: [1, 1, 1]),
    ]
    private static let rain: [SIMD3<Float>] = [[0.47, 0.59, 1], [0.59, 0.35, 1], [1, 0.35, 0.78], [1, 0.27, 0.37],
                                               [1, 0.63, 0.27], [1, 0.43, 0.67], [0.67, 0.35, 1], [0.35, 0.35, 1]]
    private static let sparks: [SIMD3<Float>] = [[1, 0.353, 0.784], [1, 0.373, 0.42], [1, 0.647, 0.302], [0.604, 0.353, 1], [0.435, 0.608, 1]]

    /// Shaderdagi tartib: 4 ta asosiy, 5 ta uchib keluvchi zarracha rangi, 8 ta chet nuri.
    /// Yorug' fonda oq zarracha ko'rinmaydi, shuning uchun to'qroqlari olinadi.
    static func table(_ index: Int, onLight: Bool) -> [SIMD4<Float>] {
        let p = all[index], own = index > 1
        let main = onLight ? [p.mid * 0.75, p.deep * 0.8, p.deep * 0.65, p.deep * 0.5] : [p.deep, p.mid, p.light, [1, 1, 1]]
        let spark = own ? [p.deep, p.light, p.mid, p.deep, p.light] : sparks
        let edge = own ? [p.deep, p.mid, p.light, p.mid, p.deep, p.mid, p.light, p.mid] : rain
        return (main + spark + edge).map { SIMD4($0, 1) }
    }
}
