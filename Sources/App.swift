import AppKit
import AVFoundation
import SwiftUI

final class App: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private enum State { case idle, recording, finishing }

    private let recognizer: Recognizer
    private let store = Store()
    private let permissions = Permissions()
    private let mic = Microphone()
    private let hud = HUD()
    private let hotkey: Hotkey
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private var window: NSWindow?
    private var menuPanel: MenuPanel?
    private var state = State.idle
    private var startedAt = Date()
    private var dictation = 0
    private var lastText = ""
    /// Shu diktovka uchun tanlangan til va uslub.
    private var mode = SpeechMode.uzLatin
    private var rules = TextRules(Settings())
    private var target: (bundle: String?, name: String?) = (nil, nil)
    private var heard = false

    init(recognizer: Recognizer) {
        self.recognizer = recognizer
        hotkey = Hotkey(settings: store.settings)
    }

    func applicationDidFinishLaunching(_ n: Notification) {
        NSApp.mainMenu = Self.mainMenu()
        statusItem.button?.target = self
        statusItem.button?.action = #selector(toggleMenu)
        setIcon(recording: false)

        hotkey.onStart = { [weak self] second in self?.start(second: second) ?? false }
        hotkey.onFinish = { [weak self] in self?.finish() }
        hotkey.onCancel = { [weak self] in self?.cancel() }
        hotkey.onLatch = { [weak self] in self?.guardSilence() }
        store.onChange = { [weak self] old, new in self?.apply(new, old: old) }
        apply(store.settings, old: nil)
        Ducking.recover()
        permissions.onAccessibility = { [weak self] in self?.hotkey.install() }
        // Ruxsatlar avvaldan berilgan bo'lsa, tanishtiruv kerak emas.
        if permissions.ready { store.onboarded = true }
        permissions.watch()
        preload()

        let event = NSAppleEventManager.shared().currentAppleEvent
        let atLogin = event?.paramDescriptor(forKeyword: keyAEPropData)?.enumCodeValue == keyAELaunchedAsLogInItem
        if !atLogin || !permissions.ready { openWindow() }
    }

    private func apply(_ s: Settings, old: Settings?) {
        hotkey.settings = s
        hud.settings = s
        if s.theme != old?.theme {
            NSApp.appearance = [.light: NSAppearance(named: .aqua), .dark: NSAppearance(named: .darkAqua)][s.theme] ?? nil
        }
        if s.dock != old?.dock, window?.isVisible != true { NSApp.setActivationPolicy(s.dock ? .regular : .accessory) }
        if let old, s.mode.model != old.mode.model { preload() }
        if s.freeAfter != old?.freeAfter { scheduleUnload() }
    }

    private func preload() {
        let name = store.settings.mode.model
        recognizer.queue.async { [self] in
            do { try recognizer.load(name) } catch { DispatchQueue.main.async { self.fail(error) } }
        }
    }

    /// Ancha vaqt ishlatilmasa, modellarni xotiradan chiqaradi. Keyingi bosishda 0,1 soniyada qayta yuklanadi.
    private func scheduleUnload() {
        let minutes = store.settings.freeAfter, id = dictation
        guard minutes > 0 else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + Double(minutes) * 60) { [self] in
            guard dictation == id, state == .idle, store.settings.freeAfter == minutes else { return }
            recognizer.queue.async { self.recognizer.unload() }
        }
    }

    // MARK: Oyna

    @objc private func openWindow() {
        if window == nil {
            let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1120, height: 740),
                             styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
                             backing: .buffered, defer: false)
            w.title = "Votex"
            w.titleVisibility = .hidden
            w.titlebarAppearsTransparent = true
            w.isMovableByWindowBackground = true
            let host = NSHostingController(rootView: MainView(store: store, permissions: permissions, hud: hud.model))
            host.safeAreaRegions = []
            w.contentViewController = host
            w.setContentSize(NSSize(width: 1120, height: 740))
            w.isReleasedWhenClosed = false
            w.delegate = self
            w.center()
            w.setFrameAutosaveName("main3")
            window = w
        }
        NSApp.setActivationPolicy(.regular)
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    /// Oyna yopilsa, Dock'dan ketadi (sozlamada yoqilmagan bo'lsa) va menyu satrida ishlayveradi.
    func windowWillClose(_ n: Notification) { NSApp.setActivationPolicy(store.settings.dock ? .regular : .accessory) }

    func applicationShouldHandleReopen(_ a: NSApplication, hasVisibleWindows: Bool) -> Bool {
        openWindow()
        return false
    }

    // MARK: Diktovka

    private func start(second: Bool) -> Bool {
        guard state == .idle else { return false }
        guard permissions.microphone else {
            permissions.requestMicrophone()
            hud.message("Mikrofonga ruxsat bering")
            return false
        }
        let s = store.settings, front = NSWorkspace.shared.frontmostApplication
        target = (front?.bundleIdentifier, front?.localizedName)
        let rule = store.rule(for: target.bundle)
        mode = second ? s.mode2 : rule?.mode ?? s.mode
        rules = TextRules(s, style: rule?.style, snippets: store.snippets, dictionary: store.replacements)
        state = .recording
        startedAt = Date()
        heard = false
        dictation += 1
        let id = dictation, mode = mode, rules = rules
        setIcon(recording: true)
        hud.listen()
        if s.sounds { Chime.start(s.soundVolume) }
        if s.duck {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { if self.state == .recording && self.dictation == id { Ducking.begin() } }
        }

        // Mikrofon navbati orqali: bekor qilingan oldingi diktovka tozalanib bo'lgach boshlanadi.
        mic.stop {
            self.recognizer.queue.async {
                self.recognizer.eco = s.eco
                do { try self.recognizer.begin(mode) } catch { DispatchQueue.main.async { self.fail(error) } }
            }
        }
        mic.start(uid: s.microphone, gain: s.whisper ? 5 : 1, onAudio: { [self] pcm in
            DispatchQueue.main.async { if self.dictation == id { self.hud.model.meter.feed(pcm) } }
            recognizer.queue.async {
                guard let live = self.recognizer.push(pcm), !live.isEmpty else { return }
                DispatchQueue.main.async {
                    guard self.state == .recording && self.dictation == id else { return }
                    self.heard = true
                    self.hud.setText(rules.live(mode.format(live)))
                }
            }
        }, onError: { error in DispatchQueue.main.async { self.fail(error) } })

        // Mikrofon unutilib ochiq qolmasin.
        DispatchQueue.main.asyncAfter(deadline: .now() + Double(s.maxMinutes) * 60) {
            if self.dictation == id { self.hotkey.reset(); self.finish() }
        }
        return true
    }

    /// Qo'lsiz rejim: tasodifan tegib ketilgan bo'lsa va hech kim gapirmasa, o'zi to'xtaydi.
    private func guardSilence() {
        let id = dictation
        DispatchQueue.main.asyncAfter(deadline: .now() + 10) { [self] in
            if state == .recording, dictation == id, !heard { hotkey.reset(); cancel() }
        }
    }

    private func finish() {
        guard state == .recording else { return }
        let seconds = Date().timeIntervalSince(startedAt)
        // Tasodifan tegib ketish.
        if seconds < 0.25 { cancel(); return }
        state = .finishing
        hud.finishing()
        let mode = mode
        // Oxirgi bo'g'in kesilib qolmasligi uchun mikrofon yana biroz ochiq turadi.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { [self] in
            mic.stop {
                self.recognizer.queue.async {
                    let text = mode.format(self.recognizer.finish())
                    DispatchQueue.main.async { self.deliver(self.rules.apply(text), seconds: seconds) }
                }
            }
        }
    }

    private func deliver(_ text: String, seconds: Double) {
        guard state == .finishing else { return }
        reset()
        let s = store.settings
        if text.isEmpty {
            hud.message("Hech narsa eshitilmadi", seconds: 1.4)
            return
        }
        lastText = text
        // O'z oynamizda yozadigan joy tanlanmagan bo'lsa, matn faqat tarixga tushadi.
        if !NSApp.isActive || NSApp.keyWindow?.firstResponder is NSText {
            Paste.insert(text + (s.trailingSpace && !s.pressEnter && text.last?.isNewline != true ? " " : ""), s)
        }
        hud.done()
        if s.sounds { Chime.end(s.soundVolume) }
        store.record(text, seconds: seconds, app: target.bundle, appName: target.name)
    }

    private func cancel() {
        guard state == .recording else { return }
        mic.stop { self.recognizer.queue.async { self.recognizer.cancel() } }
        reset()
        hud.hide()
    }

    private func fail(_ error: Error) {
        mic.stop { self.recognizer.queue.async { self.recognizer.cancel() } }
        hotkey.reset()
        reset()
        hud.message((error as? RecognizerError)?.description ?? error.localizedDescription)
    }

    private func reset() {
        state = .idle
        setIcon(recording: false)
        Ducking.end()
        scheduleUnload()
    }

    func applicationWillTerminate(_ n: Notification) { Ducking.end() }

    private func setIcon(recording: Bool) {
        statusItem.button?.image = NSImage(systemSymbolName: recording ? "waveform.circle.fill" : "waveform", accessibilityDescription: "Votex")
    }

    // MARK: Menyular

    @objc private func toggleMenu() {
        guard let button = statusItem.button else { return }
        if let menuPanel, menuPanel.isVisible { menuPanel.dismiss(); return }
        let panel = MenuPanel(content: MenuView(store: store, permissions: permissions, hud: hud.model,
                                                open: { [weak self] in self?.menuPanel?.dismiss(); self?.openWindow() },
                                                quit: { NSApp.terminate(nil) }).tint(.fill))
        panel.onClose = { [weak self] in self?.statusItem.button?.highlight(false); self?.menuPanel = nil }
        menuPanel = panel
        panel.show(under: button)
        // Tizim bosishdan keyin belgini o'chirib qo'yadi, shuning uchun keyingi navbatda yoqamiz.
        DispatchQueue.main.async { if panel.isVisible { button.highlight(true) } }
    }

    /// ⌘C/⌘V/⌘W/⌘Q o'z oynamizda ishlashi uchun (diktovka ham ⌘V orqali yozadi).
    private static func mainMenu() -> NSMenu {
        let main = NSMenu()
        func sub(_ title: String, _ items: [(String, Selector, String)]) {
            let menu = NSMenu(title: title)
            for (t, a, k) in items { menu.addItem(withTitle: t, action: a, keyEquivalent: k) }
            let item = NSMenuItem()
            item.submenu = menu
            main.addItem(item)
        }
        sub("Votex", [("Yashirish", #selector(NSApplication.hide(_:)), "h"), ("Chiqish", #selector(NSApplication.terminate(_:)), "q")])
        sub("Tahrir", [("Ortga qaytarish", Selector(("undo:")), "z"), ("Kesish", #selector(NSText.cut(_:)), "x"),
                       ("Nusxalash", #selector(NSText.copy(_:)), "c"), ("Qo'yish", #selector(NSText.paste(_:)), "v"),
                       ("Hammasini tanlash", #selector(NSText.selectAll(_:)), "a")])
        sub("Oyna", [("Yopish", #selector(NSWindow.performClose(_:)), "w"), ("Kichraytirish", #selector(NSWindow.performMiniaturize(_:)), "m")])
        return main
    }
}
