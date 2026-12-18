import AppKit
import CoreText
import Metal
import simd

/// To'lqinning ko'rinishi. `embedded`: oyna ichidagi to'lqin, kirish animatsiyasi va soyasiz, o'rtada.
struct WaveLook: Equatable {
    var palette = 0
    var zoom: Float = 0.5
    var glow = true
    var shade: Float = 0.86
    var embedded = false
    var onLight = false

    static func hud(_ s: Settings) -> WaveLook {
        WaveLook(palette: s.palette, zoom: [0.5, 0.62, 0.78][s.size], glow: s.glow, shade: Float(s.shade))
    }
}

/// Zarrachalar holati va chizilishi. Vaqt tashqaridan beriladi, shuning uchun sinovda istalgan lahzani chizish mumkin.
final class WaveRenderer {
    private struct Uniforms {
        var size = SIMD2<Float>(), z: Float = 0.5, waveWidth: Float = 0
        var cy: Float = 0, t: Float = 0, amplitude: Float = 0, level: Float = 0
        var done: Float = -1, alpha: Float = 1, waveAlpha: Float = 1, scale: Float = 2
        var dock: Float = 0, scrim: Float = 0, glow: Float = 0, edge: Float = 1
    }
    private struct WordUniforms {
        var px: Float = 0, by: Float = 0, width: Float = 0, age: Float = 0, leave: Float = -1, la: Float = 1, texW: Float = 0, texH: Float = 0
        var margin: Float = 0, solid: Float = 0, cool: Float = 0, ascent: Float = 0
    }
    private final class Word {
        let text: String, width: Float
        var born: Double, line = 0, x: Float = 0, shownX: Float?
        var texture: MTLTexture?, size = SIMD2<Float>(), ascent: Float = 0, points: MTLBuffer?, count = 0
        init(text: String, width: Float, born: Double) { self.text = text; self.width = width; self.born = born }
    }

    static let particleCount = 6400, sheets = 3
    static let intro = 1.3, form = 0.72
    private var font: NSFont { .systemFont(ofSize: CGFloat(34 * z), weight: .semibold) }
    private static let margin: CGFloat = 12
    private var z: Float { look.zoom }
    private let maxLine: Float = 900, lineHeight: Float = 48

    /// Shaderlar bir marta kompilyatsiya qilinadi, hamma to'lqinlar uchun umumiy.
    private final class Gpu {
        static let shared = Result { try Gpu() }
        let device: MTLDevice, queue: MTLCommandQueue
        let back, dots, dotsOnLight, dust, text: MTLRenderPipelineState

        init() throws {
            guard let device = MTLCreateSystemDefaultDevice(), let queue = device.makeCommandQueue() else {
                throw RecognizerError(description: "Metal topilmadi")
            }
            (self.device, self.queue) = (device, queue)
            let library = try device.makeLibrary(source: waveShaderSource, options: nil)
            func pipeline(_ v: String, _ f: String, additive: Bool) throws -> MTLRenderPipelineState {
                let d = MTLRenderPipelineDescriptor()
                d.vertexFunction = library.makeFunction(name: v)
                d.fragmentFunction = library.makeFunction(name: f)
                let c = d.colorAttachments[0]!
                c.pixelFormat = .bgra8Unorm
                c.isBlendingEnabled = true
                c.sourceRGBBlendFactor = .one
                c.sourceAlphaBlendFactor = .one
                c.destinationRGBBlendFactor = additive ? .one : .oneMinusSourceAlpha
                c.destinationAlphaBlendFactor = additive ? .one : .oneMinusSourceAlpha
                return try device.makeRenderPipelineState(descriptor: d)
            }
            back = try pipeline("backVertex", "backFragment", additive: false)
            dots = try pipeline("waveVertex", "dotFragment", additive: true)
            dotsOnLight = try pipeline("waveVertex", "dotFragment", additive: false)
            dust = try pipeline("dustVertex", "dotFragment", additive: true)
            text = try pipeline("textVertex", "textFragment", additive: false)
        }
    }

    var look = WaveLook()
    private let gpu: Gpu
    var device: MTLDevice { gpu.device }
    private let particles: MTLBuffer

    var size = CGSize(width: 1440, height: 900), scale: CGFloat = 2, dock: CGFloat = 0
    private var start = 0.0, doneAt: Double?, fadeAt: Double?, messageAt: Double?, last = 0.0
    private var words: [Word] = [], scroll: Float = 0, level: Float = 0
    private let reduceMotion: Bool
    private var freshMessage = false

    init(reduceMotion: Bool = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion) throws {
        gpu = try Gpu.shared.get()
        self.reduceMotion = reduceMotion

        func r() -> Float { .random(in: 0..<1) }
        let us = (0..<Self.particleCount).map { _ in r() < 0.8 ? 0.5 + (r() + r() + r() - 1.5) * 0.36 : r() }.sorted()
        var data: [Float] = []
        for (i, u) in us.enumerated() {
            let edge = r() < 0.46, halo = r() > 0.34, a = r() * 2 * .pi
            let spread = halo ? 10 + pow(r(), 2) * 34 : r().squareRoot() * 9.5
            data += [u, edge ? (r() < 0.5 ? 0 : 1) : r(), r() - 0.5, 0.4 + r(), r() * 2 * .pi, r(), Float(Int.random(in: 0..<Self.sheets)), edge ? 1 : 0,
                     0.06 + r() * 0.6, pow(r(), 2.4) * 64, r(), Float(Int.random(in: 4...8)), Float(i) / Float(Self.particleCount - 1),
                     cos(a) * spread, sin(a) * spread, r() * 2 * .pi, halo ? 1 : 0, 0]
        }
        particles = gpu.device.makeBuffer(bytes: data, length: data.count * 4)!
    }

    // MARK: Holat

    func begin(at now: Double) {
        start = look.embedded ? now - 3 : reduceMotion ? now - 2.4 : now
        last = now
        (doneAt, fadeAt, messageAt, freshMessage) = (nil, nil, nil, false)
        (words, scroll, level) = ([], 0, 0)
    }

    func setText(_ string: String, at now: Double) { layout(string, at: now, instant: reduceMotion) }

    func finish(at now: Double) { doneAt = reduceMotion ? now - 1.6 : now }
    func fade(at now: Double) { if fadeAt == nil { fadeAt = now } }

    /// Xabar: to'lqin so'nadi, o'rnida matn qoladi. `fresh` bo'lsa, oldin hech narsa ko'rinmagan.
    func message(_ string: String, fresh: Bool, at now: Double) {
        if fresh { begin(at: now); start = now - 2.4; freshMessage = true }
        words = []
        scroll = 0
        messageAt = now
        layout(string, at: now, instant: true)
        scroll = Float(words.last?.line ?? 0)
    }

    /// Animatsiya tugaydigan vaqt: galochka sochilib bo'lgach.
    static let doneDuration = 2.85

    private func layout(_ string: String, at now: Double, instant: Bool) {
        let parts = string.split(whereSeparator: \.isWhitespace).map(String.init)
        var next: [Word] = []
        for (i, part) in parts.enumerated() {
            if i < words.count, words[i].text == part { next.append(words[i]); continue }
            let width = Float((part as NSString).size(withAttributes: [.font: font]).width) / z
            // Yangi so'z to'lqindan uchib chiqadi; o'zgargan so'z joyida yangilanadi, aks holda matn o'qib bo'lmay qoladi.
            let born = instant ? now - 10 : i < words.count ? now - Self.form + 0.1 : now
            let word = Word(text: part, width: width, born: born)
            if i < words.count { word.shownX = words[i].shownX }
            rasterize(word)
            next.append(word)
        }
        words = next
        let space = Float((" " as NSString).size(withAttributes: [.font: font]).width) / z
        var line = 0, x: Float = 0, first = 0
        func center(_ end: Int) {
            guard end > first else { return }
            let total = words[end - 1].x + words[end - 1].width
            for w in words[first..<end] { w.x -= total / 2 }
        }
        for (i, w) in words.enumerated() {
            if x > 0, x + w.width > maxLine { center(i); first = i; line += 1; x = 0 }
            if w.line != line { w.shownX = nil }
            (w.x, w.line) = (x, line)
            x += w.width + space
        }
        center(words.count)
    }

    /// So'zni teksturaga (harf + nur) va zarrachalar boradigan nuqtalarga aylantiradi.
    private func rasterize(_ word: Word) {
        let m = Self.margin, ascent = ceil(font.ascender)
        let pt = CGSize(width: ceil(CGFloat(word.width * z)) + 2 * m, height: ceil(ascent - font.descender) + 2 * m)
        let w = Int(pt.width * scale), h = Int(pt.height * scale)
        func draw(glow: Bool) -> [UInt8] {
            var px = [UInt8](repeating: 0, count: w * h * 4)
            px.withUnsafeMutableBytes { raw in
                guard let c = CGContext(data: raw.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return }
                c.scaleBy(x: scale, y: scale)
                if glow { c.setShadow(offset: .zero, blur: 9 * scale, color: .white) }
                let line = CTLineCreateWithAttributedString(NSAttributedString(string: word.text, attributes: [.font: font, .foregroundColor: NSColor.white]))
                c.textPosition = CGPoint(x: m, y: pt.height - m - ascent)
                CTLineDraw(line, c)
            }
            return px
        }
        let glyph = draw(glow: false), glow = draw(glow: true)
        var rg = [UInt8](repeating: 0, count: w * h * 2)
        for i in 0..<(w * h) { rg[i * 2] = glyph[i * 4 + 3]; rg[i * 2 + 1] = glow[i * 4 + 3] }
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rg8Unorm, width: w, height: h, mipmapped: false)
        word.texture = device.makeTexture(descriptor: d)
        word.texture?.replace(region: MTLRegionMake2D(0, 0, w, h), mipmapLevel: 0, withBytes: rg, bytesPerRow: w * 2)
        word.size = SIMD2(Float(pt.width), Float(pt.height))
        word.ascent = Float(m + ascent)

        func r() -> Float { .random(in: 0..<1) }
        let step = max(1, Int((0.75 * scale).rounded()))
        var pts: [Float] = []
        for y in stride(from: 0, to: h, by: step) {
            for x in stride(from: 0, to: w, by: step) where rg[(y * w + x) * 2] > 110 {
                pts += [(Float(x) / Float(scale) - Float(m)) / z, (Float(y) / Float(scale) - word.ascent) / z, Float(Int.random(in: 0..<Self.sheets)),
                        r() < 0.6 ? r().rounded() : r(), (r() + r() - 1) * 0.2, (r() - 0.5) * 150, r() * 0.22, r()]
            }
        }
        word.count = pts.count / 8
        word.points = pts.isEmpty ? nil : device.makeBuffer(bytes: pts, length: pts.count * 4)
    }

    // MARK: Kadr

    /// `input`: mikrofon kuchi 0...1.
    @discardableResult func render(to target: MTLTexture, at now: Double, input: Double, present: MTLDrawable? = nil) -> MTLCommandBuffer? {
        let dt = Float(min(0.1, max(0, now - last)))
        last = now
        func cl(_ x: Double) -> Double { min(1, max(0, x)) }
        func io(_ x: Double) -> Double { let x = cl(x); return x < 0.5 ? 4 * x * x * x : 1 - pow(-2 * x + 2, 3) / 2 }
        let goal = doneAt == nil ? Float(input) : 0
        level += (goal - level) * (1 - exp(-dt * (goal > level ? 16 : 5)))

        let t = now - start, done = doneAt.map { now - $0 } ?? -1, msg = messageAt.map { now - $0 }
        var u = Uniforms()
        u.size = SIMD2(Float(size.width), Float(size.height))
        u.z = z
        u.waveWidth = 0.92 * Float(min(size.width, 1512))
        u.dock = Float(dock)
        u.cy = u.size.y - 124 - u.dock / z
        u.t = Float(t)
        u.level = level
        u.amplitude = (13 + 80 * level) * Float(io((t - 1.05) / 1.1)) * Float(1 - 0.8 * io(done / 0.8))
        u.done = Float(done)
        u.scale = Float(scale)
        u.alpha = Float(1 - cl((fadeAt.map { now - $0 } ?? 0) / 0.3)) * (reduceMotion && !look.embedded ? Float(cl((t - 2.4) / 0.2)) : 1)
        u.waveAlpha = Float(1 - cl((msg ?? 0) / 0.25))
        if freshMessage { u.waveAlpha = 0 }
        u.scrim = Float(cl((t - 0.45) / 0.6) * (1 - cl((done - 2.15) / 0.65)) * (freshMessage ? cl((msg ?? 0) / 0.25) : 1))
        u.glow = Float(cl((t - 1.15) / 0.8) * (1 - cl((done - 2.2) / 0.6)))
        u.scrim *= look.shade / 0.86
        // Kichik namunada nur ham shunga yarasha ingichka.
        u.edge = look.glow ? min(1, max(0.42, u.size.y / 800)) : 0
        if look.embedded {
            (u.scrim, u.waveWidth) = (0, u.size.x * 1.02 / z)
            u.cy = u.size.y - u.size.y / 2 / z
            u.amplitude = 17 + 70 * level
            u.glow *= look.onLight ? 0.35 : 1
        }

        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = target
        pass.colorAttachments[0].loadAction = .clear
        pass.colorAttachments[0].clearColor = MTLClearColorMake(0, 0, 0, 0)
        pass.colorAttachments[0].storeAction = .store
        guard let buffer = gpu.queue.makeCommandBuffer(), let e = buffer.makeRenderCommandEncoder(descriptor: pass) else { return nil }
        let length = MemoryLayout<Uniforms>.stride
        e.setVertexBytes(&u, length: length, index: 1)
        e.setFragmentBytes(&u, length: length, index: 1)
        let palette = Palette.table(look.palette, onLight: look.onLight)
        e.setVertexBytes(palette, length: palette.count * 16, index: 3)
        e.setFragmentBytes(palette, length: palette.count * 16, index: 3)

        // Boshlanishdan keyin faqat ekranning pastki qismi bo'yaladi.
        var top: Float = t < 1.75 || look.embedded ? 0 : max(0, u.size.y - 540 - u.dock)
        e.setRenderPipelineState(gpu.back)
        e.setVertexBytes(&top, length: 4, index: 2)
        e.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4)

        if u.waveAlpha > 0 {
            e.setRenderPipelineState(look.onLight ? gpu.dotsOnLight : gpu.dots)
            e.setVertexBuffer(particles, offset: 0, index: 0)
            e.drawPrimitives(type: .point, vertexStart: 0, vertexCount: Self.particleCount)
        }

        scroll += (Float(words.last?.line ?? 0) - scroll) * (1 - exp(-dt * 9))
        for w in words {
            let behind = scroll - Float(w.line), fade = 1 - min(1, max(0, (behind - 1.05) / 0.6))
            let goalX = u.size.x / 2 + w.x
            w.shownX = w.shownX.map { $0 + (goalX - $0) * (1 - exp(-dt * 14)) } ?? goalX
            guard fade > 0, let texture = w.texture else { continue }
            let age = now - w.born
            var wu = WordUniforms()
            wu.px = w.shownX!
            wu.by = u.cy - 118 - behind * lineHeight
            wu.width = w.width
            wu.age = Float(age)
            wu.leave = Float(done)
            wu.la = fade
            (wu.texW, wu.texH) = (w.size.x, w.size.y)
            wu.margin = Float(Self.margin)
            wu.ascent = w.ascent
            wu.solid = Float(cl((age - Self.form + 0.12) / 0.28) * (1 - cl(done / 0.16)) * (msg.map { cl($0 / 0.25) } ?? 1))
            wu.cool = Float(cl((age - Self.form) / 0.8))
            e.setVertexBytes(&wu, length: MemoryLayout<WordUniforms>.stride, index: 2)
            if done < 1.2, age < Self.form + 0.55 || done > 0, let points = w.points {
                e.setRenderPipelineState(gpu.dust)
                e.setVertexBuffer(points, offset: 0, index: 0)
                e.drawPrimitives(type: .point, vertexStart: 0, vertexCount: w.count)
            }
            if wu.solid > 0 {
                e.setRenderPipelineState(gpu.text)
                e.setFragmentBytes(&wu, length: MemoryLayout<WordUniforms>.stride, index: 2)
                e.setFragmentTexture(texture, index: 0)
                e.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4)
            }
        }
        e.endEncoding()
        if let present { buffer.present(present) }
        buffer.commit()
        return buffer
    }
}
