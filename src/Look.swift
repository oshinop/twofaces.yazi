import AppKit
import Quartz

struct Binding: Decodable {
    let on: [String]
    let run: [[String]]?
}

let specialKeys: [UInt16: String] = [
    126: "Up", 125: "Down", 123: "Left", 124: "Right",
    115: "Home", 119: "End", 116: "PageUp", 121: "PageDown",
    36: "Enter", 76: "Enter", 48: "Tab", 51: "Backspace", 117: "Delete",
]

func keyName(_ event: NSEvent) -> String? {
    let flags = event.modifierFlags
    let mods = (flags.contains(.command) ? "D-" : "") + (flags.contains(.control) ? "C-" : "") + (flags.contains(.option) ? "A-" : "")
    if let special = specialKeys[event.keyCode] {
        return "<\(mods)\(flags.contains(.shift) ? "S-" : "")\(special)>"
    }
    guard let char = event.charactersIgnoringModifiers, !char.isEmpty else { return nil }
    return mods.isEmpty ? char : "<\(mods)\(char)>"
}

final class Preview: NSObject, NSApplicationDelegate, QLPreviewPanelDataSource, QLPreviewPanelDelegate {
    var urls: [URL]
    let yazi: String?
    let bindings: [Binding]
    var sub: Process?
    var pending = Data()
    var typed: [String] = []

    init(urls: [URL], yazi: String?, bindings: [Binding]) {
        self.urls = urls
        self.yazi = yazi
        self.bindings = bindings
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

    func relay(_ key: String) -> Bool {
        for keys in [typed + [key], [key]] {
            if let binding = bindings.first(where: { $0.on == keys }) {
                typed = []
                binding.run?.forEach(emit)
                return binding.run != nil
            }
            if bindings.contains(where: { $0.on.starts(with: keys) }) {
                typed = keys
                return true
            }
        }
        typed = []
        return false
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
        guard yazi != nil, let key = keyName(event) else { return false }
        return relay(key)
    }
}
