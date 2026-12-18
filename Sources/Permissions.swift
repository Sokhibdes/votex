import AppKit
import AVFoundation
import Observation

@Observable final class Permissions {
    private(set) var microphone = false
    private(set) var accessibility = false
    @ObservationIgnored var onAccessibility: () -> Void = {}
    @ObservationIgnored private var timer: Timer?

    var ready: Bool { microphone && accessibility }

    init(fake: Bool? = nil) {
        if let fake { microphone = fake; accessibility = fake } else { refresh() }
    }

    /// macOS ruxsat o'zgarganini xabar qilmaydi, shuning uchun tekshirib turamiz.
    func watch() {
        if accessibility { onAccessibility() }
        timer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { [weak self] _ in self?.refresh() }
    }

    private func refresh() {
        let mic = AVCaptureDevice.authorizationStatus(for: .audio) == .authorized
        let ax = AXIsProcessTrusted()
        if mic != microphone { microphone = mic }
        if ax != accessibility {
            accessibility = ax
            if ax { onAccessibility() }
        }
    }

    func requestMicrophone() {
        if AVCaptureDevice.authorizationStatus(for: .audio) == .notDetermined {
            AVCaptureDevice.requestAccess(for: .audio) { _ in DispatchQueue.main.async { self.refresh() } }
        } else {
            open("Privacy_Microphone")
        }
    }

    func requestAccessibility() {
        let prompt = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        _ = AXIsProcessTrustedWithOptions([prompt: true] as CFDictionary)
        open("Privacy_Accessibility")
    }

    private func open(_ pane: String) {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?\(pane)")!)
    }
}
