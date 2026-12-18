import SwiftUI

/// Menyu satridagi belgi bosilganda ochiladigan panel: holat, oxirgi matn, til.
struct MenuView: View {
    @Bindable var store: Store
    let permissions: Permissions
    let hud: HUDModel
    let open: () -> Void
    let quit: () -> Void
    @State private var copied = false

    private var hint: String {
        let k = store.settings.key.title
        return store.settings.press == .tap ? "\(k) ni bir marta bosing" : "\(k) ni bosib turing"
    }

    var body: some View {
        let live = hud.phase == .listening
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                Circle().fill(live ? Color.pink : permissions.ready ? Color(red: 0.24, green: 0.86, blue: 0.59) : .orange).frame(width: 8, height: 8)
                VStack(alignment: .leading, spacing: 1) {
                    Text(live ? "Tinglayapman" : permissions.ready ? "Tayyor" : "Ruxsat kerak").fontWeight(.semibold)
                    Text(permissions.ready ? hint : "Votexni ochib, ruxsat bering").font(.system(size: 12)).foregroundStyle(Color.mute)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 1) {
                    Text("\(store.wordsToday)").wide(17).monospacedDigit()
                    Text("so'z bugun").font(.system(size: 11.5)).foregroundStyle(Color.mute)
                }
                .accessibilityElement(children: .combine)
            }
            .padding(.horizontal, 14).padding(.top, 14).padding(.bottom, 12)

            if let last = store.history.first {
                HStack(alignment: .top, spacing: 8) {
                    Text(last.text).font(.system(size: 12.5)).lineLimit(2).frame(maxWidth: .infinity, alignment: .leading)
                    IconButton(icon: copied ? "checkmark" : "doc.on.doc", label: "Oxirgi matnni nusxalash", on: copied) {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(last.text, forType: .string)
                        copied = true
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { copied = false }
                    }
                }
                .padding(.leading, 12).padding(.trailing, 6).padding(.vertical, 8)
                .background(Color.hover, in: .rect(cornerRadius: 10)).padding(.horizontal, 8).padding(.bottom, 6)
            }

            Text("Til").font(.system(size: 12, weight: .medium)).foregroundStyle(Color.mute).padding(.leading, 16).padding(.top, 8).padding(.bottom, 3)
            ForEach(SpeechMode.allCases, id: \.self) { m in
                MenuRow(title: m.title, on: m == store.settings.mode) { store.settings.mode = m }
            }
            Color.line.frame(height: 1).padding(.vertical, 6)
            MenuRow(title: "Votexni ochish", icon: "macwindow", action: open)
            MenuRow(title: "Chiqish", icon: "power", action: quit)
        }
        .padding(.bottom, 6)
        .font(.system(size: 13.5))
        .foregroundStyle(Color.ink)
        .frame(width: 316)
        .background(Color.side)
        .clipShape(.rect(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Color.line2))
    }
}

private struct MenuRow: View {
    let title: String
    var icon: String?
    var on = false
    var hint: String?
    let action: () -> Void
    @State private var hover = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: icon ?? "checkmark").font(.system(size: 12, weight: icon == nil ? .bold : .regular))
                    .foregroundStyle(icon == nil ? Color.acc : hover ? .ink : .mute).opacity(icon != nil || on ? 1 : 0).frame(width: 16)
                Text(title).fontWeight(on ? .medium : .regular).lineLimit(1)
                Spacer(minLength: 8)
                if let hint { Text(hint).font(.system(size: 12)).foregroundStyle(Color.mute) }
            }
            .padding(.horizontal, 10).frame(height: 32)
            .background(hover ? Color.soft : .clear, in: .rect(cornerRadius: 8)).contentShape(.rect)
        }
        .buttonStyle(.plain).padding(.horizontal, 6).onHover { hover = $0 }
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// Belgi ostida ochiladigan chegarasiz oyna. Tashqariga bosilsa yoki Esc bosilsa yopiladi.
final class MenuPanel: NSPanel {
    private var monitors: [Any] = []
    var onClose: () -> Void = {}

    init(content: some View) {
        super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        level = .popUpMenu
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        isReleasedWhenClosed = false
        animationBehavior = .utilityWindow
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        let host = NSHostingController(rootView: content)
        host.safeAreaRegions = []
        contentViewController = host
    }

    override var canBecomeKey: Bool { true }
    override func cancelOperation(_ sender: Any?) { dismiss() }
    override func resignKey() { super.resignKey(); dismiss() }

    func show(under button: NSView) {
        guard let w = button.window else { return }
        let anchor = w.convertToScreen(button.convert(button.bounds, to: nil))
        let size = contentViewController!.view.fittingSize
        let screen = w.screen?.visibleFrame ?? .infinite
        let x = min(max(anchor.midX - size.width / 2, screen.minX + 8), screen.maxX - size.width - 8)
        setFrame(NSRect(x: x, y: anchor.minY - size.height - 6, width: size.width, height: size.height), display: true)
        makeKeyAndOrderFront(nil)
        monitors = [NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in self?.dismiss() }].compactMap { $0 }
    }

    func dismiss() {
        guard isVisible else { return }
        monitors.forEach(NSEvent.removeMonitor)
        monitors = []
        orderOut(nil)
        onClose()
    }
}
