import AppKit
import Quartz

let keyActions: [UInt16: [String]] = [
    126: ["arrow", "prev"], 125: ["arrow", "next"],
    123: ["leave"], 124: ["enter"],
    115: ["arrow", "top"], 119: ["arrow", "bot"],
    116: ["arrow", "-100%"], 121: ["arrow", "100%"],
]

let charActions: [String: [String]] = [
    "k": ["arrow", "prev"], "j": ["arrow", "next"],
    "h": ["leave"], "l": ["enter"],
    "G": ["arrow", "bot"],
    "\u{15}": ["arrow", "-50%"], "\u{04}": ["arrow", "50%"],
]

final class Preview: NSObject, NSApplicationDelegate, QLPreviewPanelDataSource, QLPreviewPanelDelegate {
    var urls: [URL]
    let yazi: String?
    var sub: Process?
    var pending = Data()
    var lastG = false

    init(urls: [URL], yazi: String?) {
        self.urls = urls
        self.yazi = yazi
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.activate(ignoringOtherApps: true)
        QLPreviewPanel.shared().makeKeyAndOrderFront(nil)
        if let yazi { subscribe(to: yazi) }
    }

    func applicationWillTerminate(_ notification: Notification) {
        sub?.terminate()
    }

    func subscribe(to sender: String) {
        let process = Process()
        let pipe = Pipe()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        process.arguments = ["ya", "sub", "hover"]
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice
        pipe.fileHandleForReading.readabilityHandler = { [weak self] handle in
            let chunk = handle.availableData
            DispatchQueue.main.async { self?.receive(chunk, from: sender) }
        }
        do {
            try process.run()
            sub = process
        } catch {
            FileHandle.standardError.write(Data("twofaces: cannot run `ya sub`: \(error)\n".utf8))
        }
    }

    func receive(_ chunk: Data, from sender: String) {
        pending.append(chunk)
        while let newline = pending.firstIndex(of: UInt8(ascii: "\n")) {
            let line = String(decoding: pending[..<newline], as: UTF8.self)
            pending.removeSubrange(...newline)
            let fields = line.split(separator: ",", maxSplits: 3, omittingEmptySubsequences: false)
            guard fields.count == 4, fields[0] == "hover", fields[2] == sender,
                  let body = try? JSONSerialization.jsonObject(with: Data(fields[3].utf8)) as? [String: Any],
                  let path = body["url"] as? String
            else { continue }
            show(URL(fileURLWithPath: path))
        }
    }

    func show(_ url: URL) {
        guard urls != [url] else { return }
        urls = [url]
        let panel = QLPreviewPanel.shared()!
        panel.reloadData()
        panel.currentPreviewItemIndex = 0
    }

    func emit(_ action: [String]) {
        guard let yazi else { return }
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        process.arguments = ["ya", "emit-to", yazi] + action
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        try? process.run()
    }

    func action(for event: NSEvent) -> [String]? {
        let base = event.modifierFlags.contains(.shift) ? event.charactersIgnoringModifiers?.uppercased() : event.characters
        let pressedG = base == "g"
        defer { lastG = pressedG && !lastG }
        if let action = keyActions[event.keyCode] { return action }
        if pressedG { return lastG ? ["arrow", "top"] : [] }
        return base.flatMap { charActions[$0] }
    }

    override func acceptsPreviewPanelControl(_ panel: QLPreviewPanel!) -> Bool { true }

    override func beginPreviewPanelControl(_ panel: QLPreviewPanel!) {
        panel.dataSource = self
        panel.delegate = self
    }

    override func endPreviewPanelControl(_ panel: QLPreviewPanel!) {
        NSApp.terminate(nil)
    }

    func numberOfPreviewItems(in panel: QLPreviewPanel!) -> Int { urls.count }

    func previewPanel(_ panel: QLPreviewPanel!, previewItemAt index: Int) -> QLPreviewItem! {
        urls[index] as NSURL
    }

    func previewPanel(_ panel: QLPreviewPanel!, handle event: NSEvent!) -> Bool {
        guard event.type == .keyDown else { return false }
        if event.keyCode == 49 || event.keyCode == 53 {
            NSApp.terminate(nil)
            return true
        }
        guard yazi != nil, let action = action(for: event) else { return false }
        if !action.isEmpty { emit(action) }
        return true
    }
}

var args = Array(CommandLine.arguments.dropFirst())
var yazi: String?
if args.first == "--follow" {
    guard args.count >= 2 else {
        FileHandle.standardError.write(Data("twofaces: --follow needs a yazi instance id\n".utf8))
        exit(1)
    }
    yazi = args[1]
    args.removeFirst(2)
}
let urls = args.map { URL(fileURLWithPath: $0).absoluteURL }
let missing = urls.filter { !FileManager.default.fileExists(atPath: $0.path) }
guard !urls.isEmpty, missing.isEmpty else {
    FileHandle.standardError.write(Data((urls.isEmpty ? "usage: twofaces [--follow <yazi-id>] <file>...\n" : missing.map { "twofaces: not found: \($0.path)\n" }.joined()).utf8))
    exit(1)
}

let app = NSApplication.shared
let preview = Preview(urls: urls, yazi: yazi)
app.setActivationPolicy(.accessory)
app.delegate = preview
signal(SIGTERM, SIG_IGN)
let sigterm = DispatchSource.makeSignalSource(signal: SIGTERM, queue: .main)
sigterm.setEventHandler { NSApp.terminate(nil) }
sigterm.resume()
app.run()
