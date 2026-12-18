import AppKit

let recognizer = Recognizer(modelsDir: Bundle.main.resourceURL!.appendingPathComponent("models"))
if CommandLine.arguments.contains("--file") || CommandLine.arguments.contains("--langs") {
    exit(FileTest.run(CommandLine.arguments, recognizer: recognizer))
}
let app = NSApplication.shared
#if SNAPSHOT
app.setActivationPolicy(.accessory)
Snapshot.run(URL(fileURLWithPath: CommandLine.arguments[1]), audio: CommandLine.arguments[2], recognizer: recognizer)
exit(0)
#else
app.setActivationPolicy(.accessory)
let delegate = App(recognizer: recognizer)
app.delegate = delegate
app.run()
#endif
