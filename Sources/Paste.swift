import AppKit

/// Matnni kursor turgan joyga qo'yadi: ⌘V orqali (avvalgi clipboard qaytariladi) yoki harflab.
enum Paste {
    static func insert(_ text: String, _ s: Settings) {
        if s.typeLetters {
            type(text)
            if s.keepClipboard { put(text) }
        } else {
            paste(text, keep: s.keepClipboard)
        }
        guard s.pressEnter else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { press(36) }
    }

    private static let source = CGEventSource(stateID: .privateState)

    private static func press(_ key: CGKeyCode, _ flags: CGEventFlags = []) {
        for isDown in [true, false] {
            let e = CGEvent(keyboardEventSource: source, virtualKey: key, keyDown: isDown)
            e?.flags = flags
            e?.post(tap: .cghidEventTap)
        }
    }

    private static func put(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }

    private static func type(_ text: String) {
        for (i, line) in text.components(separatedBy: "\n").enumerated() {
            if i > 0 { press(36, .maskShift) } // chatda xabar jo'nab ketmasin
            let units = Array(line.utf16)
            for start in stride(from: 0, to: units.count, by: 16) {
                let part = Array(units[start..<min(start + 16, units.count)])
                for isDown in [true, false] {
                    let e = CGEvent(keyboardEventSource: source, virtualKey: 0, keyDown: isDown)
                    e?.flags = []
                    e?.keyboardSetUnicodeString(stringLength: part.count, unicodeString: part)
                    e?.post(tap: .cghidEventTap)
                }
                usleep(1500) // ba'zi dasturlar tez kelgan harflarni yutib yuboradi
            }
        }
    }

    private static func paste(_ text: String, keep: Bool) {
        let pb = NSPasteboard.general
        if keep { put(text); press(9, .maskCommand); return }
        let saved: [NSPasteboardItem] = (pb.pasteboardItems ?? []).map { item in
            let copy = NSPasteboardItem()
            for type in item.types { if let d = item.data(forType: type) { copy.setData(d, forType: type) } }
            return copy
        }
        pb.clearContents()
        let item = NSPasteboardItem()
        item.setString(text, forType: .string)
        // Clipboard tarixi dasturlari buni saqlamasligi uchun.
        item.setData(Data(), forType: NSPasteboard.PasteboardType("org.nspasteboard.TransientType"))
        pb.writeObjects([item])
        let ours = pb.changeCount
        press(9, .maskCommand)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
            guard pb.changeCount == ours else { return }
            pb.clearContents()
            if !saved.isEmpty { pb.writeObjects(saved) }
        }
    }
}
