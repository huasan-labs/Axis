import AppKit
import WebKit
import UniformTypeIdentifiers
import ServiceManagement
import AxisCore

protocol BoardWindowHost: AnyObject {
    var english: Bool { get }
    var hideDock: Bool { get }
    var defaultThemeId: String { get }
    var activeHotKeyLabel: String { get }
    var windowCount: Int { get }
    var today: String { get }
    var clock: DateFormatter { get }
    func isValidBuiltinTheme(_ id: String) -> Bool
    func isThemeDark(_ id: String) -> Bool
    func label(_ zh: String, _ en: String) -> String
    func localError(_ error: Error) -> String
    func customThemePayload() -> [String: Any]?
    func alert(_ message: String)
    func boardWindowDidBecomeKey(_ controller: BoardWindowController)
    func boardWindowDidChangeState(_ controller: BoardWindowController)
    func boardWindowDidChangeVisibility(_ controller: BoardWindowController)
    func boardWindowRequestsClose(_ controller: BoardWindowController)
    func boardWindowRequestsNewWindow(from controller: BoardWindowController)
    func boardWindow(_ controller: BoardWindowController, canSwitchTo url: URL) -> Bool
    func boardWindow(_ controller: BoardWindowController, setLanguage lang: String)
    func boardWindowRequestsImportTheme(_ controller: BoardWindowController)
    func boardWindow(_ controller: BoardWindowController, setCustomHotKey code: UInt32, modifiers: UInt32, label: String)
    func boardWindowRequestsToggleHideDock(_ controller: BoardWindowController)
    func boardWindowRequestsToggleOnceDaily(_ controller: BoardWindowController)
    func boardWindowRequestsToggleLaunchAtLogin(_ controller: BoardWindowController)
    func boardWindowRequestsOpenAgentGuide(_ controller: BoardWindowController)
    func boardWindow(_ controller: BoardWindowController, copyAgentPromptFor url: URL)
}

final class BoardWindowController: NSObject, NSWindowDelegate, WKScriptMessageHandler, WKNavigationDelegate {
    struct FileStamp: Equatable {
        let inode: UInt64
        let size: UInt64
        let modified: Date
        init(_ url: URL) throws {
            let a = try FileManager.default.attributesOfItem(atPath: url.path)
            inode = (a[.systemFileNumber] as? NSNumber)?.uint64Value ?? 0
            size = (a[.size] as? NSNumber)?.uint64Value ?? 0
            modified = a[.modificationDate] as? Date ?? .distantPast
        }
    }

    private let prefs = UserDefaults.standard
    weak var host: BoardWindowHost?
    var record: WindowRecord
    var panel: NSPanel!
    var web: WKWebView!
    var store: Store!
    var scopedURL: URL?
    var scopedArchiveURL: URL?
    var previousStamp: FileStamp?
    var last = ""
    var lastError = ""
    var day = ""
    var ready = false

    var id: String { record.id }
    var isVisible: Bool { panel != nil && panel.isVisible && !panel.isMiniaturized }
    var displayName: String { store.url.deletingPathExtension().lastPathComponent }
    var fileName: String { store.url.lastPathComponent }

    init(record: WindowRecord, host: BoardWindowHost, cascadeFrom referenceFrame: NSRect? = nil) {
        self.record = record
        self.host = host
        super.init()

        var selected = URL(fileURLWithPath: record.path)
        var stale = false
        if let bookmark = record.bookmark,
           let resolved = try? URL(resolvingBookmarkData: bookmark, options: [.withoutUI], relativeTo: nil, bookmarkDataIsStale: &stale) {
            selected = resolved
            if resolved.startAccessingSecurityScopedResource() { scopedURL = resolved }
            if stale {
                self.record.path = resolved.path
                self.record.bookmark = try? resolved.bookmarkData(options: [], includingResourceValuesForKeys: nil, relativeTo: nil)
            }
        }
        self.store = Store(selected)

        let config = WKWebViewConfiguration()
        config.userContentController.add(self, name: "axis")
        web = WKWebView(frame: .zero, configuration: config)
        web.navigationDelegate = self

        panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 420, height: record.compact ? 420 : 720),
            styleMask: [.titled, .closable, .resizable, .miniaturizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        panel.isReleasedWhenClosed = false
        panel.titlebarAppearsTransparent = true
        panel.titleVisibility = .hidden
        panel.isMovableByWindowBackground = true
        panel.minSize = NSSize(width: 350, height: 280)
        panel.center()
        PanelLayout.restore(
            panel,
            frameName: record.frameName,
            compact: record.compact,
            legacyPrimary: record.legacyPrimary,
            cascadeFrom: referenceFrame
        )
        panel.delegate = self
        panel.hidesOnDeactivate = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .canJoinAllApplications]
        panel.contentView = web
        applyStyle()

        let url = Bundle.main.resourceURL!.appendingPathComponent("Web/index.html")
        web.loadFileURL(url, allowingReadAccessTo: url.deletingLastPathComponent())
    }

    func teardown() {
        persistPanelFrame()
        panel.delegate = nil
        panel.orderOut(nil)
        web.navigationDelegate = nil
        web.configuration.userContentController.removeScriptMessageHandler(forName: "axis")
        scopedURL?.stopAccessingSecurityScopedResource()
        scopedURL = nil
        scopedArchiveURL?.stopAccessingSecurityScopedResource()
        scopedArchiveURL = nil
    }

    var archiveURL: URL {
        if let path = record.archivePath, !path.isEmpty {
            if let existing = scopedArchiveURL, existing.path == path { return existing }
            var selected = URL(fileURLWithPath: path, isDirectory: true)
            var stale = false
            if let bookmark = record.archiveBookmark,
               let resolved = try? URL(resolvingBookmarkData: bookmark, options: [.withoutUI], relativeTo: nil, bookmarkDataIsStale: &stale) {
                selected = resolved
                if resolved.startAccessingSecurityScopedResource() { scopedArchiveURL = resolved }
            }
            return selected
        }
        return store.url.deletingLastPathComponent().appendingPathComponent("Archive", isDirectory: true)
    }

    var resolvedThemeId: String {
        guard let host else { return record.themeId ?? "warm-paper" }
        if let stored = record.themeId {
            if stored == "custom", host.customThemePayload() != nil { return "custom" }
            if host.isValidBuiltinTheme(stored) { return stored }
        }
        return host.defaultThemeId
    }

    func setTheme(_ id: String) {
        guard let host else { return }
        if id == "custom", host.customThemePayload() != nil {
            record.themeId = "custom"
        } else if host.isValidBuiltinTheme(id) {
            record.themeId = id
        } else {
            return
        }
        applyStyle()
        host.boardWindowDidChangeState(self)
        refresh(force: true)
    }

    func applyStyle() {
        guard let host else { return }
        panel.level = record.pinned ? .floating : .normal
        panel.appearance = NSAppearance(named: host.isThemeDark(resolvedThemeId) ? .darkAqua : .aqua)
        panel.title = "\(displayName) · \(host.label("主轴 · Axis", "Axis"))"
    }

    func persistPanelFrame() {
        guard panel != nil else { return }
        panel.saveFrame(usingName: record.frameName)
        prefs.set(NSStringFromSize(panel.frame.size), forKey: record.compact ? record.miniSizeKey : record.fullSizeKey)
    }

    func show(activate: Bool = true) {
        if activate { NSApp.activate(ignoringOtherApps: true) }
        panel.deminiaturize(nil)
        panel.makeKeyAndOrderFront(nil)
        if record.hidden {
            record.hidden = false
            host?.boardWindowDidChangeState(self)
        }
        host?.boardWindowDidChangeVisibility(self)
    }

    func hide(markHidden: Bool = true) {
        persistPanelFrame()
        panel.orderOut(nil)
        if markHidden && !record.hidden {
            record.hidden = true
            host?.boardWindowDidChangeState(self)
        }
        host?.boardWindowDidChangeVisibility(self)
    }

    func windowDidBecomeKey(_ notification: Notification) {
        if let host, !host.hideDock { NSApp.activate(ignoringOtherApps: true) }
        host?.boardWindowDidBecomeKey(self)
    }

    func windowDidResize(_ notification: Notification) { persistPanelFrame() }
    func windowDidMove(_ notification: Notification) { persistPanelFrame() }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        host?.boardWindowRequestsClose(self)
        return false
    }

    func send(_ name: String, _ value: Any) {
        guard ready else { return }
        web.callAsyncJavaScript("window[name](value)", arguments: ["name": name, "value": value], in: nil, in: .page, completionHandler: nil)
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        ready = true
        if let host {
            send("setLanguage", host.english ? "en" : "zh")
        }
        refresh(force: true)
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        ready = false
        webView.reload()
    }

    func chooseFile() {
        guard let host else { return }
        let picker = NSOpenPanel()
        picker.allowedContentTypes = ["md", "markdown"].compactMap { UTType(filenameExtension: $0) }
        picker.directoryURL = store.url.deletingLastPathComponent()
        guard picker.runModal() == .OK, let url = picker.url else { return }
        guard host.boardWindow(self, canSwitchTo: url) else { return }
        do {
            _ = try Board(Data(contentsOf: url))
            let hasAccess = url.startAccessingSecurityScopedResource()
            scopedURL?.stopAccessingSecurityScopedResource()
            scopedURL = hasAccess ? url : nil
            store = Store(url)
            record.path = url.path
            record.bookmark = try? url.bookmarkData(options: [], includingResourceValuesForKeys: nil, relativeTo: nil)
            previousStamp = nil
            applyStyle()
            host.boardWindowDidChangeState(self)
            refresh(force: true)
        } catch {
            host.alert(error.localizedDescription)
        }
    }

    func chooseArchiveDir() {
        guard let host else { return }
        let picker = NSOpenPanel()
        picker.canChooseFiles = false
        picker.canChooseDirectories = true
        picker.canCreateDirectories = true
        picker.directoryURL = archiveURL.deletingLastPathComponent()
        guard picker.runModal() == .OK, let url = picker.url else { return }
        let hasAccess = url.startAccessingSecurityScopedResource()
        scopedArchiveURL?.stopAccessingSecurityScopedResource()
        scopedArchiveURL = hasAccess ? url : nil
        record.archivePath = url.path
        record.archiveBookmark = try? url.bookmarkData(options: [], includingResourceValuesForKeys: nil, relativeTo: nil)
        host.boardWindowDidChangeState(self)
        refresh(force: true)
    }

    func openEditor() {
        NSWorkspace.shared.open([store.url], withApplicationAt: URL(fileURLWithPath: "/System/Applications/TextEdit.app"), configuration: NSWorkspace.OpenConfiguration()) { _, error in
            if let error { DispatchQueue.main.async { self.host?.alert(error.localizedDescription) } }
        }
    }

    func openAppSettings() {
        guard let host else { return }
        show()
        send("openAppSettings", [
            "sourcePath": store.url.path,
            "archivePath": archiveURL.path,
            "key": host.activeHotKeyLabel,
            "hideDock": host.hideDock,
            "onceDaily": prefs.bool(forKey: "onceDaily"),
            "launchAtLogin": SMAppService.mainApp.status == .enabled
        ])
    }

    func showOnboarding() {
        show()
        send("openOnboarding", ["sourcePath": store.url.path, "archivePath": archiveURL.path])
    }

    func openShortcutRecorder() {
        guard let host else { return }
        show()
        send("openShortcutRecorder", host.activeHotKeyLabel)
    }

    func refresh(force: Bool = false) {
        guard ready, let host else { return }
        do {
            let stamp = try FileStamp(store.url)
            guard force || previousStamp != stamp || day != host.today || !lastError.isEmpty else { return }
            let data = try Data(contentsOf: store.url)
            let b = try Board(data)
            if b.tasks.contains(where: { $0.checked }) {
                let nowStamp = host.clock.string(from: Date())
                try store.update(revision: b.revision) { snapshot in
                    var updated = data
                    while let task = snapshot.tasks.first(where: { $0.checked }) {
                        updated = try snapshot.change("done", line: task.line, text: "", group: "", stamp: nowStamp)
                        snapshot = try Board(updated)
                    }
                    return updated
                }
                refresh(force: true)
                return
            }
            let cutoff = ArchiveStore.cutoffDate(today: host.today, keepDays: 7)
            if b.logs.contains(where: { String($0.stamp.prefix(10)) < cutoff }) {
                if let moved = try? ArchiveStore.archiveOlderLogs(store: store, archiveDir: archiveURL, today: host.today, keepDays: 7), moved > 0 {
                    refresh(force: true)
                    return
                }
            }
            previousStamp = stamp
            last = b.revision
            day = host.today
            lastError = ""
            func rows(_ a: [Item]) throws -> Any { try JSONSerialization.jsonObject(with: JSONEncoder().encode(a)) }
            let mergedLogs = ArchiveStore.loadLogs(in: archiveURL) + b.logs
            var state: [String: Any] = [
                "language": host.english ? "en" : "zh",
                "categories": b.categories,
                "sectionFields": Board.sectionFields,
                "loop": b.loop,
                "hasLoop": b.hasLoop,
                "revision": last,
                "sourceID": store.url.path,
                "sourcePath": store.url.path,
                "archivePath": archiveURL.path,
                "bodyMarkdown": b.bodyMarkdown,
                "bodyStartLine": b.bodyStartLine,
                "todoSectionName": b.todoSectionName,
                "hasTodoSection": b.hasTodoSection,
                "showOnboarding": !prefs.bool(forKey: "onboarded"),
                "hideDock": host.hideDock,
                "onceDaily": prefs.bool(forKey: "onceDaily"),
                "launchAtLogin": SMAppService.mainApp.status == .enabled,
                "fields": b.fields,
                "directions": b.directions,
                "tasks": try rows(b.tasks),
                "logs": try rows(mergedLogs),
                "pinned": record.pinned,
                "compact": record.compact,
                "today": day,
                "file": store.url.lastPathComponent,
                "windowCount": host.windowCount,
                "key": host.activeHotKeyLabel,
                "theme": resolvedThemeId
            ]
            if let custom = host.customThemePayload() { state["customTheme"] = custom }
            send("render", state)
        } catch {
            if force || lastError != error.localizedDescription {
                lastError = error.localizedDescription
                send("unavailable", lastError)
            }
        }
    }

    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
        guard let host, message.frameInfo.isMainFrame, let p = message.body as? [String: Any], let op = p["op"] as? String else { return }
        switch op {
        case "language":
            guard let lang = p["language"] as? String, ["en", "zh"].contains(lang) else { return }
            host.boardWindow(self, setLanguage: lang)
            return
        case "pin":
            record.pinned.toggle()
            applyStyle()
            host.boardWindowDidChangeState(self)
        case "compact", "full":
            let mini = op == "compact"
            if mini != record.compact {
                PanelLayout.switchMode(
                    panel,
                    frameName: record.frameName,
                    fullKey: record.fullSizeKey,
                    miniKey: record.miniSizeKey,
                    toCompact: mini,
                    defaults: prefs
                )
                record.compact = mini
                host.boardWindowDidChangeState(self)
            }
        case "setTheme":
            guard let id = p["theme"] as? String else { return }
            setTheme(id)
            return
        case "setCustomHotKey":
            guard let code = p["keyCode"] as? Int, let mods = p["modifiers"] as? Int, let lbl = p["label"] as? String, mods != 0, !lbl.isEmpty else { return }
            host.boardWindow(self, setCustomHotKey: UInt32(code), modifiers: UInt32(mods), label: lbl)
            return
        case "completeOnboarding":
            prefs.set(true, forKey: "onboarded")
            return
        case "importTheme":
            host.boardWindowRequestsImportTheme(self)
            return
        case "drag":
            if let event = NSApp.currentEvent { panel.performDrag(with: event) }
            return
        case "copyAgentPrompt":
            host.boardWindow(self, copyAgentPromptFor: store.url)
            return
        case "openAgentGuide":
            host.boardWindowRequestsOpenAgentGuide(self)
            return
        case "newWindow":
            host.boardWindowRequestsNewWindow(from: self)
            return
        case "hide":
            hide(markHidden: true)
            return
        case "closeWindow":
            host.boardWindowRequestsClose(self)
            return
        case "toggleHideDock":
            host.boardWindowRequestsToggleHideDock(self)
            return
        case "toggleOnceDaily":
            host.boardWindowRequestsToggleOnceDaily(self)
            return
        case "toggleLaunchAtLogin":
            host.boardWindowRequestsToggleLaunchAtLogin(self)
            return
        case "source":
            openEditor()
            return
        case "choose":
            chooseFile()
            return
        case "chooseArchive":
            chooseArchiveDir()
            return
        default:
            do {
                guard p["sourceID"] as? String == store.url.path else { throw BoardError.stale }
                let stamp = host.clock.string(from: Date())
                try store.update(revision: p["revision"] as? String ?? "") {
                    if op == "replaceLines" {
                        return try $0.replaceLines(start: p["start"] as? Int ?? -1, end: p["end"] as? Int ?? -1, with: p["text"] as? String ?? "")
                    }
                    if op == "appendBody" {
                        return try $0.appendBody(p["text"] as? String ?? "")
                    }
                    if op == "section" {
                        return try $0.updateSection(p["group"] as? String ?? "", values: p["values"] as? [String: String] ?? [:], items: p["items"] as? [String] ?? [])
                    }
                    if ["addCategory", "renameCategory", "removeCategory"].contains(op) {
                        return try $0.category(op, from: p["group"] as? String ?? "", to: p["text"] as? String ?? "")
                    }
                    return try $0.change(op, line: p["line"] as? Int ?? -1, text: p["text"] as? String ?? "", group: p["group"] as? String ?? "", stamp: stamp)
                }
                send("saved", op)
            } catch {
                send("notice", host.localError(error))
            }
        }
        refresh(force: true)
    }
}
