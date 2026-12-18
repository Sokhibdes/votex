import AppKit
import AVFoundation
import CoreAudio

/// Boshlanish va tugash tovushi: ikki yumshoq nota, kodda yaratiladi.
enum Chime {
    private static let up = make([587.3, 880]), down = make([880, 587.3])

    static func start(_ volume: Double) { play(up, volume) }
    static func end(_ volume: Double) { play(down, volume) }

    private static func play(_ s: NSSound?, _ volume: Double) {
        s?.stop()
        s?.volume = Float(volume * volume)
        s?.play()
    }

    private static func make(_ notes: [Double]) -> NSSound? {
        let rate = 44100.0, step = 0.075, length = 0.32
        let samples = (0..<Int(rate * length)).map { i -> Int16 in
            let t = Double(i) / rate
            let v = notes.enumerated().reduce(0.0) { sum, n in
                let x = t - Double(n.offset) * step
                guard x > 0 else { return sum }
                return sum + (sin(2 * .pi * n.element * x) + 0.25 * sin(4 * .pi * n.element * x)) * min(1, x / 0.006) * exp(-x * 17)
            }
            return Int16(max(-1, min(1, v * 0.55)) * 32000)
        }
        var d = Data("RIFF".utf8)
        func put<T: FixedWidthInteger>(_ v: T) { withUnsafeBytes(of: v.littleEndian) { d.append(contentsOf: $0) } }
        put(UInt32(36 + samples.count * 2)); d += Data("WAVEfmt ".utf8)
        put(UInt32(16)); put(UInt16(1)); put(UInt16(1)); put(UInt32(rate)); put(UInt32(rate * 2)); put(UInt16(2)); put(UInt16(16))
        d += Data("data".utf8); put(UInt32(samples.count * 2)); samples.forEach { put($0) }
        return NSSound(data: d)
    }
}

/// Yozayotganda musiqani pasaytiradi va keyin qaytaradi.
enum Ducking {
    private static var saved: (device: AudioObjectID, was: Float32, now: Float32)?
    private static let key = "duckedVolume"

    static func begin() {
        guard saved == nil, let device = output(), playing(device), let was = volume(device), was > 0.05 else { return }
        setVolume(device, was * 0.25)
        saved = (device, was, volume(device) ?? was * 0.25)
        UserDefaults.standard.set(Double(was), forKey: key)
    }

    static func end() {
        guard let s = saved else { return }
        saved = nil
        UserDefaults.standard.removeObject(forKey: key)
        // Yozish paytida foydalanuvchi o'zi o'zgartirgan bo'lsa, tegmaymiz.
        if let v = volume(s.device), abs(v - s.now) < 0.03 { setVolume(s.device, s.was) }
    }

    /// Ilova kutilmaganda yopilgan bo'lsa, tovush past qolib ketmasin.
    static func recover() {
        guard let was = UserDefaults.standard.object(forKey: key) as? Double else { return }
        UserDefaults.standard.removeObject(forKey: key)
        if let d = output(), let v = volume(d), abs(v - Float32(was) * 0.25) < 0.03 { setVolume(d, Float32(was)) }
    }

    private static func address(_ selector: AudioObjectPropertySelector, _ scope: AudioObjectPropertyScope) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: selector, mScope: scope, mElement: kAudioObjectPropertyElementMain)
    }
    private static func get<T>(_ id: AudioObjectID, _ a: AudioObjectPropertyAddress, _ initial: T) -> T? {
        var a = a, value = initial, size = UInt32(MemoryLayout<T>.size)
        return AudioObjectGetPropertyData(id, &a, 0, nil, &size, &value) == noErr ? value : nil
    }
    private static func output() -> AudioObjectID? {
        get(AudioObjectID(kAudioObjectSystemObject), address(kAudioHardwarePropertyDefaultOutputDevice, kAudioObjectPropertyScopeGlobal), AudioObjectID(0))
    }
    private static func playing(_ d: AudioObjectID) -> Bool {
        get(d, address(kAudioDevicePropertyDeviceIsRunningSomewhere, kAudioObjectPropertyScopeGlobal), UInt32(0)) == 1
    }
    private static let volumeAddress = address(kAudioHardwareServiceDeviceProperty_VirtualMainVolume, kAudioDevicePropertyScopeOutput)
    private static func volume(_ d: AudioObjectID) -> Float32? { get(d, volumeAddress, Float32(0)) }
    private static func setVolume(_ d: AudioObjectID, _ v: Float32) {
        var a = volumeAddress, v = v
        AudioObjectSetPropertyData(d, &a, 0, nil, UInt32(MemoryLayout<Float32>.size), &v)
    }
}

/// Ulangan mikrofonlar.
enum MicDevices {
    static var all: [(id: String, name: String)] {
        AVCaptureDevice.DiscoverySession(deviceTypes: [.microphone, .external], mediaType: .audio, position: .unspecified)
            .devices.map { ($0.uniqueID, $0.localizedName) }
    }

    static func coreAudioID(_ uid: String) -> AudioObjectID? {
        var a = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyTranslateUIDToDevice, mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
        var cf = uid as CFString, id = AudioObjectID(0), size = UInt32(MemoryLayout<AudioObjectID>.size)
        let err = withUnsafeMutablePointer(to: &cf) {
            AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &a, UInt32(MemoryLayout<CFString>.size), $0, &size, &id)
        }
        return err == noErr && id != 0 ? id : nil
    }
}
