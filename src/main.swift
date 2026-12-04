import AppKit

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data("twofaces: \(message)\n".utf8))
    exit(1)
}

func fileURLs(_ paths: ArraySlice<String>) -> [URL] {
    let urls = paths.map { URL(fileURLWithPath: $0).absoluteURL }
    if urls.isEmpty { fail("no files given") }
    for url in urls where !FileManager.default.fileExists(atPath: url.path) {
        fail("not found: \(url.path)")
    }
    return urls
}

func runApp(_ delegate: NSApplicationDelegate) -> Never {
    let app = NSApplication.shared
    app.setActivationPolicy(.accessory)
    app.delegate = delegate
    signal(SIGTERM, SIG_IGN)
    let sigterm = DispatchSource.makeSignalSource(signal: SIGTERM, queue: .main)
    sigterm.setEventHandler { NSApp.terminate(nil) }
    sigterm.resume()
    let parent = getppid()
    let parentExit = DispatchSource.makeProcessSource(identifier: parent, eventMask: .exit, queue: .main)
    parentExit.setEventHandler { NSApp.terminate(nil) }
    parentExit.resume()
    if getppid() != parent { exit(0) }
    withExtendedLifetime((delegate, sigterm, parentExit)) { app.run() }
    exit(0)
}

let usage = """
usage: twofaces look [--follow <yazi-id> --keys <json>] <file>...
       twofaces drag <file>...
       twofaces reveal <file>...
       twofaces services <file>...
       twofaces perform <service> <file>...
"""

let args = CommandLine.arguments.dropFirst()
switch args.first {
case "look":
    var rest = args.dropFirst()
    var yazi: String?
    var bindings: [Binding] = []
    if rest.first == "--follow" {
        guard rest.count >= 4, rest[rest.startIndex + 2] == "--keys" else { fail("--follow needs a yazi instance id and --keys") }
        yazi = rest[rest.startIndex + 1]
        do {
            bindings = try JSONDecoder().decode([Binding].self, from: Data(rest[rest.startIndex + 3].utf8))
        } catch {
            fail("--keys is not a valid keymap: \(error)")
        }
        rest = rest.dropFirst(4)
    }
    runApp(Preview(urls: fileURLs(rest), yazi: yazi, bindings: bindings))
case "drag":
    runApp(Drag(urls: fileURLs(args.dropFirst())))
case "reveal":
    NSWorkspace.shared.activateFileViewerSelecting(fileURLs(args.dropFirst()))
case "services":
    for title in services(for: fileURLs(args.dropFirst())) { print(title) }
case "perform":
    guard args.count >= 3 else { fail("perform needs a service name and files") }
    perform(service: args[args.startIndex + 1], on: fileURLs(args.dropFirst(2)))
default:
    FileHandle.standardError.write(Data("\(usage)\n".utf8))
    exit(1)
}
