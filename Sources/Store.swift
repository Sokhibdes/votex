import Foundation
import Observation

struct Entry: Codable, Identifiable, Equatable {
    var id = UUID()
    var date = Date()
    var text: String
    var seconds: Double
    var app: String?
    var appName: String?
    var pinned: Bool?
    var words: Int { text.split(whereSeparator: \.isWhitespace).count }
}

/// Bir kunlik hisob. Matn saqlanmaydi, faqat son.
struct DayStat: Codable, Equatable {
    var words = 0
    var seconds = 0.0
}

/// Sozlamalar, tarix va lug'at. Hammasi shu Macda: ~/Library/Application Support/Votex.
@Observable final class Store {
    var settings: Settings {
        didSet {
            guard settings != oldValue else { return }
            defaults.set(try? JSONEncoder().encode(settings), forKey: "settings")
            if settings.keepDays != oldValue.keepDays { purge() }
            onChange(oldValue, settings)
        }
    }
    var onboarded: Bool { didSet { defaults.set(onboarded, forKey: "onboarded") } }
    private(set) var history: [Entry] = []
    private(set) var replacements: [Replacement] = []
    private(set) var snippets: [Replacement] = []
    private(set) var rules: [AppRule] = []
    private(set) var days: [String: DayStat] = [:]

    @ObservationIgnored var onChange: (Settings, Settings) -> Void = { _, _ in }
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let dir: URL
    /// Ilova avval "Ovoz" deb atalgan: birinchi ishga tushishda uning sozlama va tarixi ko'chiriladi (eskisi o'chirilmaydi).
    @ObservationIgnored private(set) var movedFromOvoz = false

    private static func moveFromOvoz(_ defaults: UserDefaults, to dir: URL) -> Bool {
        let fm = FileManager.default, old = dir.deletingLastPathComponent().appendingPathComponent("Ovoz")
        guard !fm.fileExists(atPath: dir.path), defaults.object(forKey: "onboarded") == nil,
              let saved = defaults.persistentDomain(forName: "local.ovoz.dictation") else { return false }
        for (k, v) in saved where ["settings", "onboarded", "mode", "key", "keepHistory"].contains(k) { defaults.set(v, forKey: k) }
        if fm.fileExists(atPath: old.path) { try? fm.copyItem(at: old, to: dir) }
        return true
    }

    init(defaults: UserDefaults = .standard, dir: URL? = nil) {
        self.defaults = defaults
        let home = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("Votex")
        self.dir = dir ?? home
        if dir == nil { movedFromOvoz = Self.moveFromOvoz(defaults, to: home) }
        if let saved = defaults.data(forKey: "settings").flatMap(Settings.decode) {
            settings = saved
        } else {
            // 2.x sozlamalari.
            var s = Settings()
            if let m = defaults.string(forKey: "mode").flatMap(SpeechMode.init(rawValue:)) { s.mode = m }
            s.key = ["rightCommand": .rightCommand, "fn": .fn][defaults.string(forKey: "key") ?? ""] ?? .rightOption
            s.keepHistory = defaults.object(forKey: "keepHistory") as? Bool ?? true
            settings = s
        }
        onboarded = defaults.bool(forKey: "onboarded")
        try? FileManager.default.createDirectory(at: self.dir, withIntermediateDirectories: true,
                                                 attributes: [.posixPermissions: 0o700])
        history = read("history.json") ?? []
        replacements = read("dictionary.json") ?? []
        snippets = read("snippets.json") ?? []
        rules = read("apps.json") ?? []
        if let saved: [String: DayStat] = read("stats.json") { days = saved } else {
            for e in history { count(e.words, e.seconds, on: e.date) }
        }
        purge()
    }

    // MARK: Tarix

    func record(_ text: String, seconds: Double, app: String? = nil, appName: String? = nil, date: Date = Date()) {
        let entry = Entry(date: date, text: text, seconds: seconds, app: app, appName: appName)
        count(entry.words, seconds, on: date)
        write(days, "stats.json")
        guard settings.keepHistory else { return }
        history.insert(entry, at: 0)
        if history.count > 5000, let i = history.lastIndex(where: { $0.pinned != true }) { history.remove(at: i) }
        purge()
        write(history, "history.json")
    }

    func delete(_ entry: Entry) {
        history.removeAll { $0.id == entry.id }
        write(history, "history.json")
    }

    func togglePin(_ entry: Entry) {
        guard let i = history.firstIndex(where: { $0.id == entry.id }) else { return }
        history[i].pinned = history[i].pinned != true
        write(history, "history.json")
    }

    func clearHistory() {
        history = []
        write(history, "history.json")
    }

    /// Muddati o'tganlarni o'chiradi. Qadab qo'yilganlar qoladi.
    private func purge() {
        guard settings.keepDays > 0 else { return }
        let limit = Date().addingTimeInterval(-Double(settings.keepDays) * 86400)
        let kept = history.filter { $0.pinned == true || $0.date > limit }
        guard kept.count != history.count else { return }
        history = kept
        write(history, "history.json")
    }

    // MARK: Hisob

    private static let dayFormat: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    private func count(_ words: Int, _ seconds: Double, on date: Date) {
        days[Self.dayFormat.string(from: date), default: DayStat()].words += words
        days[Self.dayFormat.string(from: date)]!.seconds += seconds
    }

    private func words(daysAgo n: Int) -> Int {
        days[Self.dayFormat.string(from: Calendar.current.date(byAdding: .day, value: -n, to: Date())!)]?.words ?? 0
    }

    var wordsToday: Int { words(daysAgo: 0) }
    /// Oxirgi 14 kun, bugun oxirida.
    var fortnight: [(date: Date, words: Int)] {
        (0..<14).reversed().map { (Calendar.current.date(byAdding: .day, value: -$0, to: Date())!, words(daysAgo: $0)) }
    }
    /// Ketma-ket kunlar. Bugun hali gapirilmagan bo'lsa, kechagacha sanaladi.
    var streak: Int {
        var n = wordsToday > 0 ? 0 : 1, total = 0
        while words(daysAgo: n) > 0 { total += 1; n += 1 }
        return total
    }
    private var totals: DayStat {
        days.values.reduce(into: DayStat()) { $0.words += $1.words; $0.seconds += $1.seconds }
    }
    var wordsPerMinute: Int? {
        let t = totals
        return t.seconds < 5 ? nil : Int(Double(t.words) / t.seconds * 60)
    }
    /// Qo'lda daqiqasiga 40 so'z yozishga nisbatan.
    var minutesSaved: Int {
        let t = totals
        return max(0, Int(Double(t.words) / 40 - t.seconds / 60))
    }

    // MARK: Lug'at, tayyor matnlar, ilovalar

    func addReplacement(from: String, to: String) { add(from, to, &replacements, "dictionary.json") }
    func addSnippet(from: String, to: String) { add(from, to, &snippets, "snippets.json") }

    private func add(_ from: String, _ to: String, _ list: inout [Replacement], _ file: String) {
        let from = from.trimmingCharacters(in: .whitespacesAndNewlines), to = to.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !from.isEmpty, !to.isEmpty else { return }
        list.removeAll { $0.from.lowercased() == from.lowercased() }
        list.insert(Replacement(from: from, to: to), at: 0)
        write(list, file)
    }

    func delete(_ r: Replacement) {
        replacements.removeAll { $0.id == r.id }
        snippets.removeAll { $0.id == r.id }
        write(replacements, "dictionary.json")
        write(snippets, "snippets.json")
    }

    func rule(for bundle: String?) -> AppRule? { rules.first { $0.on && $0.bundle == bundle } }

    func save(_ rule: AppRule) {
        if let i = rules.firstIndex(where: { $0.bundle == rule.bundle }) { rules[i] = rule } else { rules.append(rule) }
        write(rules, "apps.json")
    }

    func delete(_ rule: AppRule) {
        rules.removeAll { $0.bundle == rule.bundle }
        write(rules, "apps.json")
    }

    // MARK: Ko'chirish

    private struct Backup: Codable {
        var replacements: [Replacement], snippets: [Replacement], rules: [AppRule]
    }

    func export(to url: URL) throws {
        var all = try JSONSerialization.jsonObject(with: JSONEncoder().encode(Backup(replacements: replacements, snippets: snippets, rules: rules))) as! [String: Any]
        all["settings"] = try JSONSerialization.jsonObject(with: JSONEncoder().encode(settings))
        try JSONSerialization.data(withJSONObject: all, options: [.prettyPrinted, .sortedKeys]).write(to: url)
    }

    func `import`(from url: URL) throws {
        let data = try Data(contentsOf: url)
        let b = try JSONDecoder().decode(Backup.self, from: data)
        guard let raw = try JSONSerialization.jsonObject(with: data) as? [String: Any], let s = raw["settings"] as? [String: Any],
              let new = Settings.decode(try JSONSerialization.data(withJSONObject: s)) else {
            throw RecognizerError(description: "Bu Votex sozlamalari fayli emas")
        }
        (replacements, snippets, rules) = (b.replacements, b.snippets, b.rules)
        write(replacements, "dictionary.json")
        write(snippets, "snippets.json")
        write(rules, "apps.json")
        settings = new
    }

    // MARK: Fayllar

    private func read<T: Decodable>(_ name: String) -> T? {
        (try? Data(contentsOf: dir.appendingPathComponent(name))).flatMap { try? JSONDecoder().decode(T.self, from: $0) }
    }

    private func write<T: Encodable>(_ value: T, _ name: String) {
        try? JSONEncoder().encode(value).write(to: dir.appendingPathComponent(name), options: .atomic)
    }
}
