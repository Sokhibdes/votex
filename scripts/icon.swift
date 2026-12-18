// Logotipni chizadi. `swift scripts/icon.swift` → AppIcon.icns; `swift scripts/icon.swift <variant> <fayl.png>` → bitta 1024 px rasm.
import AppKit

var seed: UInt64 = 7
func rnd() -> CGFloat { seed = seed &* 6364136223846793005 &+ 1442695040888963407; return CGFloat(seed >> 33) / CGFloat(1 << 31) }
func rgb(_ h: UInt32, _ a: CGFloat = 1) -> NSColor { NSColor(srgbRed: CGFloat(h >> 16 & 255) / 255, green: CGFloat(h >> 8 & 255) / 255, blue: CGFloat(h & 255) / 255, alpha: a) }

/// 1024 lik maydonda chiziladi, `px` ga kichraytiriladi.
func draw(_ variant: Int, _ px: Int) -> NSBitmapImageRep {
    seed = 7
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8, samplesPerPixel: 4,
                               hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let c = NSGraphicsContext.current!.cgContext
    c.scaleBy(x: CGFloat(px) / 1024, y: CGFloat(px) / 1024)
    let box = NSRect(x: 100, y: 100, width: 824, height: 824), body = NSBezierPath(roundedRect: box, xRadius: 186, yRadius: 186)
    c.saveGState()
    body.addClip()
    func wave(_ k: CGFloat, _ x: CGFloat, _ amp: CGFloat) -> CGFloat {
        let u = (x - 512) / 300
        return exp(-u * u * 1.5) * amp * sin(x / 62 + k * 2.1)
    }
    func glow(_ color: NSColor, _ r: CGFloat, y: CGFloat = 512, sy: CGFloat = 0.5) {
        c.saveGState(); c.translateBy(x: 512, y: y); c.scaleBy(x: 1, y: sy)
        NSGradient(starting: color, ending: color.withAlphaComponent(0))!.draw(fromCenter: .zero, radius: 0, toCenter: .zero, radius: r, options: [])
        c.restoreGState()
    }
    switch variant {
    case 1: // Gapirayotganda chiqadigan haqiqiy to'lqin (scripts/wave.png, ilovaning o'zi chizgan kadr)
        NSGradient(starting: rgb(0x1d1c44), ending: rgb(0x07070d))!.draw(in: body, angle: -90)
        glow(rgb(0x6560f5, 0.55), 430, sy: 0.62)
        let wave = NSImage(contentsOf: URL(fileURLWithPath: CommandLine.arguments[0]).deletingLastPathComponent().appendingPathComponent("wave.png"))!
        // Kichik o'lchamda zarrachalar yo'qolib ketmasligi uchun to'lqin kattalashtiriladi va quyuqlashtiriladi.
        let zoom: CGFloat = px < 64 ? 1.5 : px < 256 ? 1.22 : 1, side = 824 * zoom
        for _ in 0..<(px < 64 ? 4 : px < 256 ? 3 : 2) { wave.draw(in: NSRect(x: 512 - side / 2, y: 512 - side / 2, width: side, height: side), from: .zero, operation: .plusLighter, fraction: 1) }
    case 2: // Binafsha fonda oq to'lqin: eng sodda va uzoqdan taniladigan
        NSGradient(colors: [rgb(0x8f7bff), rgb(0x5a54ee), rgb(0x3423b8)])!.draw(in: body, angle: -60)
        glow(NSColor.white.withAlphaComponent(0.28), 420, y: 760, sy: 0.6)
        for (i, h) in [150, 330, 500, 270, 400, 190].enumerated() {
            let x = 512 - 285 + CGFloat(i) * 102.4, hh = CGFloat(h)
            NSColor.white.withAlphaComponent(i == 2 ? 1 : 0.92).setFill()
            NSBezierPath(roundedRect: NSRect(x: x, y: 512 - hh / 2, width: 58, height: hh), xRadius: 29, yRadius: 29).fill()
        }
    default: // "O" harfi: kamalak halqa ichida to'lqin
        NSGradient(starting: rgb(0x15152c), ending: rgb(0x07070d))!.draw(in: body, angle: -90)
        glow(rgb(0x6560f5, 0.5), 430, sy: 1)
        let colors = [0x6f9bff, 0xa35bff, 0xff5bc8, 0xff5f6b, 0xffa54d, 0xff6bab, 0x8a86ff, 0x6f9bff].map { rgb(UInt32($0)) }
        for i in 0..<360 {
            let a = CGFloat(i) * .pi / 180, t = CGFloat(i) / 360 * 7, n = Int(t), col = colors[n].blended(withFraction: t - CGFloat(n), of: colors[n + 1])!
            let arc = NSBezierPath()
            arc.appendArc(withCenter: NSPoint(x: 512, y: 512), radius: 262, startAngle: CGFloat(i) - 0.6, endAngle: CGFloat(i) + 1.6)
            arc.lineWidth = 62; col.setStroke(); arc.stroke(); _ = a
        }
        for (i, h) in [90, 190, 280, 150, 230].enumerated() {
            let x = 512 - 148 + CGFloat(i) * 62, hh = CGFloat(h)
            NSColor.white.setFill()
            NSBezierPath(roundedRect: NSRect(x: x, y: 512 - hh / 2, width: 40, height: hh), xRadius: 20, yRadius: 20).fill()
        }
    }
    c.restoreGState()
    NSColor.white.withAlphaComponent(0.14).setStroke(); body.lineWidth = 3; body.stroke()
    return rep
}

let args = CommandLine.arguments
if args.count == 3 {
    try draw(Int(args[1])!, 1024).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: args[2]))
    try draw(Int(args[1])!, 64).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: args[2].replacingOccurrences(of: ".png", with: "-64.png")))
    exit(0)
}
let variant = 1
let set = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("Ovoz-\(UUID().uuidString).iconset")
try FileManager.default.createDirectory(at: set, withIntermediateDirectories: true)
for base in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        try draw(variant, base * scale).representation(using: .png, properties: [:])!
            .write(to: set.appendingPathComponent("icon_\(base)x\(base)\(scale == 2 ? "@2x" : "").png"))
    }
}
let p = Process()
p.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
p.arguments = ["-c", "icns", set.path, "-o", "AppIcon.icns"]
try p.run(); p.waitUntilExit()
exit(p.terminationStatus)
