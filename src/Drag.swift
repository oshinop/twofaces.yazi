import AppKit

private let iconSize: CGFloat = 64
private let windowSize: CGFloat = 256
private let frameSize: CGFloat = 96
private let frameRadius: CGFloat = 16
private let frameDash: [CGFloat] = [6, 4]

private func centered(in bounds: NSRect, size: CGFloat) -> NSRect {
    NSRect(x: (bounds.width - size) / 2, y: (bounds.height - size) / 2, width: size, height: size)
}

private func icon(for url: URL) -> NSImage {
    (try? url.resourceValues(forKeys: [.effectiveIconKey]).effectiveIcon as? NSImage) ?? NSWorkspace.shared.icon(forFile: url.path)
}

final class DragSource: NSView, NSDraggingSource {
    let urls: [URL]
    let image: NSImage

    init(urls: [URL]) {
        self.urls = urls
        image = urls.count == 1 ? icon(for: urls[0]) : NSImage(named: NSImage.multipleDocumentsName)!
        super.init(frame: NSRect(x: 0, y: 0, width: windowSize, height: windowSize))
        addTrackingArea(NSTrackingArea(rect: bounds, options: [.mouseEnteredAndExited, .activeAlways], owner: self))
    }

    required init?(coder: NSCoder) { nil }

    override func draw(_ dirtyRect: NSRect) {
        let frame = NSBezierPath(roundedRect: centered(in: bounds, size: frameSize), xRadius: frameRadius, yRadius: frameRadius)
        let perimeter = 4 * (frameSize - 2 * frameRadius) + 2 * .pi * frameRadius
        let period = frameDash.reduce(0, +)
        let scale = perimeter / (period * (perimeter / period).rounded())
        let dash = frameDash.map { $0 * scale }
        frame.lineWidth = 2
        frame.setLineDash(dash, count: dash.count, phase: 0)
        NSColor.controlAccentColor.setStroke()
        frame.stroke()
        image.draw(in: centered(in: bounds, size: iconSize))
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseExited(with event: NSEvent) {
        NSApp.terminate(nil)
    }

    override func mouseDown(with event: NSEvent) {
        trackingAreas.forEach(removeTrackingArea)
        window?.orderOut(nil)
        let frame = centered(in: bounds, size: iconSize)
        let items = urls.map { url -> NSDraggingItem in
            let item = NSDraggingItem(pasteboardWriter: url as NSURL)
            item.setDraggingFrame(frame, contents: icon(for: url))
            return item
        }
        beginDraggingSession(with: items, event: event, source: self)
    }

    func draggingSession(_ session: NSDraggingSession, sourceOperationMaskFor context: NSDraggingContext) -> NSDragOperation {
        .every
    }

    func draggingSession(_ session: NSDraggingSession, endedAt screenPoint: NSPoint, operation: NSDragOperation) {
        guard operation == .delete else { return NSApp.terminate(nil) }
        NSWorkspace.shared.recycle(urls) { _, _ in NSApp.terminate(nil) }
    }
}

final class Drag: NSObject, NSApplicationDelegate {
    let urls: [URL]
    var window: NSWindow?

    init(urls: [URL]) {
        self.urls = urls
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let mouse = NSEvent.mouseLocation
        let frame = NSRect(x: mouse.x - windowSize / 2, y: mouse.y - windowSize / 2, width: windowSize, height: windowSize)
        let window = NSWindow(contentRect: frame, styleMask: .borderless, backing: .buffered, defer: false)
        window.isOpaque = false
        window.backgroundColor = .clear
        window.level = .statusBar
        window.contentView = DragSource(urls: urls)
        window.orderFrontRegardless()
        self.window = window
    }
}
