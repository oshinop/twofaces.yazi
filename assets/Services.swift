import AppKit
import UniformTypeIdentifiers

private let finder = "com.apple.finder"
private let fileTypes: Set<String> = ["NSFilenamesPboardType", "public.file-url", "NSURLPboardType", "public.url", "Apple URL pasteboard type"]
private let filenames = NSPasteboard.PasteboardType("NSFilenamesPboardType")

private func contexts(_ value: Any?) -> [[String: Any]] {
    if let one = value as? [String: Any] { return [one] }
    return value as? [[String: Any]] ?? []
}

private func appIDs(_ context: [String: Any]) -> [String] {
    let value = context["NSApplicationIdentifier"]
    return value as? [String] ?? (value as? String).map { [$0] } ?? []
}

private func enabled(_ service: [String: Any], title: String, status: [String: Any]) -> Bool {
    let key = "\(service["NSBundleIdentifier"] as? String ?? "") - \(title) - \(service["NSMessage"] as? String ?? "")"
    if let state = status[key] as? [String: Any] {
        return (state["enabled_context_menu"] ?? state["enabled_services_menu"]) as? Bool ?? false
    }
    return service["NSRequiredContext"] != nil
}

private func accepts(_ service: [String: Any], _ types: [UTType]) -> Bool {
    let sendTypes = service["NSSendTypes"] as? [String] ?? []
    if sendTypes.contains(where: fileTypes.contains) { return true }
    let sendFileTypes = (service["NSSendFileTypes"] as? [String] ?? []).compactMap(UTType.init)
    return !sendFileTypes.isEmpty && types.allSatisfy { type in sendFileTypes.contains { type.conforms(to: $0) } }
}

func services(for urls: [URL]) -> [String] {
    let registry = UserDefaults(suiteName: "com.apple.ServicesMenu.Services")?.dictionary(forKey: "NSServices")
    let vended = registry?["CFVendedServices"] as? [[String: Any]] ?? []
    let status = UserDefaults(suiteName: "pbs")?.dictionary(forKey: "NSServicesStatus") ?? [:]
    let types = urls.map { (try? $0.resourceValues(forKeys: [.contentTypeKey]).contentType) ?? .item }
    let titles = vended.compactMap { service -> String? in
        guard let title = (service["NSMenuItem"] as? [String: Any])?["default"] as? String,
              enabled(service, title: title, status: status),
              !contexts(service["NSForbiddenContext"]).contains(where: { appIDs($0).contains(finder) }),
              contexts(service["NSRequiredContext"]).allSatisfy({ appIDs($0).isEmpty || appIDs($0).contains(finder) }),
              accepts(service, types)
        else { return nil }
        return title
    }
    return Array(Set(titles)).sorted { $0.localizedStandardCompare($1) == .orderedAscending }
}

func perform(service: String, on urls: [URL]) {
    let pasteboard = NSPasteboard(name: NSPasteboard.Name("twofaces"))
    pasteboard.clearContents()
    pasteboard.writeObjects(urls as [NSURL])
    pasteboard.addTypes([filenames, .string], owner: nil)
    pasteboard.setPropertyList(urls.map(\.path), forType: filenames)
    pasteboard.setString(urls.map(\.path).joined(separator: "\n"), forType: .string)
    if !NSPerformService(service, pasteboard) { fail("service failed: \(service)") }
}
