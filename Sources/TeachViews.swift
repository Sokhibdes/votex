import SwiftUI
import UniformTypeIdentifiers

/// Lug'at va tayyor matnlar: ikkalasi ham "bu → bu" ro'yxati.
struct PairsView: View {
    enum Kind { case dictionary, snippets }
    let store: Store
    let kind: Kind
    @State private var from = ""
    @State private var to = ""

    private var list: [Replacement] { kind == .dictionary ? store.replacements : store.snippets }
    private var valid: Bool { ![from, to].contains { $0.trimmingCharacters(in: .whitespaces).isEmpty } }

    var body: some View {
        PageFrame(title: kind == .dictionary ? "Lug'at" : "Tayyor matnlar",
                  note: kind == .dictionary
                  ? "Ism yoki atama noto'g'ri yozilsa, to'g'risini o'rgating. Qo'shimchalar ham saqlanadi: “Gitxab → GitHub” bo'lsa, “Gitxabdan” ham to'g'rilanadi."
                  : "Qisqa iborani aytasiz, o'rniga butun matn yoziladi. Manzil, imzo va havolalar uchun qulay.") {
            HStack(spacing: 10) {
                Field(prompt: kind == .dictionary ? "Qanday yozilyapti" : "Aytiladigan ibora", text: $from)
                Image(systemName: "arrow.right").foregroundStyle(Color.mute)
                if kind == .dictionary { Field(prompt: "Qanday bo'lishi kerak", text: $to) } else { long }
                Button("Qo'shish", action: add).buttonStyle(Pill()).disabled(!valid)
            }
            .onSubmit(add).padding(.top, 24).padding(.bottom, 12)
            if list.isEmpty {
                Text(kind == .dictionary ? "Lug'at hozircha bo'sh." : "Masalan: “mening manzilim” → to'liq manzilingiz.").foregroundStyle(Color.mute).padding(.vertical, 20)
            }
            ForEach(list) { r in
                PairRow(pair: r, stacked: kind == .snippets) { withAnimation(.smooth) { store.delete(r) } }
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .animation(.spring(duration: 0.35, bounce: 0.15), value: list)
    }

    /// Tayyor matn bir necha qatorli bo'lishi mumkin (⌥↩).
    private var long: some View {
        TextField("", text: $to, axis: .vertical)
            .textFieldStyle(.plain).lineLimit(1...5).placeholder("Yoziladigan matn", to).accessibilityLabel("Yoziladigan matn").padding(.horizontal, 12).padding(.vertical, 9)
            .background(Color.raise, in: .rect(cornerRadius: 10)).overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Color.line2))
            .help("Yangi qator: ⌥↩")
    }

    private func add() {
        guard valid else { return }
        kind == .dictionary ? store.addReplacement(from: from, to: to) : store.addSnippet(from: from, to: to)
        (from, to) = ("", "")
    }
}

private struct PairRow: View {
    let pair: Replacement
    let stacked: Bool
    let delete: () -> Void
    @State private var hover = false
    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                if stacked {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(pair.from).fontWeight(.medium)
                        Text(pair.to).font(.system(size: 13)).foregroundStyle(Color.mute)
                    }
                } else {
                    Text(pair.from).foregroundStyle(Color.mute)
                    Image(systemName: "arrow.right").font(.system(size: 10)).foregroundStyle(Color.mute)
                    Text(pair.to).fontWeight(.medium)
                }
                Spacer()
                IconButton(icon: "trash", label: "O'chirish", action: delete).opacity(hover ? 1 : 0)
            }
            .padding(.vertical, 11)
            Color.line.frame(height: 1)
        }
        .contentShape(.rect).onHover { hover = $0 }
    }
}

struct AppsView: View {
    let store: Store

    /// Hozir ochiq turgan dasturlar: eng kerakligi odatda shular orasida.
    private var running: [(id: String, name: String)] {
        NSWorkspace.shared.runningApplications.filter { $0.activationPolicy == .regular }
            .compactMap { a in a.bundleIdentifier.map { ($0, a.localizedName ?? $0) } }
            .filter { a in a.0 != Bundle.main.bundleIdentifier && !store.rules.contains { $0.bundle == a.0 } }.sorted { $0.1 < $1.1 }
    }

    var body: some View {
        PageFrame(title: "Ilovalar", note: "Har bir dastur uchun til va yozish uslubini alohida tanlang. Votex qaysi dasturda ekaningizni o'zi biladi.") {
            Heading("Qoidalar")
            if store.rules.isEmpty {
                Text("Hali qoida yo'q: hamma joyda asosiy til va sozlamalar ishlaydi.").foregroundStyle(Color.mute).padding(.vertical, 12)
            }
            ForEach(store.rules) { r in
                RuleRow(rule: Binding(get: { r }, set: { store.save($0) })) { withAnimation(.smooth) { store.delete(r) } }
            }
            Menu {
                ForEach(running, id: \.id) { a in Button(a.name) { withAnimation(.smooth) { store.save(AppRule(bundle: a.id, name: a.name)) } } }
                Divider()
                Button("Boshqa dastur…", action: choose)
            } label: {
                Text("Ilova qo'shish").fontWeight(.medium).foregroundStyle(.white).padding(.horizontal, 15).frame(height: 34).background(Color.fill, in: .rect(cornerRadius: 10)).contentShape(.rect)
            }
            .menuStyle(.button).buttonStyle(.plain).fixedSize().padding(.top, 20)
        }
    }

    private func choose() {
        let panel = NSOpenPanel()
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        panel.allowedContentTypes = [.application]
        guard panel.runModal() == .OK, let url = panel.url, let id = Bundle(url: url)?.bundleIdentifier else { return }
        if !store.rules.contains(where: { $0.bundle == id }) { store.save(AppRule(bundle: id, name: FileManager.default.displayName(atPath: url.path))) }
    }
}

private struct RuleRow: View {
    @Binding var rule: AppRule
    let delete: () -> Void
    @State private var hover = false
    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 14) {
                AppIcon(bundle: rule.bundle)
                VStack(alignment: .leading, spacing: 2) {
                    Text(rule.name).fontWeight(.medium).lineLimit(1)
                    Text(rule.style.note).font(.system(size: 12.5)).foregroundStyle(Color.mute).lineLimit(2)
                }
                Spacer(minLength: 8)
                IconButton(icon: "trash", label: "O'chirish", action: delete).opacity(hover ? 1 : 0)
                Picker("Til", selection: $rule.mode) {
                    Text("Asosiy til").tag(SpeechMode?.none)
                    ForEach(SpeechMode.allCases, id: \.self) { Text($0.short).tag(SpeechMode?.some($0)) }
                }
                .labelsHidden().frame(width: 136)
                Seg(options: AppRule.Style.allCases.map { ($0, $0.title) }, value: $rule.style)
                Toggle(rule.name, isOn: $rule.on).labelsHidden().toggleStyle(Switch())
            }
            .padding(.vertical, 12)
            Color.line.frame(height: 1)
        }
        .contentShape(.rect).onHover { hover = $0 }
    }
}
