import AppKit
import Observation
import QuartzCore

/// Asosiy oynadagi tugma va to'lqin ham shu holatga qarab jonlanadi.
@Observable final class HUDModel {
    enum Phase { case hidden, listening, finishing, done, message }
    var phase = Phase.hidden
    @ObservationIgnored let meter = LevelMeter()
}

/// Butun ekranni qoplaydigan shaffof oyna. Sichqonchani ham, fokusni ham olmaydi.
/// Faqat ko'rinib turganda mavjud: yopilganda videoxotira bo'shaydi.
final class HUD: NSObject {
    let model = HUDModel()
    private let renderer: WaveRenderer?
    private var panel: NSPanel?
    private var metal: CAMetalLayer?
    private var link: CADisplayLink?
    private var generation = 0
    var settings = Settings()

    override init() {
        do { renderer = try WaveRenderer() } catch { NSLog("Votex HUD: \(error)"); renderer = nil }
        super.init()
    }

    private var now: Double { CACurrentMediaTime() }

    func listen() {
        generation += 1
        model.meter.reset()
        open()
        renderer?.begin(at: now)
        model.phase = .listening
    }

    func setText(_ text: String) { if settings.liveText { renderer?.setText(text, at: now) } }
    func finishing() { model.phase = .finishing }

    func done() {
        model.phase = .done
        guard settings.check else { close(after: 0.1, fade: true); return }
        renderer?.finish(at: now)
        close(after: WaveRenderer.doneDuration)
    }

    func message(_ text: String, seconds: TimeInterval = 4) {
        let fresh = model.phase != .listening && model.phase != .finishing
        if fresh { open() }
        model.phase = .message
        renderer?.message(text, fresh: fresh, at: now)
        close(after: seconds, fade: true)
    }

    func hide() {
        model.phase = .hidden
        close(after: 0, fade: true)
    }

    private func close(after delay: TimeInterval, fade: Bool = false) {
        generation += 1
        let g = generation
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
            guard g == self.generation else { return }
            if fade { self.renderer?.fade(at: self.now) }
            DispatchQueue.main.asyncAfter(deadline: .now() + (fade ? 0.35 : 0)) {
                guard g == self.generation else { return }
                self.model.phase = .hidden
                self.teardown()
            }
        }
    }

    private func open() {
        teardown()
        let mouse = NSEvent.mouseLocation
        guard let renderer, let screen = NSScreen.screens.first(where: { $0.frame.contains(mouse) }) ?? NSScreen.main else { return }
        let panel = NSPanel(contentRect: screen.frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.level = .statusBar
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.animationBehavior = .none
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]

        let layer = CAMetalLayer()
        layer.device = renderer.device
        layer.pixelFormat = .bgra8Unorm
        layer.colorspace = CGColorSpace(name: CGColorSpace.sRGB)
        layer.isOpaque = false
        layer.contentsScale = screen.backingScaleFactor
        layer.drawableSize = CGSize(width: screen.frame.width * screen.backingScaleFactor, height: screen.frame.height * screen.backingScaleFactor)
        let view = NSView(frame: NSRect(origin: .zero, size: screen.frame.size))
        view.layer = layer
        view.wantsLayer = true
        panel.contentView = view
        panel.setFrame(screen.frame, display: false)

        renderer.look = .hud(settings)
        renderer.size = screen.frame.size
        renderer.scale = screen.backingScaleFactor
        // To'lqin Dock ustida turadi, soya esa ekranning eng pastidan boshlanadi.
        renderer.dock = max(0, screen.visibleFrame.minY - screen.frame.minY)
        panel.orderFrontRegardless()
        let link = view.displayLink(target: self, selector: #selector(tick))
        link.preferredFrameRateRange = CAFrameRateRange(minimum: 30, maximum: 60, preferred: 60)
        link.add(to: .main, forMode: .common)
        (self.panel, self.metal, self.link) = (panel, layer, link)
    }

    private func teardown() {
        link?.invalidate()
        panel?.orderOut(nil)
        (panel, metal, link) = (nil, nil, nil)
    }

    @objc private func tick() {
        guard let drawable = metal?.nextDrawable() else { return }
        let input = model.phase == .listening ? model.meter.sample(at: Date().timeIntervalSinceReferenceDate) : 0
        renderer?.render(to: drawable.texture, at: now, input: input, present: drawable)
    }
}
