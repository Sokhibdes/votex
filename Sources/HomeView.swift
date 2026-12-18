import SwiftUI

struct HomeView: View {
    let store: Store
    let permissions: Permissions
    let hud: HUDModel
    let go: (Page) -> Void

    private var headline: String {
        switch store.settings.press {
        case .hold, .both: return "Bosib turing va gapiring"
        case .tap: return "Bir marta bosing va gapiring"
        }
    }
    private var hint: String {
        switch store.settings.press {
        case .hold: return "Qo'yib yuborsangiz, matn kursor turgan joyga tushadi."
        case .tap: return "Yana bossangiz, matn kursor turgan joyga tushadi."
        case .both: return "Qo'yib yuborsangiz, matn kursor turgan joyga tushadi. Uzoq gapirmoqchi bo'lsangiz, bir marta bosib qo'ying."
        }
    }

    var body: some View {
        Scroller {
            VStack(alignment: .leading, spacing: 0) {
                ZStack(alignment: .top) {
                    WaveView(kind: .ambient, settings: store.settings, hud: hud).frame(height: 190).padding(.top, 106)
                    HStack(alignment: .top, spacing: 30) {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(headline).wide(34).accessibilityAddTraits(.isHeader)
                            Text(hint).foregroundStyle(Color.mute).frame(maxWidth: 430, alignment: .leading).fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer()
                        KeyCap(key: store.settings.key, pressed: hud.phase == .listening) { go(.key) }
                    }
                    .padding(.horizontal, 44).padding(.top, 42)
                }
                VStack(alignment: .leading, spacing: 0) {
                    if !permissions.ready { warning.padding(.bottom, 24) }
                    stats
                    Color.line.frame(height: 1).padding(.top, 26)
                    recent
                }
                .padding(.horizontal, 44).padding(.bottom, 44)
            }
        }
        .scrollContentBackground(.hidden)
    }

    private var warning: some View {
        HStack(spacing: 12) {
            Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
            Text(permissions.microphone ? "Votex tugmani sezishi uchun Accessibility ruxsati kerak." : "Votex sizni eshitishi uchun mikrofon ruxsati kerak.")
            Spacer()
            Button("Ruxsat berish") { permissions.microphone ? permissions.requestAccessibility() : permissions.requestMicrophone() }.buttonStyle(Pill())
        }
        .padding(14).background(.orange.opacity(0.12), in: .rect(cornerRadius: 14))
    }

    private var stats: some View {
        HStack(alignment: .bottom, spacing: 56) {
            VStack(alignment: .leading, spacing: 4) {
                Text("\(store.wordsToday)").wide(58, .bold).monospacedDigit().contentTransition(.numericText()).animation(.smooth, value: store.wordsToday)
                Text("so'z bugun").foregroundStyle(Color.mute)
                HStack(alignment: .top, spacing: 26) {
                    small(store.wordsPerMinute.map(String.init) ?? "–", "so'z / daqiqa")
                    small(saved, "tejalgan vaqt").help("Qo'lda daqiqasiga 40 so'z yozish bilan solishtirganda")
                    small("\(store.streak) kun", "ketma-ket")
                }
                .padding(.top, 16)
            }
            .fixedSize()
            DotChart(days: store.fortnight)
        }
    }

    private var saved: String {
        let m = store.minutesSaved
        return m < 60 ? "\(m) daq" : "\(m / 60) s \(m % 60) d"
    }

    private func small(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value).wide(19).monospacedDigit()
            Text(label).font(.system(size: 12.5)).foregroundStyle(Color.mute)
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var recent: some View {
        HStack {
            Heading("Oxirgilari")
            Spacer()
            if !store.history.isEmpty { Button("Hammasi") { go(.history) }.buttonStyle(.plain).fontWeight(.medium).foregroundStyle(Color.acc).padding(.top, 26) }
        }
        if store.history.isEmpty {
            Text(store.settings.keepHistory ? "Birinchi diktovkangiz shu yerda ko'rinadi." : "Tarixni saqlash o'chirilgan.").foregroundStyle(Color.mute).padding(.top, 8)
        } else {
            VStack(spacing: 0) {
                ForEach(store.history.prefix(4)) { EntryRow(entry: $0, store: store).transition(.move(edge: .top).combined(with: .opacity)) }
            }
            .animation(.spring(duration: 0.4, bounce: 0.15), value: store.history)
        }
    }
}

/// Haqiqiy tugma bosilganda ekranda ham bosiladi.
struct KeyCap: View {
    let key: KeySpec
    let pressed: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Color.line2).offset(y: 7)
                RoundedRectangle(cornerRadius: 22, style: .continuous).fill(pressed ? Color.fill : .raise)
                    .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(Color.line2))
                    .overlay {
                        VStack(spacing: 4) {
                            Text(key.symbol).font(.system(size: 32, weight: .medium))
                            Text(key.name).font(.system(size: 12)).foregroundStyle(pressed ? .white : Color.mute)
                        }
                        .foregroundStyle(pressed ? .white : Color.ink)
                    }
                    .offset(y: pressed ? 6 : 0)
            }
            .frame(width: 108, height: 98).contentShape(.rect)
        }
        .buttonStyle(.plain).animation(.spring(duration: 0.22, bounce: 0.3), value: pressed)
        .help("Tugmani o'zgartirish").accessibilityLabel("Diktovka tugmasi: \(key.title). O'zgartirish")
    }
}

/// Oxirgi 14 kun: har bir nuqta bir hovuch so'z, zarrachalar kabi tepadan tushadi.
struct DotChart: View {
    let days: [(date: Date, words: Int)]
    @State private var shown = WaveHost.snapshot
    @State private var hover: Int?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private static let names = ["Yak", "Du", "Se", "Cho", "Pay", "Ju", "Sha"]

    /// Eng baland ustun 12 nuqtadan oshmaydigan chiroyli qadam.
    private var step: Int {
        let top = days.map(\.words).max() ?? 0
        return [10, 20, 25, 50, 80, 100, 150, 200, 300, 500, 1000].first { top <= $0 * 12 } ?? top / 12 + 1
    }

    var body: some View {
        let step = step
        HStack(alignment: .bottom, spacing: 0) {
            ForEach(Array(days.enumerated()), id: \.offset) { i, d in
                let today = i == days.count - 1
                VStack(spacing: 4) {
                    Text("\(d.words)").font(.system(size: 11.5, weight: .semibold)).monospacedDigit().opacity(hover == i ? 1 : 0)
                    ForEach(0..<(d.words == 0 ? 0 : max(1, min(12, (d.words + step / 2) / step))), id: \.self) { j in
                        Circle().fill(Color.acc).frame(width: 8, height: 8).opacity(shown ? (today || hover == i ? 1 : 0.45) : 0)
                            .offset(y: shown ? 0 : -40)
                            .animation(reduceMotion ? nil : .spring(duration: 0.5, bounce: 0.2).delay(Double(i) * 0.02 + Double(j) * 0.015), value: shown)
                    }
                    Text(today ? "Bugun" : Self.names[Calendar.current.component(.weekday, from: d.date) - 1])
                        .font(.system(size: 11.5, weight: today ? .semibold : .regular)).foregroundStyle(today ? Color.ink : .mute).fixedSize().padding(.top, 4)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom).contentShape(.rect)
                .onHover { hover = $0 ? i : hover == i ? nil : hover }
                .accessibilityElement().accessibilityLabel("\(d.date.formatted(date: .abbreviated, time: .omitted)): \(d.words) so'z")
            }
        }
        .frame(height: 184).onAppear { shown = true }
    }
}
