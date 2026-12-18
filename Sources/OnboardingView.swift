import SwiftUI

struct OnboardingView: View {
    let store: Store
    let permissions: Permissions
    let hud: HUDModel
    @State private var sample = ""
    @State private var shown = false
    @FocusState private var focus: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 30) {
            VStack(spacing: 14) {
                WaveView(kind: .ambient, settings: store.settings, hud: hud).frame(width: 640, height: 130)
                Text("Gapiring, Votex yozadi").wide(32)
                Text("Ikkita ruxsat kerak, keyin darhol sinab ko'rasiz.").font(.title3).foregroundStyle(Color.mute)
            }
            VStack(spacing: 0) {
                row("mic", "Mikrofon", "Faqat tugmani bosib turganingizda yoqiladi.", permissions.microphone, permissions.requestMicrophone)
                Color.line.frame(height: 1).padding(.leading, 54)
                row("keyboard", "Accessibility", "Tugmani sezish va matnni kursor turgan joyga qo'yish uchun.", permissions.accessibility, permissions.requestAccessibility)
            }
            .background(Color.raise, in: .rect(cornerRadius: 16))
            .frame(maxWidth: 520)
            if permissions.ready { tryout.transition(.offset(y: 14).combined(with: .opacity)) }
        }
        .padding(40)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .opacity(shown ? 1 : 0)
        .offset(y: shown || reduceMotion ? 0 : 18)
        .animation(.spring(duration: 0.5, bounce: 0.15), value: permissions.ready)
        .onAppear { withAnimation(.smooth(duration: 0.6)) { shown = true } }
    }

    private var tryout: some View {
        VStack(spacing: 16) {
            TextField("\(store.settings.key.title) tugmasini bosib turib, biror gap ayting", text: $sample, axis: .vertical)
                .textFieldStyle(.plain).font(.title3).lineLimit(2...3)
                .padding(14)
                .background(Color.raise, in: .rect(cornerRadius: 12))
                .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(focus ? Color.acc : .line2, lineWidth: focus ? 2 : 1))
                .focused($focus)
                .frame(maxWidth: 520)
                .onAppear { focus = true }
            Button(sample.isEmpty ? "O'tkazib yuborish" : "Boshlash") { store.onboarded = true }
                .buttonStyle(Pill())
        }
    }

    private func row(_ icon: String, _ title: String, _ note: String, _ ok: Bool, _ action: @escaping () -> Void) -> some View {
        HStack(spacing: 14) {
            Image(systemName: icon).font(.title3).foregroundStyle(Color.acc).frame(width: 24)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).fontWeight(.medium)
                Text(note).font(.callout).foregroundStyle(Color.mute)
            }
            Spacer()
            if ok {
                Image(systemName: "checkmark.circle.fill").font(.title2).foregroundStyle(Color.acc)
                    .transition(.scale(scale: 0.4).combined(with: .opacity)).accessibilityLabel("Berilgan")
            } else {
                Button("Ruxsat berish", action: action).buttonStyle(Pill())
            }
        }
        .padding(.horizontal, 16).padding(.vertical, 14)
        .animation(.spring(duration: 0.4, bounce: 0.35), value: ok)
    }
}
