import SwiftUI

enum Page: String, CaseIterable, Identifiable {
    case home, history, dictionary, snippets, apps, key, mic, text, look, system
    var id: Self { self }
    var title: String {
        switch self {
        case .home: return "Bosh sahifa"
        case .history: return "Tarix"
        case .dictionary: return "Lug'at"
        case .snippets: return "Tayyor matnlar"
        case .apps: return "Ilovalar"
        case .key: return "Tugma va til"
        case .mic: return "Mikrofon va tovush"
        case .text: return "Matn"
        case .look: return "Ko'rinish"
        case .system: return "Tizim va maxfiylik"
        }
    }
    var icon: String {
        switch self {
        case .home: return "waveform"
        case .history: return "clock.arrow.circlepath"
        case .dictionary: return "character.book.closed"
        case .snippets: return "bolt"
        case .apps: return "square.grid.2x2"
        case .key: return "keyboard"
        case .mic: return "mic"
        case .text: return "text.alignleft"
        case .look: return "sparkles"
        case .system: return "checkmark.shield"
        }
    }
    static let groups: [(String?, [Page])] = [(nil, [.home, .history]), ("Votexga o'rgating", [.dictionary, .snippets, .apps]),
                                              ("Sozlamalar", [.key, .mic, .text, .look, .system])]
}

struct MainView: View {
    let store: Store
    let permissions: Permissions
    let hud: HUDModel
    @State var page: Page = .home
    @State var searching = false
    @State private var target: Opt?
    @Namespace private var space

    var body: some View {
        Group {
            if store.onboarded { main.transition(.opacity) }
            else { OnboardingView(store: store, permissions: permissions, hud: hud).transition(.opacity) }
        }
        .animation(.smooth(duration: 0.45), value: store.onboarded)
        .tint(.fill)
        .foregroundStyle(Color.ink)
        .background(Color.page)
        .overlay { rim }
        .frame(minWidth: 1000, minHeight: 620)
    }

    private var main: some View {
        HStack(spacing: 0) {
            sidebar.frame(width: 224).background(Color.side).overlay(alignment: .trailing) { Color.line.frame(width: 1) }
            content.id(page)
                .transition(.offset(y: 10).combined(with: .opacity))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .overlay {
            if searching {
                SearchPalette { searching = false } pick: { go($0, $1) }.transition(.opacity)
            }
        }
        .background {
            Button("Qidirish") { withAnimation(.easeOut(duration: 0.15)) { searching.toggle() } }.keyboardShortcut("k").opacity(0).accessibilityHidden(true)
        }
    }

    private func go(_ p: Page, _ opt: Opt? = nil) {
        searching = false
        target = opt
        withAnimation(.smooth(duration: 0.28)) { page = p }
    }

    @ViewBuilder private var content: some View {
        switch page {
        case .home: HomeView(store: store, permissions: permissions, hud: hud) { go($0) }
        case .history: HistoryView(store: store)
        case .dictionary: PairsView(store: store, kind: .dictionary)
        case .snippets: PairsView(store: store, kind: .snippets)
        case .apps: AppsView(store: store)
        case .key, .mic, .text, .look, .system: SettingsPage(page: page, store: store, hud: hud, target: target)
        }
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 1) {
            Button { withAnimation(.easeOut(duration: 0.15)) { searching = true } } label: {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                    Text("Qidirish")
                    Spacer()
                    Text("⌘K").font(.system(size: 11, design: .monospaced)).padding(.horizontal, 5).padding(.vertical, 2)
                        .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(Color.line2))
                }
                .foregroundStyle(Color.mute).padding(.horizontal, 10).frame(height: 36)
                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Color.line)).contentShape(.rect)
            }
            .buttonStyle(.plain).padding(.bottom, 10)
            ForEach(Page.groups, id: \.1) { g in
                if let t = g.0 { Text(t).font(.system(size: 12, weight: .medium)).foregroundStyle(Color.mute).padding(.leading, 10).padding(.top, 14).padding(.bottom, 4) }
                ForEach(g.1) { item($0) }
            }
            Spacer(minLength: 12)
            status
        }
        .font(.system(size: 13.5))
        .padding(.horizontal, 12).padding(.top, 50).padding(.bottom, 12)
    }

    private func item(_ p: Page) -> some View {
        SideItem(page: p, on: p == page, space: space) { go(p) }
    }

    private var status: some View {
        @Bindable var store = store
        let live = hud.phase == .listening
        return Menu {
            Picker("Til", selection: $store.settings.mode) {
                ForEach(SpeechMode.allCases, id: \.self) { Text($0.title).tag($0) }
            }
            .pickerStyle(.inline)
        } label: {
            HStack(spacing: 10) {
                Circle().fill(live ? Color.pink : permissions.ready ? Color(red: 0.24, green: 0.86, blue: 0.59) : .orange).frame(width: 8, height: 8)
                VStack(alignment: .leading, spacing: 1) {
                    Text(live ? "Tinglayapman" : permissions.ready ? "Tayyor" : "Ruxsat kerak").fontWeight(.medium)
                    Text(store.settings.mode.short).font(.system(size: 12)).foregroundStyle(Color.mute)
                }
                Spacer()
                Image(systemName: "chevron.up.chevron.down").font(.system(size: 10)).foregroundStyle(Color.mute)
            }
            .padding(10)
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Color.line)).contentShape(.rect)
        }
        .menuStyle(.button).buttonStyle(.plain).accessibilityLabel("Nutq tili: \(store.settings.mode.short)")
    }

    /// Tinglayotganda oynaning cheti ham nurlanadi.
    private var rim: some View {
        let g = AngularGradient(colors: [.blue, .purple, .pink, .red, .orange, .pink, .blue], center: .center)
        // Blur o'rniga so'nib boruvchi chiziqlar: har kadrda butun oynani xiralashtirish qimmat.
        return g.mask {
            ZStack {
                ForEach(0..<18, id: \.self) { i in
                    RoundedRectangle(cornerRadius: 12).inset(by: CGFloat(i) * 2).strokeBorder(.white, lineWidth: 2).opacity(i == 0 ? 1 : 0.6 * pow(1 - Double(i) / 18, 2))
                }
            }
        }
        .opacity(hud.phase == .listening && store.settings.glow ? 1 : 0)
        .animation(.easeInOut(duration: 0.5), value: hud.phase)
        .allowsHitTesting(false).accessibilityHidden(true)
    }
}

private struct SideItem: View {
    let page: Page
    let on: Bool
    let space: Namespace.ID
    let action: () -> Void
    @State private var hover = false
    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: page.icon).frame(width: 18).foregroundStyle(on ? Color.acc : hover ? .ink : .mute)
                Text(page.title).fontWeight(on ? .medium : .regular).foregroundStyle(on || hover ? Color.ink : .mute)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 10).frame(height: 33)
            .background {
                if on { RoundedRectangle(cornerRadius: 9, style: .continuous).fill(Color.soft).matchedGeometryEffect(id: "side", in: space) }
                else if hover { RoundedRectangle(cornerRadius: 9, style: .continuous).fill(Color.hover) }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain).onHover { hover = $0 }.accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// ⌘K: sahifa va sozlamalarni nomi yoki izohi bo'yicha topadi.
struct SearchPalette: View {
    let close: () -> Void
    let pick: (Page, Opt?) -> Void
    @State var query = ""
    @State private var index = 0
    @FocusState private var focus: Bool

    private struct Hit: Identifiable {
        let page: Page, opt: Opt?
        var id: String { opt?.rawValue ?? page.rawValue + "-page" }
        var title: String { opt?.title ?? page.title }
    }
    private static let all = Page.allCases.map { Hit(page: $0, opt: nil) } + Opt.allCases.map { Hit(page: $0.page, opt: $0) }

    private var hits: [Hit] {
        let q = query.trimmingCharacters(in: .whitespaces)
        if q.isEmpty { return Self.all }
        let byTitle = Self.all.filter { $0.title.localizedCaseInsensitiveContains(q) }
        return byTitle + Self.all.filter { h in !byTitle.contains { $0.id == h.id } && "\(h.opt?.note ?? "") \(h.page.title)".localizedCaseInsensitiveContains(q) }
    }

    var body: some View {
        let hits = hits
        ZStack(alignment: .top) {
            Color.black.opacity(0.45).contentShape(.rect).onTapGesture(perform: close)
            VStack(spacing: 0) {
                TextField("", text: $query).textFieldStyle(.plain).placeholder("Sahifa yoki sozlamani yozing", query)
                    .font(.system(size: 17)).padding(.horizontal, 20).frame(height: 56).focused($focus)
                    .onKeyPress(.downArrow) { index = min(index + 1, hits.count - 1); return .handled }
                    .onKeyPress(.upArrow) { index = max(index - 1, 0); return .handled }
                    .onKeyPress(.escape) { close(); return .handled }
                    .onSubmit { if hits.indices.contains(index) { pick(hits[index].page, hits[index].opt) } }
                    .onChange(of: query) { index = 0 }
                Color.line.frame(height: 1)
                ScrollViewReader { proxy in
                    Scroller {
                        LazyVStack(spacing: 0) {
                            ForEach(Array(hits.enumerated()), id: \.element.id) { i, h in
                                Button { pick(h.page, h.opt) } label: {
                                    HStack(spacing: 12) {
                                        Image(systemName: h.page.icon).frame(width: 18).foregroundStyle(Color.mute)
                                        Text(h.title)
                                        Spacer()
                                        Text(h.opt == nil ? "Sahifa" : h.page.title).font(.system(size: 12)).foregroundStyle(Color.mute)
                                    }
                                    .padding(.horizontal, 13).frame(height: 38)
                                    .background(i == index ? Color.soft : .clear, in: .rect(cornerRadius: 9)).contentShape(.rect)
                                }
                                .buttonStyle(.plain).id(h.id)
                            }
                        }
                        .padding(6)
                        if hits.isEmpty { Text("Hech narsa topilmadi.").foregroundStyle(Color.mute).padding(30) }
                    }
                    .frame(height: 330)
                    .onChange(of: index) { if hits.indices.contains(index) { proxy.scrollTo(hits[index].id) } }
                }
            }
            .frame(width: 580).background(Color.raise, in: .rect(cornerRadius: 16)).clipShape(.rect(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Color.line2))
            .shadow(color: .black.opacity(0.4), radius: 40, y: 20).padding(.top, 96)
        }
        .onAppear { focus = true }
    }
}
