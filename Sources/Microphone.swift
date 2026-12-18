import AVFoundation

/// Har qanday formatdagi ovozni modelga kerakli 16 kHz mono'ga o'tkazadi.
final class Resampler {
    private let converter: AVAudioConverter
    private let output = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: 16000, channels: 1, interleaved: false)!

    init(from input: AVAudioFormat) throws {
        guard input.sampleRate > 0, input.channelCount > 0, let c = AVAudioConverter(from: input, to: output) else {
            throw RecognizerError(description: "Mikrofon topilmadi")
        }
        converter = c
    }

    func convert(_ buffer: AVAudioPCMBuffer) -> [Float] {
        let capacity = AVAudioFrameCount(Double(buffer.frameLength) * 16000 / buffer.format.sampleRate) + 64
        guard let out = AVAudioPCMBuffer(pcmFormat: output, frameCapacity: capacity) else { return [] }
        var given = false
        var error: NSError?
        converter.convert(to: out, error: &error) { _, status in
            if given { status.pointee = .noDataNow; return nil }
            given = true
            status.pointee = .haveData
            return buffer
        }
        guard error == nil, let data = out.floatChannelData else { return [] }
        return Array(UnsafeBufferPointer(start: data[0], count: Int(out.frameLength)))
    }
}

/// Faqat yozish paytida yoqiladi. Har safar yangi engine: quloqchin ulansa yoki uzilsa ham to'g'ri qurilma olinadi.
final class Microphone {
    private let queue = DispatchQueue(label: "ovoz.mic", qos: .userInteractive)
    private var engine: AVAudioEngine?

    /// `uid`: tanlangan qurilma (uzilgan bo'lsa, tizimdagi asosiysi). `gain`: shivirlash uchun kuchaytirish.
    func start(uid: String? = nil, gain: Float = 1, onAudio: @escaping ([Float]) -> Void, onError: @escaping (Error) -> Void) {
        queue.async {
            self.teardown()
            do {
                let engine = AVAudioEngine()
                if let uid, var device = MicDevices.coreAudioID(uid), let unit = engine.inputNode.audioUnit {
                    AudioUnitSetProperty(unit, kAudioOutputUnitProperty_CurrentDevice, kAudioUnitScope_Global, 0, &device, UInt32(MemoryLayout<AudioObjectID>.size))
                }
                let format = engine.inputNode.outputFormat(forBus: 0)
                let resampler = try Resampler(from: format)
                engine.inputNode.installTap(onBus: 0, bufferSize: 2048, format: format) { buffer, _ in
                    let pcm = resampler.convert(buffer)
                    onAudio(gain == 1 ? pcm : pcm.map { tanh($0 * gain) })
                }
                self.engine = engine
                engine.prepare()
                try engine.start()
            } catch {
                self.teardown()
                onError(error)
            }
        }
    }

    /// `done` chaqirilgandan keyin yangi ovoz kelmaydi.
    func stop(done: @escaping () -> Void = {}) {
        queue.async {
            self.teardown()
            done()
        }
    }

    private func teardown() {
        engine?.inputNode.removeTap(onBus: 0)
        engine?.stop()
        engine = nil
    }
}
