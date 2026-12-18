#if SNAPSHOT
import AVFoundation
import SwiftUI

/// Faqat ishlab chiqishda: oynalarni namunaviy ma'lumot bilan PNG qilib saqlaydi. `SNAPSHOT=1 ./build.sh` bilan yoqiladi.
enum Snapshot {
    static func run(_ out: URL, audio: String, recognizer: Recognizer) {
        let suite = "votex.snapshot"
        UserDefaults().removePersistentDomain(forName: suite)
        let store = Store(defaults: UserDefaults(suiteName: suite)!, dir: out.appendingPathComponent("data-\(UUID().uuidString)"))
        let hud = HUDModel()
        func wait(_ s: Double) { RunLoop.main.run(until: Date().addingTimeInterval(s)) }
        if CommandLine.arguments.contains("--icon") {
            // Logotip uchun: gapirayotgandagi haqiqiy to'lqinning bitta kadri.
            let r = try! WaveRenderer(reduceMotion: false), meter = 0.82
            r.look = WaveLook(zoom: 0.8, embedded: true)
            r.size = CGSize(width: 330, height: 330)
            r.scale = 2.5
            let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: 825, height: 825, mipmapped: false)
            d.usage = .renderTarget; d.storageMode = .shared
            let t = r.device.makeTexture(descriptor: d)!
            r.begin(at: 0)
            for i in 0...140 { r.render(to: t, at: Double(i) / 30, input: meter)?.waitUntilCompleted() }
            var px = [UInt8](repeating: 0, count: 825 * 825 * 4)
            t.getBytes(&px, bytesPerRow: 825 * 4, from: MTLRegionMake2D(0, 0, 825, 825), mipmapLevel: 0)
            let image = CGContext(data: &px, width: 825, height: 825, bitsPerComponent: 8, bytesPerRow: 825 * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)!.makeImage()!
            try! NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])!.write(to: out.appendingPathComponent("wave.png"))
            return
        }
        if CommandLine.arguments.contains("--test") { return test(store, out, audio, recognizer) }
        WaveHost.snapshot = true
        func window(_ name: String, dark: Bool, ready: Bool = true, page: Page = .home, search: Bool = false, size: NSSize = NSSize(width: 1120, height: 740), pause: Double = 1.6) {
            NSApp.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
            let w = NSWindow(contentRect: NSRect(origin: NSPoint(x: -4000, y: 0), size: size), styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView], backing: .buffered, defer: false)
            w.titleVisibility = .hidden
            w.titlebarAppearsTransparent = true
            let host = NSHostingController(rootView: MainView(store: store, permissions: Permissions(fake: ready), hud: hud, page: page, searching: search))
            host.safeAreaRegions = []
            w.contentViewController = host
            w.setContentSize(size)
            w.setFrameOrigin(NSPoint(x: -4000, y: 0))
            w.orderFrontRegardless()
            wait(pause)
            func ticks(_ v: NSView) { (v as? WaveHost)?.tick(); v.subviews.forEach(ticks) }
            ticks(w.contentView!)
            let v = w.contentView!.superview!, rep = v.bitmapImageRepForCachingDisplay(in: v.bounds)!
            v.cacheDisplay(in: v.bounds, to: rep)
            try? rep.representation(using: .png, properties: [:])?.write(to: out.appendingPathComponent(name + ".png"))
            w.orderOut(nil)
        }
        if CommandLine.arguments.contains("--pages") {
            window("onboarding", dark: true, ready: false)
            store.onboarded = true
            window("empty", dark: false)
            let samples: [(String, String, String, Double)] = [
                ("com.apple.Notes", "Notes", "Bozorlik: non, sut, pomidor va choy.", 4), ("com.apple.mail", "Mail", "Assalomu alaykum! Shartnomaning yangi nusxasini yubordim, ko'rib chiqsangiz.", 6),
                ("com.apple.Safari", "Safari", "Ertaga soat o'nda mijoz bilan uchrashamiz, taqdimotni bugun tugatib qo'yaylik.", 7)]
            for (i, n) in [310, 520, 180, 0, 640, 720, 410, 560, 830, 260, 90, 700, 940].enumerated() {
                store.record(Array(repeating: "so'z", count: n).joined(separator: " "), seconds: Double(n) / 2.1, date: Date().addingTimeInterval(Double(i - 13) * 86400))
            }
            store.clearHistory()
            for s in samples { store.record(s.2, seconds: s.3, app: s.0, appName: s.1) }
            store.togglePin(store.history[2])
            store.addReplacement(from: "Gitxab", to: "GitHub")
            store.addReplacement(from: "fegma", to: "Figma")
            store.addSnippet(from: "imzo", to: "Hurmat bilan,\nAziz")
            store.save(AppRule(bundle: "com.apple.mail", name: "Mail", style: .formal))
            store.save(AppRule(bundle: "com.apple.Notes", name: "Notes", mode: .ruEn))
            for p in Page.allCases { window("\(p.rawValue)-dark", dark: true, page: p, pause: p == .look ? 3.4 : 1.6); window("\(p.rawValue)-light", dark: false, page: p, pause: p == .look ? 3.4 : 1.6) }
            window("search", dark: true, page: .mic, search: true)
            window("small", dark: true, page: .apps, size: NSSize(width: 1000, height: 620))
            (store.settings.palette, store.settings.size) = (3, 2)
            window("olov", dark: true, page: .look, pause: 3.4)
            (store.settings.palette, store.settings.size) = (1, 1)
            window("kamalak", dark: true, page: .look, pause: 0.7)
            (store.settings.palette, store.settings.size) = (2, 0)
            window("muz", dark: true, page: .look, pause: 5.8)
            (store.settings.palette, store.settings.size) = (0, 0)
            for dark in [true, false] {
                NSApp.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
                let v = NSHostingView(rootView: MenuView(store: store, permissions: Permissions(fake: true), hud: hud, open: {}, quit: {}).tint(.fill).padding(24).background(dark ? Color(white: 0.2) : Color(white: 0.75)))
                let w = NSWindow(contentRect: NSRect(x: -4000, y: 0, width: 10, height: 10), styleMask: [.borderless], backing: .buffered, defer: false)
                w.contentView = v
                w.setContentSize(v.fittingSize)
                w.orderFrontRegardless()
                wait(0.4)
                let rep = v.bitmapImageRepForCachingDisplay(in: v.bounds)!
                v.cacheDisplay(in: v.bounds, to: rep)
                try? rep.representation(using: .png, properties: [:])?.write(to: out.appendingPathComponent("menu-\(dark ? "dark" : "light").png"))
                w.orderOut(nil)
            }
            hud.phase = .listening
            window("live", dark: true)
            return
        }
        if CommandLine.arguments.contains("--live") {
            // Haqiqiy oyna ekranda: yuklamani o'lchash uchun.
            let hud = HUD(), file = try! AVAudioFile(forReading: URL(fileURLWithPath: audio)), resampler = try! Resampler(from: file.processingFormat)
            recognizer.queue.sync { try! recognizer.begin(.uzLatin) }
            hud.listen()
            while file.framePosition < file.length {
                let buf = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(file.processingFormat.sampleRate / 10))!
                try! file.read(into: buf)
                let pcm = resampler.convert(buf)
                hud.model.meter.feed(pcm)
                if !CommandLine.arguments.contains("--notext") {
                    recognizer.queue.async { if let live = recognizer.push(pcm) { DispatchQueue.main.async { hud.setText(SpeechMode.uzLatin.format(live)) } } }
                }
                wait(0.1)
            }
            hud.finishing(); wait(0.2); hud.done(); wait(9)
            return
        }
        guard CommandLine.arguments.contains("--hud") else { return }
        // Haqiqiy audio haqiqiy tanish bilan, vaqt esa hisoblab boriladi: kadrlar ilovadagidek silliq chiqadi.
        let renderer = try! WaveRenderer(reduceMotion: false)
        renderer.size = CGSize(width: 1440, height: 900)
        renderer.scale = 2
        renderer.dock = 70
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: 2880, height: 1800, mipmapped: false)
        d.usage = [.renderTarget, .shaderRead]
        d.storageMode = .shared
        let texture = renderer.device.makeTexture(descriptor: d)!, meter = LevelMeter()
        // hud.raw oldindan `mkfifo` bilan yaratiladi va ffmpeg o'qib turadi
        let raw = try! FileHandle(forWritingTo: out.appendingPathComponent("hud.raw"))
        var pixels = [UInt8](repeating: 0, count: 2880 * 1800 * 4), time = 100.0, gpu = 0.0, count = 0
        func frame() {
            let b = renderer.render(to: texture, at: time, input: meter.sample(at: time))!
            b.waitUntilCompleted()
            gpu += b.gpuEndTime - b.gpuStartTime
            count += 1
            texture.getBytes(&pixels, bytesPerRow: 2880 * 4, from: MTLRegionMake2D(0, 0, 2880, 1800), mipmapLevel: 0)
            raw.write(Data(pixels))
            time += 1.0 / 30
        }
        let file = try! AVAudioFile(forReading: URL(fileURLWithPath: audio)), resampler = try! Resampler(from: file.processingFormat)
        recognizer.queue.sync { try! recognizer.begin(.uzLatin) }
        renderer.begin(at: time)
        while file.framePosition < file.length {
            let buf = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(file.processingFormat.sampleRate / 30))!
            try! file.read(into: buf)
            let pcm = resampler.convert(buf)
            meter.feed(pcm)
            if let live = recognizer.queue.sync(execute: { recognizer.push(pcm) }) { renderer.setText(SpeechMode.uzLatin.format(live), at: time) }
            frame()
        }
        print("gap tugadi:", count)
        renderer.finish(at: time)
        meter.reset()
        for _ in 0..<87 { frame() }
        print("xabar:", count)
        renderer.message("Hech narsa eshitilmadi", fresh: true, at: time)
        for _ in 0..<25 { frame() }
        // Juda qisqa bosish: boshlanish tugamasdan yakun keladi
        print("qisqa:", count)
        renderer.begin(at: time)
        for _ in 0..<20 { frame() }
        renderer.setText("Salom", at: time)
        renderer.finish(at: time)
        for _ in 0..<87 { frame() }
        print("kadr:", count, "GPU ms/kadr:", gpu / Double(count) * 1000)
    }

    private static func test(_ store: Store, _ out: URL, _ audio: String, _ recognizer: Recognizer) {
        var failed = 0
        func check(_ got: String, _ want: String) { if got != want { failed += 1; print("XATO:", got.debugDescription, "kutilgan:", want.debugDescription) } }
        let pairs = [Replacement(from: "Gitxab", to: "GitHub")], snips = [Replacement(from: "mening manzilim", to: "Toshkent, $1 12-uy"), Replacement(from: "imzo", to: "Hurmat bilan,\nAziz")]
        func rules(_ style: AppRule.Style? = nil, _ edit: (inout Settings) -> Void = { _ in }) -> TextRules {
            var s = Settings(); edit(&s)
            return TextRules(s, style: style, snippets: snips, dictionary: pairs)
        }
        check(rules().apply("Gitxabdan so'rang, gitxab!"), "GitHubdan so'rang, GitHub!")
        check(rules().apply("Eee, salom. Ertaga, hmm, keling."), "Salom. Ertaga, keling.")
        check(rules().apply("Salom. Yangi qator. taqdimotni tayyorla, yangi xatboshi rahmat."), "Salom.\nTaqdimotni tayyorla\n\nRahmat.")
        check(rules().apply("Yangi qatorda 5 mm joy qoldi, emas."), "Yangi qatorda 5 mm joy qoldi, emas.")
        check(rules().apply("Привет. Новая строка. Как дела?"), "Привет.\nКак дела?")
        check(rules().apply("Mening manzilim."), "Toshkent, $1 12-uy")
        check(rules().apply("Bu mening manzilim, keling."), "Bu Toshkent, $1 12-uy, keling.")
        check(rules().apply("Imzo."), "Hurmat bilan,\nAziz")
        check(rules(.free).apply("Yo'ldaman."), "Yo'ldaman")
        check(rules(.free).apply("Yo'ldamisan?"), "Yo'ldamisan?")
        check(rules(.formal) { $0.finalDot = false }.apply("xat yubordim"), "Xat yubordim.")
        check(rules(.exact).apply("Eee, salom yangi qator."), "Eee, salom yangi qator.")
        check(rules { $0.capitalize = false }.apply("Salom dunyo."), "salom dunyo.")
        check(rules { $0.capitalize = false }.apply("AQSH haqida."), "AQSH haqida.")
        check(rules().apply("Eee."), "")
        check(rules().apply(""), "")

        // Tugma rejimlari
        func keys(_ press: Settings.Press, _ run: (Hotkey) -> Void) -> String {
            var s = Settings(), log = ""
            (s.press, s.key2) = (press, .rightCommand)
            let h = Hotkey(settings: s)
            h.onStart = { log += $0 ? "B" : "b"; return true }
            h.onFinish = { log += "t" }; h.onCancel = { log += "x" }; h.onLatch = { log += "q" }
            run(h)
            return log
        }
        let k = KeySpec.rightOption, c = KeySpec.rightCommand
        check(keys(.hold) { $0.press(k, 0); $0.release(k, 0.1) }, "bt")
        check(keys(.both) { $0.press(k, 0); $0.release(k, 2) }, "bt")
        check(keys(.both) { $0.press(k, 0); $0.release(k, 0.1); $0.press(k, 5); $0.release(k, 5.1) }, "bqt")
        check(keys(.tap) { $0.press(k, 0); $0.release(k, 1); $0.press(k, 5); $0.release(k, 5.1); $0.press(c, 6) }, "btB")
        check(keys(.both) { $0.press(k, 0); $0.cancel(); $0.release(k, 1) }, "bx")
        check(keys(.both) { $0.press(k, 0); $0.release(k, 0.1); $0.reset(); $0.press(k, 5) }, "bqb")

        // Sozlamalar: 2.x dan o'tish, saqlanish, ko'chirish
        let old = UserDefaults(suiteName: "ovoz.old")!
        old.set("ruEn", forKey: "mode"); old.set("fn", forKey: "key"); old.set(false, forKey: "keepHistory")
        let moved = Store(defaults: old, dir: out.appendingPathComponent("old"))
        check("\(moved.settings.mode) \(moved.settings.key.title) \(moved.settings.keepHistory)", "ruEn Fn false")
        moved.settings.palette = 3
        moved.addSnippet(from: "a", to: "b")
        check("\(Store(defaults: old, dir: out.appendingPathComponent("old")).settings.palette)", "3")
        let file = out.appendingPathComponent("backup.json")
        try! moved.export(to: file)
        try! store.import(from: file)
        check("\(store.settings == moved.settings) \(store.snippets.count)", "true 1")
        UserDefaults().removePersistentDomain(forName: "ovoz.old")
        check("\(Settings.decode(Data("{\"palette\": 99, \"size\": 1}".utf8))!.palette)", "4")
        check("\(Settings.decode(Data("{\"press\": \"yoq\"}".utf8)) == nil)", "true")
        store.record("eski yozuv", seconds: 1, date: Date().addingTimeInterval(-40 * 86400))
        store.settings.keepHistory = true
        store.record("eski yozuv", seconds: 1, date: Date().addingTimeInterval(-40 * 86400))
        store.record("bugungi yozuv", seconds: 1)
        store.settings.keepDays = 30
        check("\(store.history.count) \(store.wordsToday) \(store.streak)", "1 2 1")

        // Shivirlash: 30 barobar past ovoz
        let f = try! AVAudioFile(forReading: URL(fileURLWithPath: audio)), r = try! Resampler(from: f.processingFormat)
        let buf = AVAudioPCMBuffer(pcmFormat: f.processingFormat, frameCapacity: AVAudioFrameCount(f.length))!
        try! f.read(into: buf)
        let pcm = r.convert(buf)
        for (name, v, g) in [("asl", Float(1), Float(1)), ("past", 0.01, 1), ("past + kuchaytirish", 0.01, 5), ("asl + kuchaytirish", 1, 5)] {
            try! recognizer.begin(.uzLatin)
            for i in stride(from: 0, to: pcm.count, by: 1600) { _ = recognizer.push(pcm[i..<min(i + 1600, pcm.count)].map { g == 1 ? $0 * v : tanh($0 * v * g) }) }
            print(name, "→", recognizer.finish().prefix(110))
        }
        for mode in [SpeechMode.ruEn, .uzLatin] { let t = Date(); try! recognizer.begin(mode); print(mode, "til almashish ms:", Int(Date().timeIntervalSince(t) * 1000)); recognizer.cancel() }
        print(Ducking.self, MicDevices.all.map(\.name), MicDevices.all.map { MicDevices.coreAudioID($0.id) != nil })
        print(failed == 0 ? "HAMMASI O'TDI" : "\(failed) ta xato")
    }
}
#endif
