import SwiftUI

/// Oyna ichidagi haqiqiy to'lqin: diktovkadagi bilan bitta chizuvchi.
struct WaveView: NSViewRepresentable {
    enum Kind: Equatable { case ambient, preview }
    let kind: Kind
    let settings: Settings
    var hud: HUDModel?
    @Environment(\.colorScheme) private var scheme

    func makeNSView(context: Context) -> WaveHost { WaveHost(kind: kind, hud: hud) }
    func updateNSView(_ v: WaveHost, context: Context) {
        var look = WaveLook.hud(settings)
        if kind == .ambient { (look.embedded, look.zoom, look.onLight) = (true, 0.8, scheme == .light) }
        v.update(look, settings)
    }
    static func dismantleNSView(_ v: WaveHost, coordinator: ()) { v.stop() }
}

final class WaveHost: NSView {
    static var snapshot = false
    private static let sample = "Ertaga soat o'nda uchrashamiz".split(separator: " ").map(String.init)

    private let kind: WaveView.Kind
    private let hud: HUDModel?
    private let renderer = try? WaveRenderer()
    private var settings = Settings()
    private var link: CADisplayLink?
    private var loopStart: Double?
    private var step = 0
    private var fast = false

    init(kind: WaveView.Kind, hud: HUDModel?) {
        (self.kind, self.hud) = (kind, hud)
        super.init(frame: .zero)
        wantsLayer = true
        setAccessibilityElement(false)
    }
    required init?(coder: NSCoder) { fatalError() }

    override func makeBackingLayer() -> CALayer {
        if Self.snapshot { return CALayer() }
        let l = CAMetalLayer()
        l.device = renderer?.device
        l.pixelFormat = .bgra8Unorm
        l.colorspace = CGColorSpace(name: CGColorSpace.sRGB)
        l.isOpaque = false
        return l
    }
    override func hitTest(_ p: NSPoint) -> NSView? { nil }

    func update(_ look: WaveLook, _ settings: Settings) {
        // Hajm, matn yoki galochka o'zgarsa, namuna boshidan ko'rsatiladi.
        if renderer?.look.zoom != look.zoom || self.settings.liveText != settings.liveText || self.settings.check != settings.check || self.settings.glow != settings.glow { loopStart = nil }
        renderer?.look = look
        self.settings = settings
    }

    override func viewDidMoveToWindow() {
        stop()
        guard window != nil else { return }
        if kind == .ambient { renderer?.look.embedded = true; renderer?.begin(at: CACurrentMediaTime()) }
        let l = displayLink(target: self, selector: #selector(tick))
        link = l
        pace(kind == .preview)
        l.add(to: .main, forMode: .common)
    }
    func stop() { link?.invalidate(); link = nil }

    private func pace(_ fast: Bool) {
        self.fast = fast
        link?.preferredFrameRateRange = fast ? CAFrameRateRange(minimum: 30, maximum: 60, preferred: 60) : CAFrameRateRange(minimum: 20, maximum: 30, preferred: 30)
    }

    @objc func tick() {
        guard let renderer, bounds.width > 1, bounds.height > 1, let window, Self.snapshot || window.occlusionState.contains(.visible) else { return }
        let now = CACurrentMediaTime(), scale = window.backingScaleFactor
        renderer.size = bounds.size
        renderer.scale = scale
        var level = 0.0
        switch kind {
        case .ambient:
            let live = hud?.phase == .listening
            if live != fast { pace(live) }
            level = live ? hud?.meter.sample(at: Date().timeIntervalSinceReferenceDate) ?? 0 : 0.06
        case .preview: level = play(renderer, now)
        }
        let px = CGSize(width: bounds.width * scale, height: bounds.height * scale)
        if let metal = layer as? CAMetalLayer {
            metal.contentsScale = scale
            if metal.drawableSize != px { metal.drawableSize = px }
            guard let d = metal.nextDrawable() else { return }
            renderer.render(to: d.texture, at: now, input: level, present: d)
        } else {
            capture(renderer, now, level, Int(px.width), Int(px.height))
        }
    }

    /// Diktovkaning to'liq namunasi: nur, so'zlar, galochka, keyin boshidan.
    private func play(_ r: WaveRenderer, _ now: Double) -> Double {
        if loopStart == nil { loopStart = now; step = 0; r.begin(at: now) }
        let t = now - loopStart!, wordsEnd = 1.5 + Double(Self.sample.count) * 0.3, end = wordsEnd + 1.2
        let n = min(Self.sample.count, max(0, Int((t - 1.5) / 0.3) + (t >= 1.5 ? 1 : 0)))
        if n > step, t < end { step = n; if settings.liveText { r.setText(Self.sample.prefix(n).joined(separator: " "), at: now) } }
        if t >= end, step < 100 { step = 100; settings.check ? r.finish(at: now) : r.fade(at: now) }
        if t > end + (settings.check ? WaveRenderer.doneDuration : 0.4) + 0.5 { loopStart = nil }
        return t > 1.2 && t < end ? 0.3 + 0.4 * abs(sin(t * 3.1) * cos(t * 1.7)) : 0
    }

    private func capture(_ r: WaveRenderer, _ now: Double, _ level: Double, _ w: Int, _ h: Int) {
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: w, height: h, mipmapped: false)
        d.usage = .renderTarget
        d.storageMode = .shared
        guard let t = r.device.makeTexture(descriptor: d) else { return }
        r.render(to: t, at: now, input: level)?.waitUntilCompleted()
        var px = [UInt8](repeating: 0, count: w * h * 4)
        t.getBytes(&px, bytesPerRow: w * 4, from: MTLRegionMake2D(0, 0, w, h), mipmapLevel: 0)
        layer?.contents = CGContext(data: &px, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                    bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)?.makeImage()
    }
}
