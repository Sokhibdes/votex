import AVFoundation

/// `Votex --file audio.wav [--mode uzLatin]`: mikrofonsiz tekshirish, ilova bilan bir xil yo'ldan o'tadi.
enum FileTest {
    static func run(_ args: [String], recognizer: Recognizer) -> Int32 {
        func value(_ flag: String) -> String? {
            guard let i = args.firstIndex(of: flag), i + 1 < args.count else { return nil }
            return args[i + 1]
        }
        let mode = value("--mode").flatMap(SpeechMode.init(rawValue:)) ?? .uzLatin
        do {
            try recognizer.load(mode.model)
            if args.contains("--langs") { print(recognizer.languages.joined(separator: " ")) }
            guard let path = value("--file") else { return 0 }
            let file = try AVAudioFile(forReading: URL(fileURLWithPath: path))
            let resampler = try Resampler(from: file.processingFormat)
            try recognizer.begin(mode)
            while file.framePosition < file.length {
                let buf = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: 4096)!
                try file.read(into: buf)
                _ = recognizer.push(resampler.convert(buf))
            }
            let t = Date()
            let text = mode.format(recognizer.finish())
            print(text)
            FileHandle.standardError.write("yakuniy ishlov: \(Int(Date().timeIntervalSince(t) * 1000)) ms\n".data(using: .utf8)!)
            return 0
        } catch {
            FileHandle.standardError.write("Xato: \(error)\n".data(using: .utf8)!)
            return 1
        }
    }
}
