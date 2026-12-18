import SwiftUI

extension Color {
    private static func pair(_ dark: UInt32, _ light: UInt32, _ da: Double = 1, _ la: Double = 1) -> Color {
        func c(_ h: UInt32, _ a: Double) -> NSColor {
            NSColor(srgbRed: Double(h >> 16 & 255) / 255, green: Double(h >> 8 & 255) / 255, blue: Double(h & 255) / 255, alpha: a)
        }
        return Color(nsColor: NSColor(name: nil) { $0.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? c(dark, da) : c(light, la) })
    }
    static let page = pair(0x0b0b13, 0xfbfbfe), side = pair(0x10101a, 0xf1f1f8), raise = pair(0x1a1a28, 0xffffff)
    static let line = pair(0xffffff, 0x141430, 0.08, 0.08), line2 = pair(0xffffff, 0x141430, 0.15, 0.16)
    static let ink = pair(0xeeeef8, 0x15152a), mute = pair(0x9a9bb5, 0x62637d)
    static let acc = pair(0x8a86ff, 0x4f49e0), fill = pair(0x6560f5, 0x5a54ee)
    static let soft = pair(0x8a86ff, 0x5a54ee, 0.14, 0.1), hover = pair(0xffffff, 0x141430, 0.05, 0.04)
    static let warn = pair(0xff7d8c, 0xc92f45)
}

extension View {
    /// Sarlavha va raqamlar uchun keng shrift.
    func wide(_ size: CGFloat, _ weight: Font.Weight = .semibold) -> some View {
        font(.system(size: size, weight: weight).width(.expanded)).tracking(-size * 0.015)
    }

    /// Tizimdagi yordamchi yozuv bizning rangni olmaydi, shuning uchun o'zimiz chizamiz.
    func placeholder(_ prompt: String, _ text: String) -> some View {
        overlay(alignment: .leading) { if text.isEmpty { Text(prompt).foregroundStyle(Color.mute).lineLimit(1).allowsHitTesting(false).accessibilityHidden(true) } }
    }
}

/// Bir nechta variantdan bittasi. Tanlov belgisi sirg'alib o'tadi.
struct Seg<T: Hashable>: View {
    let options: [(T, String)]
    @Binding var value: T
    @Namespace private var space

    var body: some View {
        HStack(spacing: 2) {
            ForEach(options, id: \.0) { o in
                let on = o.0 == value
                Button { withAnimation(.spring(duration: 0.28, bounce: 0.15)) { value = o.0 } } label: {
                    Text(o.1).fontWeight(on ? .medium : .regular).foregroundStyle(on ? Color.ink : .mute)
                        .padding(.horizontal, 13).frame(height: 28).contentShape(.rect)
                        .background {
                            if on {
                                RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Color.raise)
                                    .shadow(color: .black.opacity(0.15), radius: 2, y: 1)
                                    .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Color.line2))
                                    .matchedGeometryEffect(id: "on", in: space)
                            }
                        }
                }
                .buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(3)
        .background(Color.hover, in: .rect(cornerRadius: 11))
        .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).strokeBorder(Color.line))
        .fixedSize()
    }
}

/// Oyna orqada turganda ham yoqilgani rangidan bilinadi.
struct Switch: ToggleStyle {
    func makeBody(configuration c: Configuration) -> some View {
        Button { withAnimation(.spring(duration: 0.28, bounce: 0.3)) { c.isOn.toggle() } } label: {
            Capsule().fill(c.isOn ? Color.fill : .line2).frame(width: 42, height: 25)
                .overlay(alignment: c.isOn ? .trailing : .leading) { Circle().fill(.white).shadow(color: .black.opacity(0.25), radius: 2, y: 1).padding(2) }
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .accessibilityRepresentation { Toggle(isOn: c.$isOn) { c.label } }
    }
}

struct Pill: ButtonStyle {
    enum Kind { case main, quiet, danger }
    var kind = Kind.main
    @Environment(\.isEnabled) private var enabled
    @State private var hover = false
    func makeBody(configuration c: Configuration) -> some View {
        c.label.fontWeight(.medium)
            .foregroundStyle(kind == .main ? .white : kind == .danger ? Color.warn : .ink)
            .padding(.horizontal, 15).frame(height: 34)
            .background(kind == .main ? Color.fill : hover ? .hover : .clear, in: .rect(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(kind == .main ? Color.clear : .line2))
            .brightness(hover && kind == .main ? 0.06 : 0)
            .scaleEffect(c.isPressed ? 0.97 : 1).opacity(enabled ? 1 : 0.4)
            .onHover { hover = $0 }
            .animation(.easeOut(duration: 0.14), value: hover)
            .contentShape(.rect)
    }
}

struct IconButton: View {
    let icon: String, label: String
    var on = false
    let action: () -> Void
    @State private var hover = false
    var body: some View {
        Button(action: action) {
            Image(systemName: icon).contentTransition(.symbolEffect(.replace)).font(.system(size: 13))
                .foregroundStyle(on ? Color.acc : hover ? .ink : .mute)
                .frame(width: 28, height: 28).background(hover ? Color.line : .clear, in: .rect(cornerRadius: 8)).contentShape(.rect)
        }
        .buttonStyle(.plain).onHover { hover = $0 }.help(label).accessibilityLabel(label)
    }
}

/// Yozish maydoni.
struct Field: View {
    let prompt: String
    @Binding var text: String
    var icon: String?
    @FocusState private var focus: Bool
    var body: some View {
        HStack(spacing: 8) {
            if let icon { Image(systemName: icon).foregroundStyle(Color.mute) }
            TextField("", text: $text).textFieldStyle(.plain).placeholder(prompt, text).focused($focus).accessibilityLabel(prompt)
        }
        .padding(.horizontal, 12).frame(height: 36)
        .background(Color.raise, in: .rect(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(focus ? Color.acc : .line2, lineWidth: focus ? 1.5 : 1))
        .contentShape(.rect).onTapGesture { focus = true }
    }
}

/// Suratga olishda (Snapshot) oddiy ustun: macOS aylanadigan qismni rasmga qo'shmaydi.
struct Scroller<Content: View>: View {
    @ViewBuilder let content: Content
    var body: some View {
        if WaveHost.snapshot { Color.clear.overlay(alignment: .top) { VStack(spacing: 0) { content }.fixedSize(horizontal: false, vertical: true) }.clipped() }
        else { ScrollView { content } }
    }
}

/// Sahifaning umumiy qolipi.
struct PageFrame<Content: View>: View {
    let title: String
    var note: String?
    @ViewBuilder let content: Content
    var body: some View {
        Scroller {
            VStack(alignment: .leading, spacing: 0) {
                Text(title).wide(28).foregroundStyle(Color.ink).accessibilityAddTraits(.isHeader)
                if let note { Text(note).foregroundStyle(Color.mute).frame(maxWidth: 560, alignment: .leading).fixedSize(horizontal: false, vertical: true).padding(.top, 6) }
                content
            }
            .padding(.horizontal, 44).padding(.top, 40).padding(.bottom, 56)
            .frame(maxWidth: 860, alignment: .leading).frame(maxWidth: .infinity)
        }
        .scrollContentBackground(.hidden)
    }
}

struct Heading: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View { Text(text).wide(16).foregroundStyle(Color.ink).padding(.top, 30).padding(.bottom, 4).accessibilityAddTraits(.isHeader) }
}

/// Ilovaning haqiqiy belgisi.
struct AppIcon: View {
    let bundle: String?
    var size: CGFloat = 30
    private static var cache: [String: NSImage] = [:]
    private var image: NSImage? {
        guard let bundle else { return nil }
        if let i = Self.cache[bundle] { return i }
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundle) else { return nil }
        let i = NSWorkspace.shared.icon(forFile: url.path)
        Self.cache[bundle] = i
        return i
    }
    var body: some View {
        Group {
            if let image { Image(nsImage: image).resizable().interpolation(.high) }
            else { RoundedRectangle(cornerRadius: size * 0.26).fill(Color.soft).overlay(Image(systemName: "waveform").font(.system(size: size * 0.42)).foregroundStyle(Color.acc)) }
        }
        .frame(width: size, height: size).accessibilityHidden(true)
    }
}
