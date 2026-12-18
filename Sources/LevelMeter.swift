import Foundation

/// Mikrofon kuchi. Ovoz katta bo'laklarda keladi, shuning uchun uni haqiqiy tezlikda "o'qib boramiz":
/// har kadrda o'sha lahzadagi 64 ms olinadi va harakat silliq chiqadi.
final class LevelMeter {
    private var level = 0.0
    private var last = 0.0
    private var samples: [Float] = []
    private var cursor = 0.0

    func feed(_ pcm: [Float]) {
        samples += pcm
        let extra = samples.count - 16000
        if extra > 0 { samples.removeFirst(extra); cursor = max(0, cursor - Double(extra)) }
    }

    func reset() { samples = []; cursor = 0 }

    @discardableResult func sample(at t: Double) -> Double {
        let dt = min(0.1, max(0, t - last))
        last = t
        guard dt > 0 else { return level }
        // 0.2 s dan ortiq orqada qolsa, oldinga sakraydi.
        cursor = min(Double(samples.count), max(cursor + dt * 16000, Double(samples.count) - 3200))
        var target = 0.0
        let end = Int(cursor)
        if end >= 1024 {
            let sum = samples[(end - 1024)..<end].reduce(0) { $0 + $1 * $1 }
            target = min(1, max(0, (20 * log10(Double(max((sum / 1024).squareRoot(), 1e-6))) + 52) / 34))
        }
        level += (target - level) * (1 - exp(-dt * (target > level ? 34 : 10)))
        return level
    }
}
