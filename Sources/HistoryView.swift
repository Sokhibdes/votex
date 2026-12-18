import SwiftUI

struct EntryRow: View {
    let entry: Entry
    let store: Store
    @State private var hover = false
    @State private var copied = false

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            AppIcon(bundle: entry.app)
            VStack(alignment: .leading, spacing: 3) {
                Text(entry.text).textSelection(.enabled).lineSpacing(2).frame(maxWidth: .infinity, alignment: .leading)
                Text([entry.appName, entry.date.formatted(.dateTime.hour(.twoDigits(amPM: .omitted)).minute(.twoDigits)), "\(entry.words) so'z"].compactMap { $0 }.joined(separator: " · "))
                    .font(.system(size: 12.5)).foregroundStyle(Color.mute)
            }
            HStack(spacing: 2) {
                IconButton(icon: entry.pinned == true ? "pin.fill" : "pin", label: entry.pinned == true ? "Qadashni bekor qilish" : "Qadab qo'yish", on: entry.pinned == true) { withAnimation { store.togglePin(entry) } }
                IconButton(icon: copied ? "checkmark" : "doc.on.doc", label: "Nusxalash", on: copied) {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(entry.text, forType: .string)
                    copied = true
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { copied = false }
                }
                IconButton(icon: "trash", label: "O'chirish") { withAnimation { store.delete(entry) } }
            }
            .opacity(hover || copied ? 1 : 0)
        }
        .padding(12)
        .background(hover ? Color.hover : .clear, in: .rect(cornerRadius: 12))
        .padding(.horizontal, -12)
        .onHover { hover = $0 }
        .animation(.easeOut(duration: 0.15), value: hover)
    }
}

struct HistoryView: View {
    let store: Store
    @State private var query = ""
    @State private var app: String?

    private var found: [Entry] {
        store.history.filter { (app == nil || $0.appName == app) && (query.isEmpty || $0.text.localizedCaseInsensitiveContains(query)) }
    }
    private var groups: [(title: String, entries: [Entry])] {
        let pinned = found.filter { $0.pinned == true }
        let days = Dictionary(grouping: found.filter { $0.pinned != true }) { Calendar.current.startOfDay(for: $0.date) }
            .sorted { $0.key > $1.key }.map { (title($0.key), $0.value) }
        return (pinned.isEmpty ? [] : [("Qadab qo'yilgan", pinned)]) + days
    }
    private var apps: [String] { Array(Set(store.history.compactMap(\.appName))).sorted() }

    private func title(_ day: Date) -> String {
        if Calendar.current.isDateInToday(day) { return "Bugun" }
        if Calendar.current.isDateInYesterday(day) { return "Kecha" }
        return day.formatted(.dateTime.day().month(.wide).year().locale(Locale(identifier: "uz_Latn_UZ")))
    }

    var body: some View {
        Scroller {
            LazyVStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text("Tarix").wide(28).accessibilityAddTraits(.isHeader)
                    Spacer()
                    Button("Faylga saqlash", action: export).buttonStyle(Pill(kind: .quiet)).disabled(found.isEmpty)
                }
                Field(prompt: "Aytganlaringizdan qidiring", text: $query, icon: "magnifyingglass").padding(.top, 20)
                if apps.count > 1 {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            chip("Hammasi", nil)
                            ForEach(apps, id: \.self) { chip($0, $0) }
                        }
                    }
                    .padding(.top, 14)
                }
                ForEach(groups, id: \.title) { g in
                    Heading(g.title)
                    ForEach(g.entries) { EntryRow(entry: $0, store: store) }
                }
                if found.isEmpty {
                    VStack(spacing: 8) {
                        Image(systemName: store.history.isEmpty ? "clock" : "magnifyingglass").font(.system(size: 26)).foregroundStyle(Color.acc)
                        Text(!store.history.isEmpty ? "Bunday yozuv topilmadi." : store.settings.keepHistory ? "Aytganlaringiz shu yerda saqlanadi." : "Tarixni saqlash sozlamalarda o'chirilgan.").foregroundStyle(Color.mute)
                    }
                    .frame(maxWidth: .infinity).padding(.top, 90)
                }
            }
            .padding(.horizontal, 44).padding(.top, 40).padding(.bottom, 56)
            .frame(maxWidth: 860, alignment: .leading).frame(maxWidth: .infinity)
        }
        .scrollContentBackground(.hidden)
    }

    private func chip(_ title: String, _ value: String?) -> some View {
        Button { withAnimation(.smooth(duration: 0.2)) { app = value } } label: {
            Text(title).padding(.horizontal, 12).frame(height: 28).foregroundStyle(app == value ? Color.ink : .mute)
                .background(app == value ? Color.soft : .clear, in: .capsule).overlay(Capsule().strokeBorder(app == value ? .clear : Color.line)).contentShape(.capsule)
        }
        .buttonStyle(.plain).accessibilityAddTraits(app == value ? .isSelected : [])
    }

    private func export() {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "Votex tarixi.txt"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        let text = found.map { "\($0.date.formatted(.iso8601.year().month().day().dateSeparator(.dash))) \($0.date.formatted(.dateTime.hour(.twoDigits(amPM: .omitted)).minute(.twoDigits)))  \($0.appName ?? "")\n\($0.text)\n" }.joined(separator: "\n")
        do { try text.write(to: url, atomically: true, encoding: .utf8) } catch { NSAlert(error: error).runModal() }
    }
}
