import AppKit

/// Diktovka tugmalarini butun tizim bo'ylab kuzatadi (Accessibility ruxsati kerak).
/// Bosib turish: qo'yib yuborilganda tugaydi. Qo'lsiz: bir bosishda boshlanadi, yana bosilganda tugaydi.
final class Hotkey {
    var settings: Settings
    /// Yangi tugma tanlanayotganda diktovka boshlanmasin.
    static var suspended = false

    /// `true` qaytsa, yozish boshlandi. Parametr: ikkinchi til tugmasimi.
    var onStart: (Bool) -> Bool = { _ in false }
    var onFinish: () -> Void = {}
    var onCancel: () -> Void = {}
    /// Qisqa bosildi: yozuv qo'lsiz davom etadi.
    var onLatch: () -> Void = {}

    private var down: KeySpec?
    private var downAt = 0.0
    private var active = false
    private var latched = false
    private var monitors: [Any] = []

    init(settings: Settings) { self.settings = settings }

    func install() {
        guard monitors.isEmpty else { return }
        let mask: NSEvent.EventTypeMask = [.flagsChanged, .keyDown, .keyUp]
        if let m = NSEvent.addGlobalMonitorForEvents(matching: mask, handler: { [weak self] in self?.handle($0) }) { monitors.append(m) }
        if let m = NSEvent.addLocalMonitorForEvents(matching: mask, handler: { [weak self] in self?.handle($0); return $0 }) { monitors.append(m) }
    }

    /// Yozuv boshqa sabab bilan tugadi (vaqt, xato).
    func reset() { (active, latched) = (false, false) }

    private func handle(_ e: NSEvent) {
        if Self.suspended { return }
        let key = [settings.key, settings.key2].compactMap { $0 }.first { $0.code == e.keyCode }
        switch e.type {
        case .flagsChanged:
            guard let key, key.isModifier else { if down != nil { cancel() }; return }
            let held = e.modifierFlags.rawValue & key.bit != 0
            let others: NSEvent.ModifierFlags = [.command, .option, .control, .shift]
            if held {
                if down != nil, down != key { cancel() } else if e.modifierFlags.intersection(others).subtracting(key.flag).isEmpty { press(key, e.timestamp) }
            } else { release(key, e.timestamp) }
        case .keyDown:
            if let key { if !e.isARepeat { press(key, e.timestamp) } }
            else if e.keyCode == 53 { if active, settings.escCancels { cancel() } }
            else if down != nil { cancel() }
        case .keyUp: if let key { release(key, e.timestamp) }
        default: break
        }
    }

    func press(_ key: KeySpec, _ time: Double) {
        guard down == nil else { return }
        if active {
            reset()
            onFinish()
        } else if onStart(key == settings.key2) {
            (down, downAt, active, latched) = (key, time, true, settings.press == .tap)
        }
    }

    func release(_ key: KeySpec, _ time: Double) {
        guard down == key else { return }
        down = nil
        guard active, !latched else { return }
        if settings.press == .both, time - downAt < 0.3 {
            latched = true
            onLatch()
        } else {
            reset()
            onFinish()
        }
    }

    func cancel() {
        down = nil
        guard active else { return }
        reset()
        onCancel()
    }
}
