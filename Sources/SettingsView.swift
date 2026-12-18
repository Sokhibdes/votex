import ServiceManagement
import SwiftUI
import UniformTypeIdentifiers

/// Har bir sozlamaning nomi va izohi bir joyda: sahifalar ham, ⌘K qidiruvi ham shundan oladi.
enum Opt: String, CaseIterable {
    case key, press, esc, maxMinutes, mode, key2, mode2
    case level, microphone, whisper, sounds, volume, duck
    case fillers, capitalize, dot, commands, space, enter, clipboard, method
    case palette, size, liveText, check, glow, shade, theme
    case login, dock, eco, free, keep, days, transfer, clear

    var title: String { info.1 }
    var note: String { info.2 }
    var page: Page { info.0 }

    private var info: (Page, String, String) {
        switch self {
        case .key: return (.key, "Diktovka tugmasi", "Shu tugmani bosib, gapirasiz")
        case .press: return (.key, "Yozish usuli", "Qo'lsiz rejimda bir marta bosib gapirasiz, yana bossangiz to'xtaydi")
        case .esc: return (.key, "Esc bosilsa bekor qilish", "Yozuv o'chadi, hech narsa qo'yilmaydi")
        case .maxMinutes: return (.key, "Eng uzun yozuv", "Vaqt tugasa, yozuv o'zi yakunlanadi")
        case .mode: return (.key, "Asosiy til", "")
        case .key2: return (.key, "Ikkinchi til uchun alohida tugma", "Tilni almashtirmasdan, boshqa tugma bilan ikkinchi tilda gapirasiz")
        case .mode2: return (.key, "Ikkinchi til", "")
        case .level: return (.mic, "Ovozingiz darajasi", "Chiziqlar yarmidan oshsa, yaxshi eshitilyapti")
        case .microphone: return (.mic, "Qaysi mikrofon", "")
        case .whisper: return (.mic, "Shivirlab gapirish", "Past ovozni kuchaytiradi. Ofisda yoki kechasi qulay")
        case .sounds: return (.mic, "Boshlanish va tugash tovushi", "")
        case .volume: return (.mic, "Tovush balandligi", "")
        case .duck: return (.mic, "Yozayotganda musiqani pasaytirish", "Gapirib bo'lgach, oldingi balandlikka qaytadi")
        case .fillers: return (.text, "“Eee”, “hmm” larni olib tashlash", "")
        case .capitalize: return (.text, "Gapni bosh harf bilan boshlash", "")
        case .dot: return (.text, "Oxiridagi nuqtani qoldirish", "Chatda nuqtasiz yozishni yoqtirsangiz, o'chiring")
        case .commands: return (.text, "Ovozli buyruqlar", "“Yangi qator” yoki “yangi xatboshi” desangiz, yozilmaydi, bajariladi")
        case .space: return (.text, "Oxirida bo'sh joy qoldirish", "Keyingi gapni darrov davom ettirish uchun")
        case .enter: return (.text, "Qo'ygach Enter bosish", "Chatda xabar darrov jo'naydi")
        case .clipboard: return (.text, "Nusxasi xotirada qolsin", "Keyin ⌘V bilan yana qo'yish mumkin")
        case .method: return (.text, "Qo'yish usuli", "Ba'zi dasturlar ⌘V ni qabul qilmaydi, ularda harflab yozish yordam beradi")
        case .palette: return (.look, "Rang", "")
        case .size: return (.look, "To'lqin hajmi", "")
        case .liveText: return (.look, "Matnni gapirayotganda ko'rsatish", "")
        case .check: return (.look, "Oxirida galochka", "")
        case .glow: return (.look, "Ekran chetidagi nur", "")
        case .shade: return (.look, "Orqa soya", "Yorug' fonda matn o'qilishi uchun")
        case .theme: return (.look, "Mavzu", "")
        case .login: return (.system, "Mac yonganda ishga tushsin", "")
        case .dock: return (.system, "Doim Dock'da turish", "O'chirilsa, oyna yopilganda faqat menyu satrida qoladi")
        case .eco: return (.system, "Tejamkor rejim", "Batareya kam sarflanadi. Uzun gaplarda matn biroz kechroq yangilanadi")
        case .free: return (.system, "Ishlatilmaganda xotirani bo'shatish", "")
        case .keep: return (.system, "Tarixni saqlash", "Ovoz yozuvi hech qachon saqlanmaydi, faqat matn")
        case .days: return (.system, "Tarix qancha tursin", "Qadab qo'yilganlar o'chmaydi")
        case .transfer: return (.system, "Sozlamalarni ko'chirish", "Lug'at, tayyor matnlar, ilovalar va sozlamalar bitta faylda")
        case .clear: return (.system, "Butun tarixni o'chirish", "Qaytarib bo'lmaydi. So'zlar soni statistikada qoladi")
        }
    }
}

struct SettingsPage: View {
    let page: Page
    @Bindable var store: Store
    let hud: HUDModel
    let target: Opt?
    @State private var lit: Opt?
    @State private var day = false
    @State private var capturing: Opt?
    @State private var keyHint: String?
    @State private var monitor: Any?
    @State private var login = SMAppService.mainApp.status == .enabled
    @State private var confirmClear = false
    @State private var problem: String?

    var body: some View {
        ScrollViewReader { proxy in
            PageFrame(title: page.title, note: page == .system ? "Nutqingiz shu Macning o'zida, internetsiz taniladi. Hech narsa tashqariga yuborilmaydi." : nil) {
                switch page {
                case .key: keys
                case .mic: mic
                case .text: text
                case .look: look
                default: system
                }
            }
            .onAppear {
                guard let target, target.page == page else { return }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                    withAnimation { proxy.scrollTo(target, anchor: .center); lit = target }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) { withAnimation(.easeOut(duration: 0.5)) { lit = nil } }
                }
            }
        }
        .onDisappear(perform: endCapture)
        .alert("Bajarilmadi", isPresented: Binding(get: { problem != nil }, set: { if !$0 { problem = nil } })) { Button("Yaxshi") {} } message: { Text(problem ?? "") }
    }

    private func row<C: View>(_ o: Opt, note: String? = nil, @ViewBuilder _ control: () -> C) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 20) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(o.title).fontWeight(.medium)
                    let n = note ?? o.note
                    if !n.isEmpty { Text(n).font(.system(size: 13)).foregroundStyle(Color.mute).fixedSize(horizontal: false, vertical: true).frame(maxWidth: 440, alignment: .leading) }
                }
                Spacer(minLength: 8)
                control()
            }
            .frame(minHeight: 36).padding(.vertical, 11)
            Color.line.frame(height: 1)
        }
        .background(Color.soft.opacity(lit == o ? 1 : 0), in: .rect(cornerRadius: 10).inset(by: -10))
        .id(o)
    }

    private func toggle(_ o: Opt, _ b: Binding<Bool>) -> some View {
        row(o) { Toggle(o.title, isOn: b).labelsHidden().toggleStyle(Switch()) }
    }

    private func menu<T: Hashable>(_ o: Opt, _ b: Binding<T>, _ options: [(T, String)], note: String? = nil) -> some View {
        row(o, note: note) {
            Picker(o.title, selection: b) { ForEach(options, id: \.0) { Text($0.1).tag($0.0) } }.labelsHidden().fixedSize()
        }
    }

    private static let modes = SpeechMode.allCases.map { ($0, $0.title) }

    // MARK: Tugma va til

    @ViewBuilder private var keys: some View {
        Heading("Yozish")
        row(.key, note: capturing == .key ? keyHint ?? "Kerakli tugmani bosing" : store.settings.key == .fn ? "System Settings → Keyboard bo'limida “Press 🌐 key to” ni “Do Nothing” qiling" : nil) {
            keyPicker(.key, Binding(get: { store.settings.key }, set: { if let k = $0 { if store.settings.key2 == k { store.settings.key2 = nil }; store.settings.key = k } }), off: false)
        }
        row(.press) { Seg(options: [(.hold, "Bosib turish"), (.tap, "Qo'lsiz"), (.both, "Ikkalasi")], value: $store.settings.press) }
        toggle(.esc, $store.settings.escCancels)
        menu(.maxMinutes, $store.settings.maxMinutes, [1, 5, 15, 30].map { ($0, "\($0) daqiqa") })
        Heading("Til")
        menu(.mode, $store.settings.mode, Self.modes)
        row(.key2, note: capturing == .key2 ? keyHint ?? "Kerakli tugmani bosing" : nil) {
            keyPicker(.key2, Binding(get: { store.settings.key2 }, set: { store.settings.key2 = $0 == store.settings.key ? nil : $0 }), off: true)
        }
        if store.settings.key2 != nil { menu(.mode2, $store.settings.mode2, Self.modes) }
    }

    private enum KeyChoice: Hashable { case off, key(KeySpec), other }

    private func keyPicker(_ o: Opt, _ b: Binding<KeySpec?>, off: Bool) -> some View {
        var options: [(KeyChoice, String)] = off ? [(.off, "O'chiq")] : []
        options += KeySpec.presets.filter { !off || $0 != store.settings.key }.map { (.key($0), $0.title) }
        if let k = b.wrappedValue, !KeySpec.presets.contains(k) { options.append((.key(k), k.title)) }
        options.append((.other, "Boshqa…"))
        return Seg(options: options, value: Binding(get: { capturing == o ? .other : b.wrappedValue.map { .key($0) } ?? .off }, set: {
            endCapture()
            switch $0 {
            case .off: b.wrappedValue = nil
            case .key(let k): b.wrappedValue = k
            case .other: capture(o) { b.wrappedValue = $0 }
            }
        }))
    }

    private func capture(_ o: Opt, _ done: @escaping (KeySpec) -> Void) {
        capturing = o
        Hotkey.suspended = true
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.flagsChanged, .keyDown]) { e in
            let k = KeySpec(code: e.keyCode)
            if e.type == .keyDown, e.keyCode == 53 { endCapture(); return nil }
            if e.type == .flagsChanged, e.modifierFlags.intersection([.command, .option, .control, .shift, .function]).isEmpty { return nil }
            guard k.isAllowed else { keyHint = "Bu tugma to'g'ri kelmaydi. O'ng ⌥ ⌘ ⌃ ⇧, Fn yoki F1–F20 bosing"; return nil }
            done(k)
            endCapture()
            return nil
        }
    }

    private func endCapture() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        (monitor, capturing, keyHint) = (nil, nil, nil)
        // Tanlangan tugma qo'yib yuborilguncha kutamiz, aks holda diktovka boshlanib ketadi.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { if capturing == nil { Hotkey.suspended = false } }
    }

    // MARK: Mikrofon

    @ViewBuilder private var mic: some View {
        Heading("Mikrofon")
        row(.level) { LevelTest(settings: store.settings, busy: hud.phase == .listening) }
        menu(.microphone, $store.settings.microphone, [(nil, "Tizimdagi asosiy mikrofon")] + MicDevices.all.map { ($0.id, $0.name) }
             + (store.settings.microphone.map { id in MicDevices.all.contains { $0.id == id } ? [] : [(id, "Ulanmagan mikrofon")] } ?? []))
        toggle(.whisper, $store.settings.whisper)
        Heading("Tovush")
        toggle(.sounds, $store.settings.sounds)
        if store.settings.sounds {
            row(.volume) {
                Slider(value: $store.settings.soundVolume, in: 0.1...1) { if !$0 { Chime.start(store.settings.soundVolume) } }.frame(width: 190).accessibilityLabel(Opt.volume.title)
            }
        }
        toggle(.duck, $store.settings.duck)
    }

    // MARK: Matn

    private static let sample = "Eee, salom. Ertaga soat o'nda uchrashamiz. Yangi qator. Taqdimotni tayyorlab qo'y."

    @ViewBuilder private var text: some View {
        let s = store.settings, out = TextRules(s).apply(Self.sample) + (s.pressEnter ? " ↩" : "")
        HStack(spacing: 0) {
            side("Aytganingiz", "eee salom ertaga soat o'nda uchrashamiz yangi qator taqdimotni tayyorlab qo'y")
            side("Yoziladi", out).background(Color.soft).contentTransition(.opacity).animation(.smooth(duration: 0.25), value: out)
        }
        .clipShape(.rect(cornerRadius: 16)).overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Color.line)).padding(.top, 24)
        Heading("Tozalash")
        toggle(.fillers, $store.settings.removeFillers)
        toggle(.capitalize, $store.settings.capitalize)
        toggle(.dot, $store.settings.finalDot)
        toggle(.commands, $store.settings.commands)
        Heading("Joyiga qo'yish")
        toggle(.space, $store.settings.trailingSpace)
        toggle(.enter, $store.settings.pressEnter)
        toggle(.clipboard, $store.settings.keepClipboard)
        row(.method) { Seg(options: [(false, "⌘V"), (true, "Harflab yozish")], value: $store.settings.typeLetters) }
    }

    private func side(_ title: String, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.system(size: 13)).foregroundStyle(Color.mute)
            Text(text).font(.system(size: 16)).lineSpacing(3).fixedSize(horizontal: false, vertical: true)
        }
        .padding(18).frame(maxWidth: .infinity, minHeight: 132, alignment: .topLeading)
    }

    // MARK: Ko'rinish

    @ViewBuilder private var look: some View {
        WaveView(kind: .preview, settings: store.settings)
            .frame(height: 320)
            .background(LinearGradient(colors: day ? [Color(red: 0.95, green: 0.95, blue: 0.99), Color(red: 0.8, green: 0.82, blue: 0.92)] : [Color(red: 0.2, green: 0.22, blue: 0.4), Color(red: 0.09, green: 0.1, blue: 0.18)], startPoint: .top, endPoint: .bottom))
            .clipShape(.rect(cornerRadius: 18)).overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Color.line))
            .overlay(alignment: .topTrailing) {
                Button { withAnimation { day.toggle() } } label: {
                    Image(systemName: day ? "moon.fill" : "sun.max.fill").foregroundStyle(.white).frame(width: 30, height: 30).background(.black.opacity(0.45), in: .circle)
                }
                .buttonStyle(.plain).padding(22).help(day ? "Qorong'i fonda ko'rish" : "Yorug' fonda ko'rish").accessibilityLabel("Namuna fonini almashtirish")
            }
            .padding(.top, 22)
        Heading("To'lqin")
        row(.palette) {
            HStack(spacing: 11) {
                ForEach(Array(Palette.all.enumerated()), id: \.offset) { i, p in
                    let c = [p.deep, p.light, p.mid, p.deep].map { Color(.sRGB, red: Double($0.x), green: Double($0.y), blue: Double($0.z)) }
                    Button { store.settings.palette = i } label: {
                        Circle().fill(AngularGradient(colors: c, center: .center)).frame(width: 32, height: 32).overlay(Circle().strokeBorder(Color.line2))
                            .padding(4).overlay(Circle().strokeBorder(store.settings.palette == i ? Color.acc : .clear, lineWidth: 2))
                    }
                    .buttonStyle(.plain).help(p.name).accessibilityLabel(p.name).accessibilityAddTraits(store.settings.palette == i ? .isSelected : [])
                }
            }
        }
        row(.size) { Seg(options: [(0, "Kichik"), (1, "O'rta"), (2, "Katta")], value: $store.settings.size) }
        toggle(.liveText, $store.settings.liveText)
        toggle(.check, $store.settings.check)
        Heading("Ekran")
        toggle(.glow, $store.settings.glow)
        row(.shade) { Slider(value: $store.settings.shade, in: 0...1).frame(width: 190).accessibilityLabel(Opt.shade.title) }
        Heading("Ilova oynasi")
        row(.theme) { Seg(options: [(.system, "Tizimdagidek"), (.light, "Yorug'"), (.dark, "Qorong'i")], value: $store.settings.theme) }
    }

    // MARK: Tizim

    @ViewBuilder private var system: some View {
        Heading("Tizim")
        toggle(.login, Binding(get: { login }, set: setLogin))
        toggle(.dock, $store.settings.dock)
        toggle(.eco, $store.settings.eco)
        menu(.free, $store.settings.freeAfter, [(0, "O'chirilgan"), (10, "10 daqiqadan keyin"), (60, "1 soatdan keyin")])
        Heading("Maxfiylik")
        toggle(.keep, $store.settings.keepHistory)
        menu(.days, $store.settings.keepDays, [(7, "7 kun"), (30, "30 kun"), (0, "Doim")])
        row(.transfer) {
            HStack(spacing: 8) {
                Button("Saqlash", action: export).buttonStyle(Pill(kind: .quiet))
                Button("Yuklash", action: load).buttonStyle(Pill(kind: .quiet))
            }
        }
        row(.clear) {
            Button("O'chirish") { confirmClear = true }.buttonStyle(Pill(kind: .danger)).disabled(store.history.isEmpty)
                .confirmationDialog("Butun tarix o'chirilsinmi?", isPresented: $confirmClear) {
                    Button("O'chirish", role: .destructive) { store.clearHistory() }
                    Button("Bekor qilish", role: .cancel) {}
                } message: { Text("Qadab qo'yilganlar ham o'chadi. Buni qaytarib bo'lmaydi.") }
        }
        HStack(spacing: 6) {
            Text("Votex \(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "")")
            Text("·")
            Link("Dvigatel: TinyASR (GPL-3.0)", destination: URL(string: "https://github.com/dkaraush/tinyasr")!)
        }
        .font(.system(size: 12.5)).foregroundStyle(Color.mute).padding(.top, 24)
    }

    private func setLogin(_ on: Bool) {
        do {
            if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch { problem = error.localizedDescription }
        login = SMAppService.mainApp.status == .enabled
    }

    private func export() {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "Votex sozlamalari.json"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do { try store.export(to: url) } catch { problem = error.localizedDescription }
    }

    private func load() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do { try store.import(from: url) } catch { problem = (error as? RecognizerError)?.description ?? "Faylni o'qib bo'lmadi." }
    }
}

/// Mikrofonni tekshirish. Faqat tugma bosilganda yoqiladi, 20 soniyadan keyin yoki sahifadan chiqilganda o'chadi.
private struct LevelTest: View {
    let settings: Settings
    let busy: Bool
    @State private var mic = Microphone()
    @State private var meter = LevelMeter()
    @State private var on = false

    var body: some View {
        HStack(spacing: 14) {
            if on {
                TimelineView(.animation(minimumInterval: 1 / 30)) { c in
                    let level = meter.sample(at: c.date.timeIntervalSinceReferenceDate)
                    HStack(spacing: 3) {
                        ForEach(0..<24, id: \.self) { i in RoundedRectangle(cornerRadius: 2).fill(Double(i) / 24 < level ? Color.acc : .line2).frame(width: 5, height: 26) }
                    }
                }
                .accessibilityHidden(true)
            }
            Button(on ? "To'xtatish" : "Sinab ko'rish") { on ? stop() : start() }.buttonStyle(Pill(kind: .quiet)).disabled(busy)
        }
        .onDisappear(perform: stop)
        .onChange(of: busy) { if busy { stop() } }
        .onChange(of: settings) { if on { start() } }
    }

    private func start() {
        meter.reset()
        on = true
        let meter = meter
        mic.start(uid: settings.microphone, gain: settings.whisper ? 5 : 1, onAudio: { pcm in DispatchQueue.main.async { meter.feed(pcm) } },
                  onError: { _ in DispatchQueue.main.async { stop() } })
        DispatchQueue.main.asyncAfter(deadline: .now() + 20, execute: stop)
    }
    private func stop() { on = false; mic.stop() }
}
