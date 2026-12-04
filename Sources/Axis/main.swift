import AppKit
import WebKit
import UniformTypeIdentifiers
import Carbon
import ServiceManagement
import AxisCore

private let prefs = UserDefaults.standard
private let combos: [(String, UInt32, UInt32)] = [
    ("⌃ ⌥ Space", UInt32(kVK_Space), UInt32(controlKey | optionKey)),
    ("⌃ ⇧ Space", UInt32(kVK_Space), UInt32(controlKey | shiftKey)),
    ("⌃ ⌥ A", UInt32(kVK_ANSI_A), UInt32(controlKey | optionKey))
]
private struct ThemeSpec {
    let id: String
    let name: String
    let dark: Bool
    let group: Int
}
private let builtinThemes: [ThemeSpec] = [
    // Group 0: High-Contrast Light (4)
    ThemeSpec(id: "warm-paper", name: "Warm Paper", dark: false, group: 0),
    ThemeSpec(id: "sage-mist", name: "Sage Mist", dark: false, group: 0),
    ThemeSpec(id: "latte-cream", name: "Latte Cream", dark: false, group: 0),
    ThemeSpec(id: "studio-slate", name: "Studio Slate", dark: false, group: 0),
    // Group 1: High-Visibility Dark (4)
    ThemeSpec(id: "signal-amber", name: "Signal Amber", dark: true, group: 1),
    ThemeSpec(id: "forest-pine", name: "Forest Pine", dark: true, group: 1),
    ThemeSpec(id: "espresso-gold", name: "Espresso Gold", dark: true, group: 1),
    ThemeSpec(id: "obsidian-paper", name: "Obsidian Paper", dark: true, group: 1)
]

private final class Dashboard: NSObject, NSApplicationDelegate, BoardWindowHost {
    var windows: [BoardWindowController] = []
    weak var activeWindow: BoardWindowController?
    var lastVisibleIDs: [String] = []
    var timer: Timer?
    var hotKey: EventHotKeyRef?
    var statusItem: NSStatusItem?

    var hideDock: Bool { prefs.bool(forKey: "hideDock") }
    var english: Bool { prefs.string(forKey: "uiLanguage") == "en" }
    var windowCount: Int { windows.count }

    let clock: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd HH:mm"
        return f
    }()

    var today: String { String(clock.string(from: Date()).prefix(10)) }
    var currentWindow: BoardWindowController? { activeWindow ?? windows.first }

    func ensureDefaultBoardFile() throws -> URL {
        let dir = try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true).appendingPathComponent("Axis")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let file = dir.appendingPathComponent("Board.md")
        if !FileManager.default.fileExists(atPath: file.path) {
            try FileManager.default.copyItem(at: Bundle.main.resourceURL!.appendingPathComponent("Example.md"), to: file)
        }
        let guideDest = dir.appendingPathComponent("AXIS-FORMAT.md")
        if !FileManager.default.fileExists(atPath: guideDest.path),
           let guideSrc = Bundle.main.resourceURL?.appendingPathComponent("AXIS-FORMAT.md"),
           FileManager.default.fileExists(atPath: guideSrc.path) {
            try? FileManager.default.copyItem(at: guideSrc, to: guideDest)
        }
        return file
    }

    func applicationDidFinishLaunching(_ n: Notification) {
        prefs.register(defaults: ["pinned": true, "hotKey": 0, "theme": "system"])
        let defaultFile: URL
        do {
            defaultFile = try ensureDefaultBoardFile()
        } catch {
            NSAlert(error: error).runModal()
            NSApp.terminate(nil)
            return
        }

        let records = WindowSession.load(from: prefs, fallbackPath: defaultFile.path)
        for record in records {
            let controller = BoardWindowController(record: record, host: self)
            windows.append(controller)
        }
        activeWindow = windows.first
        saveSession()

        applyDockPolicy()
        menus()

        InstallEventHandler(GetApplicationEventTarget(), { _, _, context in
            guard let context else { return OSStatus(eventNotHandledErr) }
            Unmanaged<Dashboard>.fromOpaque(context).takeUnretainedValue().toggle()
            return noErr
        }, 1, [EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))], Unmanaged.passUnretained(self).toOpaque(), nil)
        restoreHotKey()

        if hotKey == nil || !prefs.bool(forKey: "onceDaily") || prefs.string(forKey: "lastShown") != today {
            let initial = windows.filter { !$0.record.hidden }
            showWindows(initial.isEmpty ? Array(windows.prefix(1)) : initial)
        }

        timer = Timer.scheduledTimer(withTimeInterval: 0.8, repeats: true) { [weak self] _ in
            self?.refreshAll(force: false)
        }
        timer?.tolerance = 0.2
    }

    func applicationWillTerminate(_ notification: Notification) {
        for w in windows { w.persistPanelFrame() }
        saveSession()
    }

    func application(_ sender: NSApplication, open urls: [URL]) {
        for url in urls where ["md", "markdown"].contains(url.pathExtension.lowercased()) {
            openBoardURLInNewWindow(url)
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        if !hasVisibleWindows {
            let targets = windows.filter { !$0.record.hidden }
            showWindows(targets.isEmpty ? windows : targets)
        } else {
            NSApp.activate(ignoringOtherApps: true)
        }
        return false
    }

    func saveSession() {
        WindowSession.save(windows.map(\.record), to: prefs)
    }

    func refreshAll(force: Bool = false) {
        for w in windows { w.refresh(force: force) }
    }

    func styleAll() {
        for w in windows { w.applyStyle() }
    }

    func showWindows(_ targets: [BoardWindowController]) {
        guard !targets.isEmpty else { return }
        NSApp.activate(ignoringOtherApps: true)
        for (idx, w) in targets.enumerated() {
            w.show(activate: idx == targets.count - 1)
        }
        activeWindow = targets.last
        prefs.set(today, forKey: "lastShown")
    }

    @objc func showAllWindows() {
        showWindows(windows)
    }

    @objc func hideAllWindows() {
        let visible = windows.filter(\.isVisible)
        if !visible.isEmpty {
            lastVisibleIDs = visible.map(\.id)
        }
        for w in visible {
            w.hide(markHidden: false)
        }
    }

    @objc func toggle() {
        let visible = windows.filter(\.isVisible)
        if !visible.isEmpty {
            lastVisibleIDs = visible.map(\.id)
            for w in visible {
                w.hide(markHidden: false)
            }
        } else {
            var targets = lastVisibleIDs.compactMap { id in windows.first(where: { $0.id == id }) }
            if targets.isEmpty {
                targets = windows.filter { !$0.record.hidden }
            }
            if targets.isEmpty {
                targets = windows
            }
            showWindows(targets)
        }
    }

    @objc func toggleSpecificWindow(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? String,
              let target = windows.first(where: { $0.id == id }) else { return }
        if target.isVisible {
            target.hide(markHidden: true)
        } else {
            target.show(activate: true)
            activeWindow = target
            prefs.set(today, forKey: "lastShown")
        }
    }

    func openBoardURLInNewWindow(_ url: URL, cascadeFrom referenceFrame: NSRect? = nil) {
        let normalized = WindowSession.normalizePath(url.path)
        if let existing = windows.first(where: { WindowSession.normalizePath($0.store.url.path) == normalized }) {
            existing.show(activate: true)
            activeWindow = existing
            existing.send("toast", label("该看板已在窗口中打开。", "This board is already open."))
            return
        }
        do {
            _ = try Board(Data(contentsOf: url))
            let bookmark = try? url.bookmarkData(options: [], includingResourceValuesForKeys: nil, relativeTo: nil)
            let record = WindowRecord(
                path: url.path,
                bookmark: bookmark,
                pinned: currentWindow?.record.pinned ?? true,
                compact: false,
                hidden: false,
                themeId: currentWindow?.resolvedThemeId ?? defaultThemeId,
                legacyPrimary: false
            )
            let ref = referenceFrame ?? currentWindow?.panel.frame
            let controller = BoardWindowController(record: record, host: self, cascadeFrom: ref)
            windows.append(controller)
            activeWindow = controller
            saveSession()
            menus()
            controller.show(activate: true)
            prefs.set(today, forKey: "lastShown")
            refreshAll(force: true)
        } catch {
            alert(error.localizedDescription)
        }
    }

    @objc func newWindow() {
        let picker = NSOpenPanel()
        picker.allowedContentTypes = ["md", "markdown"].compactMap { UTType(filenameExtension: $0) }
        picker.directoryURL = currentWindow?.store.url.deletingLastPathComponent()
        picker.prompt = label("打开为新窗口", "Open in New Window")
        guard picker.runModal() == .OK, let url = picker.url else { return }
        openBoardURLInNewWindow(url)
    }

    @objc func closeCurrentWindow() {
        guard let target = currentWindow else { return }
        boardWindowRequestsClose(target)
    }

    var defaultThemeId: String {
        if let stored = prefs.string(forKey: "themeId") {
            if stored == "custom", customThemePayload() != nil { return "custom" }
            if isValidBuiltinTheme(stored) { return stored }
        }
        let legacy = prefs.string(forKey: "theme") ?? "system"
        if legacy == "light" { return "warm-paper" }
        if legacy == "dark" { return "signal-amber" }
        let darkNow = NSApp.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        return darkNow ? "signal-amber" : "warm-paper"
    }

    var currentThemeId: String { currentWindow?.resolvedThemeId ?? defaultThemeId }

    func isValidBuiltinTheme(_ id: String) -> Bool {
        builtinThemes.contains(where: { $0.id == id })
    }

    func customThemePayload() -> [String: Any]? {
        guard let data = prefs.data(forKey: "customThemeJSON"),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let tokens = obj["tokens"] as? [String: String], !tokens.isEmpty else { return nil }
        return obj
    }

    func isThemeDark(_ id: String) -> Bool {
        if id == "custom", let obj = customThemePayload() {
            return (obj["mode"] as? String) != "light"
        }
        return builtinThemes.first(where: { $0.id == id })?.dark ?? false
    }

    func statusBarImage() -> NSImage {
        let img = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { _ in
            NSColor.black.setFill()
            NSBezierPath(roundedRect: NSRect(x: 2, y: 12, width: 14, height: 3), xRadius: 1.5, yRadius: 1.5).fill()
            NSBezierPath(roundedRect: NSRect(x: 7.5, y: 3, width: 3, height: 10), xRadius: 1.5, yRadius: 1.5).fill()
            return true
        }
        img.isTemplate = true
        return img
    }

    func ensureStatusItem() {
        if statusItem == nil {
            let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
            if let btn = item.button {
                btn.image = statusBarImage()
                btn.toolTip = label("左键显示/隐藏 Axis，右键打开菜单", "Left-click to toggle Axis, right-click for menu")
                btn.target = self
                btn.action = #selector(statusItemClicked(_:))
                btn.sendAction(on: [.leftMouseUp, .rightMouseUp])
            }
            statusItem = item
        } else {
            statusItem?.button?.toolTip = label("左键显示/隐藏 Axis，右键打开菜单", "Left-click to toggle Axis, right-click for menu")
        }
    }

    func applyDockPolicy() {
        ensureStatusItem()
        NSApp.setActivationPolicy(hideDock ? .accessory : .regular)
    }

    @objc func statusItemClicked(_ sender: NSStatusBarButton) {
        if let event = NSApp.currentEvent, event.type == .rightMouseUp || event.modifierFlags.contains(.option) {
            let menu = buildStatusMenu()
            statusItem?.menu = menu
            statusItem?.button?.performClick(nil)
            statusItem?.menu = nil
        } else {
            toggle()
        }
    }

    func buildStatusMenu() -> NSMenu {
        let m = NSMenu()
        func add(_ title: String, _ action: Selector, _ tag: Int = 0, _ state: NSControl.StateValue = .off) {
            let i = m.addItem(withTitle: title, action: action, keyEquivalent: "")
            i.target = self; i.tag = tag; i.state = state
        }

        if windows.count > 1 {
            let header = m.addItem(withTitle: label("看板窗口（点击单独显隐）", "Board Windows (Click to Toggle)"), action: nil, keyEquivalent: "")
            header.isEnabled = false
            for w in windows {
                let item = m.addItem(withTitle: w.fileName, action: #selector(toggleSpecificWindow(_:)), keyEquivalent: "")
                item.target = self
                item.representedObject = w.id
                item.state = w.isVisible ? .on : .off
            }
            m.addItem(.separator())
            add(label("显示全部看板", "Show All Boards"), #selector(showAllWindows))
            add(label("隐藏全部看板", "Hide All Boards"), #selector(hideAllWindows))
        } else {
            add(label("显示 / 隐藏看板", "Show / Hide Board"), #selector(toggle))
        }
        add(label("新建看板窗口…", "New Board Window…"), #selector(newWindow))
        add(label("设置…", "Settings…"), #selector(openAppSettings))
        m.addItem(.separator())
        add(label("选择 Markdown 文件…", "Choose Markdown File…"), #selector(choose))
        add(label("选择归档目录…", "Choose Archive Folder…"), #selector(chooseArchiveDir))
        add(label("编辑当前 Markdown…", "Open Markdown in TextEdit…"), #selector(openEditor))
        add(label("复制 AI 生成提示词", "Copy AI Prompt"), #selector(copyAgentPrompt))
        add(label("打开格式语法说明 (AXIS-FORMAT.md)", "Open Syntax Guide (AXIS-FORMAT.md)"), #selector(openAgentGuide))
        add(label("数据位置与使用引导…", "File Locations & Setup Guide…"), #selector(showOnboardingMenu))
        m.addItem(.separator())
        let themeItem = m.addItem(withTitle: label("主题", "Theme"), action: nil, keyEquivalent: "")
        themeItem.submenu = buildThemeSubmenu()
        let keyItem = m.addItem(withTitle: label("显示 / 隐藏快捷键", "Show / Hide Shortcut"), action: nil, keyEquivalent: "")
        keyItem.submenu = buildHotKeySubmenu()
        m.addItem(.separator())
        add(label("仅在菜单栏显示（隐藏 Dock 图标）", "Menu Bar Only (Hide Dock Icon)"), #selector(dockMenu(_:)), 0, hideDock ? .on : .off)
        add(label("每天仅首次启动时自动展示", "Show on First Launch Each Day"), #selector(dailyMenu(_:)), 0, prefs.bool(forKey: "onceDaily") ? .on : .off)
        add(label("登录时启动", "Launch at Login"), #selector(loginMenu(_:)), 0, SMAppService.mainApp.status == .enabled ? .on : .off)
        m.addItem(.separator())
        m.addItem(withTitle: label("退出 Axis", "Quit Axis"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        return m
    }

    var activeHotKeyLabel: String {
        guard hotKey != nil else { return label("未注册快捷键", "Shortcut unavailable") }
        let idx = prefs.integer(forKey: "hotKey")
        if idx == -1, let lbl = prefs.string(forKey: "customHotKeyLabel"), !lbl.isEmpty { return lbl }
        return combos.indices.contains(idx) ? combos[idx].0 : combos[0].0
    }

    func restoreHotKey() {
        let idx = prefs.integer(forKey: "hotKey")
        if idx == -1, let lbl = prefs.string(forKey: "customHotKeyLabel"), !lbl.isEmpty {
            let code = UInt32(prefs.integer(forKey: "customHotKeyCode"))
            let mods = UInt32(prefs.integer(forKey: "customHotKeyModifiers"))
            if mods != 0 {
                registerCustomKey(code: code, modifiers: mods, labelText: lbl, silentFallback: true)
                return
            }
        }
        registerKey(idx)
    }

    func registerCustomKey(code: UInt32, modifiers: UInt32, labelText: String, silentFallback: Bool = false) {
        var next: EventHotKeyRef?
        let status = RegisterEventHotKey(code, modifiers, EventHotKeyID(signature: 0x41584953, id: 1), GetApplicationEventTarget(), UInt32(kEventHotKeyExclusive), &next)
        guard status == noErr else {
            if silentFallback { registerKey(0); return }
            alert(label("快捷键 \(labelText) 注册失败（可能已被系统或其他应用占用）。请换一个组合。", "Shortcut \(labelText) could not be registered (conflict). Please try another combination."))
            return
        }
        if let old = hotKey { UnregisterEventHotKey(old) }
        hotKey = next
        prefs.set(-1, forKey: "hotKey")
        prefs.set(Int(code), forKey: "customHotKeyCode")
        prefs.set(Int(modifiers), forKey: "customHotKeyModifiers")
        prefs.set(labelText, forKey: "customHotKeyLabel")
        menus()
        refreshAll(force: true)
    }

    func registerKey(_ index: Int) {
        guard combos.indices.contains(index) else { registerKey(0); return }
        let combo = combos[index]
        var next: EventHotKeyRef?
        if hotKey != nil && prefs.integer(forKey: "hotKey") == index { return }
        let status = RegisterEventHotKey(combo.1, combo.2, EventHotKeyID(signature: 0x41584953, id: 1), GetApplicationEventTarget(), UInt32(kEventHotKeyExclusive), &next)
        guard status == noErr else {
            alert(label("快捷键注册失败（\(status)）。请在「看板 → 显示 / 隐藏快捷键」中选择其他组合。", "Shortcut registration failed (\(status)). Choose another under Board → Show / Hide Shortcut."))
            return
        }
        if let old = hotKey { UnregisterEventHotKey(old) }
        hotKey = next
        prefs.set(index, forKey: "hotKey")
        menus()
        refreshAll(force: true)
    }

    func label(_ zh: String, _ en: String) -> String { english ? en : zh }

    func localError(_ error: Error) -> String {
        guard english, let boardError = error as? BoardError else { return error.localizedDescription }
        switch boardError {
        case .stale: return "The file changed. Check the latest version and retry."
        case .format: return "Cannot safely edit this Markdown. Check headings, fences, and encoding."
        case .input: return "Check the value or selected item. Category names must be unique."
        case .occupiedCategory: return "Remove only empty categories without history or notes, and keep at least one category."
        }
    }

    func alert(_ message: String) {
        let a = NSAlert()
        a.messageText = message
        a.runModal()
    }

    func buildHotKeySubmenu() -> NSMenu {
        let keys = NSMenu(title: label("显示 / 隐藏快捷键", "Show / Hide Shortcut"))
        for (i, c) in combos.enumerated() {
            let item = keys.addItem(withTitle: c.0, action: #selector(keyMenu(_:)), keyEquivalent: "")
            item.target = self; item.tag = i
            item.state = (hotKey != nil && prefs.integer(forKey: "hotKey") == i) ? .on : .off
        }
        keys.addItem(.separator())
        let customLbl = prefs.string(forKey: "customHotKeyLabel") ?? ""
        let customTitle = customLbl.isEmpty ? label("自定义…", "Custom…") : label("自定义（\(customLbl)）…", "Custom (\(customLbl))…")
        let customItem = keys.addItem(withTitle: customTitle, action: #selector(customKeyMenu(_:)), keyEquivalent: "")
        customItem.target = self
        customItem.state = (hotKey != nil && prefs.integer(forKey: "hotKey") == -1) ? .on : .off
        return keys
    }

    func buildThemeSubmenu() -> NSMenu {
        let themeBar = NSMenu(title: label("主题", "Theme"))
        let activeId = currentThemeId
        for group in 0...1 {
            if group > 0 { themeBar.addItem(.separator()) }
            for (i, spec) in builtinThemes.enumerated() where spec.group == group {
                let item = themeBar.addItem(withTitle: spec.name, action: #selector(selectThemeMenu(_:)), keyEquivalent: "")
                item.target = self; item.tag = i
                item.state = (activeId == spec.id) ? .on : .off
            }
        }
        themeBar.addItem(.separator())
        if let custom = customThemePayload() {
            let customName = (custom["name"] as? String).flatMap { $0.isEmpty ? nil : $0 } ?? label("自定义主题", "Custom Theme")
            let item = themeBar.addItem(withTitle: customName, action: #selector(selectCustomThemeMenu(_:)), keyEquivalent: "")
            item.target = self
            item.state = (activeId == "custom") ? .on : .off
        }
        let imp = themeBar.addItem(withTitle: label("导入主题…", "Import Theme…"), action: #selector(importTheme), keyEquivalent: "")
        imp.target = self
        return themeBar
    }

    func buildWindowsSubmenu() -> NSMenu {
        let winMenu = NSMenu(title: label("窗口", "Window"))
        for w in windows {
            let item = winMenu.addItem(withTitle: w.fileName, action: #selector(toggleSpecificWindow(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = w.id
            item.state = w.isVisible ? .on : .off
        }
        winMenu.addItem(.separator())
        let showAll = winMenu.addItem(withTitle: label("显示全部看板", "Show All Boards"), action: #selector(showAllWindows), keyEquivalent: "")
        showAll.target = self
        let hideAll = winMenu.addItem(withTitle: label("隐藏全部看板", "Hide All Boards"), action: #selector(hideAllWindows), keyEquivalent: "")
        hideAll.target = self
        return winMenu
    }

    func menus() {
        let bar = NSMenu()
        func submenu(_ title: String, _ parent: NSMenu) -> NSMenu {
            let i = parent.addItem(withTitle: title, action: nil, keyEquivalent: "")
            let m = NSMenu(title: title); i.submenu = m; return m
        }
        func item(_ menu: NSMenu, _ label: String, _ action: Selector, _ key: String = "", _ tag: Int = 0) {
            let i = menu.addItem(withTitle: label, action: action, keyEquivalent: key); i.target = self; i.tag = tag
        }

        let app = submenu("Axis", bar)
        item(app, label("关于 Axis", "About Axis"), #selector(aboutAxis))
        app.addItem(.separator())
        item(app, label("设置…", "Settings…"), #selector(openAppSettings), ",")
        app.addItem(.separator())
        item(app, label("隐藏 Axis", "Hide Axis"), #selector(hideAllWindows), "h")
        app.addItem(.separator())
        app.addItem(withTitle: label("退出 Axis", "Quit Axis"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")

        let menu = submenu(label("看板", "Board"), bar)
        item(menu, label("新建看板窗口…", "New Board Window…"), #selector(newWindow), "n")
        item(menu, label("关闭当前窗口", "Close Current Window"), #selector(closeCurrentWindow), "w")
        menu.addItem(.separator())
        item(menu, label("选择 Markdown 文件…", "Choose Markdown File…"), #selector(choose), "o")
        item(menu, label("选择归档目录…", "Choose Archive Folder…"), #selector(chooseArchiveDir))
        item(menu, label("编辑当前 Markdown…", "Open Markdown in TextEdit…"), #selector(openEditor), "e")
        item(menu, label("复制 AI 生成提示词", "Copy AI Prompt"), #selector(copyAgentPrompt))
        item(menu, label("打开格式语法说明 (AXIS-FORMAT.md)", "Open Syntax Guide (AXIS-FORMAT.md)"), #selector(openAgentGuide))
        item(menu, label("数据位置与使用引导…", "File Locations & Setup Guide…"), #selector(showOnboardingMenu))
        menu.addItem(.separator())
        item(menu, label("显示 / 隐藏全部", "Show / Hide All"), #selector(toggle))
        let keyMenuItem = menu.addItem(withTitle: label("显示 / 隐藏快捷键", "Show / Hide Shortcut"), action: nil, keyEquivalent: "")
        keyMenuItem.submenu = buildHotKeySubmenu()
        item(menu, label("仅在菜单栏显示（隐藏 Dock 图标）", "Menu Bar Only (Hide Dock Icon)"), #selector(dockMenu(_:)))
        item(menu, label("每天仅首次启动时自动展示", "Show on First Launch Each Day"), #selector(dailyMenu(_:)))
        item(menu, label("登录时启动", "Launch at Login"), #selector(loginMenu(_:)))

        let themeMenuItem = bar.addItem(withTitle: label("主题", "Theme"), action: nil, keyEquivalent: "")
        themeMenuItem.submenu = buildThemeSubmenu()

        let winMenuItem = bar.addItem(withTitle: label("窗口", "Window"), action: nil, keyEquivalent: "")
        winMenuItem.submenu = buildWindowsSubmenu()

        let edit = submenu(label("编辑", "Edit"), bar)
        for (t, s, k) in [(label("撤销", "Undo"), "undo:", "z"), (label("剪切", "Cut"), "cut:", "x"), (label("复制", "Copy"), "copy:", "c"), (label("粘贴", "Paste"), "paste:", "v"), (label("全选", "Select All"), "selectAll:", "a")] {
            edit.addItem(withTitle: t, action: Selector(s), keyEquivalent: k)
        }

        styleAll()
        NSApp.mainMenu = bar
    }

    @objc func openAgentGuide() {
        guard let url = Bundle.main.resourceURL?.appendingPathComponent("AXIS-FORMAT.md"),
              FileManager.default.fileExists(atPath: url.path) else {
            alert(label("未找到内置的 AXIS-FORMAT.md 文件。", "Bundled AXIS-FORMAT.md not found."))
            return
        }
        NSWorkspace.shared.open(url)
    }

    func copyPrompt(for url: URL, notify target: BoardWindowController?) {
        let prompt = """
        请基于我们刚才聊的内容，帮我整理一份适合挂在 macOS 桌面窄浮窗（Axis）里随时扫一眼的精简 Markdown 看板。

        排版与篇幅建议：
        - 极度精炼、直奔重点，不写长段落，一眼能扫完；
        - 按内容需要自由选用以下语法即可，不必全部用上：
          - `# 小标题`：渲染为主题色眉标（如 `# 长期主轴` / `# 今日金句`）
          - `> 核心一句话`：渲染为醒目大号主字
          - `## **重点卡片**`：加粗二级标题会渲染为高亮实体主卡（推荐把待办清单放这里，支持 `### 分类` + `- [ ] 单行任务`）
          - `- 列表项`：简洁要点（支持 `#标签`）
          - `- 键：值`：连续 2 条以上渲染为左右属性表
          - `- 阶段目标 [2/4]` 或 `[65%]`：自动渲染为细进度条
          - ```t-chart``` 代码块：3 行 `广度 / 深度 / 突破口` 渲染为 T 型能力图
          - ```mermaid``` 代码块：`flowchart LR` 渲染为闭环/流程图
          - `<details><summary>标题</summary>...</details>`：把低频参考信息折叠收纳

        （如果你是本地 AI Agent，可直接读写我的看板文件：\(url.path) ，请保留原有 YAML Frontmatter；如果是网页端对话，直接输出干净的 Markdown 代码块方便我保存即可。）
        """
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(prompt, forType: .string)
        target?.send("toast", label("已复制 AI 生成提示词，直接粘贴给 ChatGPT / Gemini / 本地 Agent 即可。", "Copied AI prompt for ChatGPT, Gemini, or local agents."))
    }

    @objc func copyAgentPrompt() {
        guard let target = currentWindow else { return }
        copyPrompt(for: target.store.url, notify: target)
    }

    @objc func aboutAxis() {
        let v = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "2.0.0"
        alert(label("主轴 · Axis v\(v)\n\n本地 Markdown 浮窗看板，无云端账号，兼容 Obsidian。\nhttps://github.com/huasan-labs/Axis", "Axis v\(v)\n\nLocal Markdown floating dashboard for macOS.\nhttps://github.com/huasan-labs/Axis"))
    }

    @objc func openAppSettings() { currentWindow?.openAppSettings() }
    @objc func keyMenu(_ i: NSMenuItem) { registerKey(i.tag) }
    @objc func customKeyMenu(_ i: NSMenuItem) { currentWindow?.openShortcutRecorder() }

    @objc func dockMenu(_ i: NSMenuItem) {
        prefs.set(!hideDock, forKey: "hideDock")
        applyDockPolicy()
        if let active = currentWindow { active.show(activate: true) }
        refreshAll(force: true)
    }

    @objc func choose() { currentWindow?.chooseFile() }
    @objc func chooseArchiveDir() { currentWindow?.chooseArchiveDir() }
    @objc func openEditor() { currentWindow?.openEditor() }
    @objc func showOnboardingMenu() { currentWindow?.showOnboarding() }

    @objc func selectThemeMenu(_ i: NSMenuItem) {
        guard builtinThemes.indices.contains(i.tag) else { return }
        currentWindow?.setTheme(builtinThemes[i.tag].id)
    }

    @objc func selectCustomThemeMenu(_ i: NSMenuItem) {
        guard customThemePayload() != nil else { return }
        currentWindow?.setTheme("custom")
    }

    @objc func importTheme() {
        performImportTheme(for: currentWindow)
    }

    func performImportTheme(for target: BoardWindowController?) {
        let picker = NSOpenPanel()
        picker.allowedContentTypes = [.json]
        guard picker.runModal() == .OK, let url = picker.url else { return }
        do {
            let data = try Data(contentsOf: url)
            guard let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let rawTokens = obj["tokens"] as? [String: String] else {
                alert(label("主题 JSON 格式无效：需要包含 tokens 对象。", "Invalid theme JSON: expected a 'tokens' object."))
                return
            }
            let safeTokens = rawTokens.filter { $0.key.hasPrefix("--") && !$0.value.isEmpty }
            guard !safeTokens.isEmpty else {
                alert(label("未找到有效的 CSS 变量（需以 -- 开头）。", "No valid CSS variables (starting with --) found."))
                return
            }
            let name = (obj["name"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
            let mode = (obj["mode"] as? String) == "light" ? "light" : "dark"
            let clean: [String: Any] = ["name": (name?.isEmpty == false ? name! : url.deletingPathExtension().lastPathComponent), "mode": mode, "tokens": safeTokens]
            let encoded = try JSONSerialization.data(withJSONObject: clean)
            prefs.set(encoded, forKey: "customThemeJSON")
            target?.setTheme("custom")
            menus()
            refreshAll(force: true)
        } catch { alert(error.localizedDescription) }
    }

    @objc func dailyMenu(_ i: NSMenuItem) {
        prefs.set(!prefs.bool(forKey: "onceDaily"), forKey: "onceDaily")
        refreshAll(force: true)
    }

    @objc func loginMenu(_ i: NSMenuItem) {
        do {
            switch SMAppService.mainApp.status {
            case .enabled: try SMAppService.mainApp.unregister()
            case .requiresApproval: SMAppService.openSystemSettingsLoginItems()
            default: try SMAppService.mainApp.register()
            }
        } catch { alert(error.localizedDescription) }
        refreshAll(force: true)
    }

    @objc func validateMenuItem(_ i: NSMenuItem) -> Bool {
        switch i.action {
        case #selector(keyMenu(_:)): i.state = hotKey != nil && prefs.integer(forKey: "hotKey") == i.tag ? .on : .off
        case #selector(customKeyMenu(_:)): i.state = hotKey != nil && prefs.integer(forKey: "hotKey") == -1 ? .on : .off
        case #selector(dockMenu(_:)): i.state = hideDock ? .on : .off
        case #selector(selectThemeMenu(_:)): i.state = builtinThemes.indices.contains(i.tag) && currentThemeId == builtinThemes[i.tag].id ? .on : .off
        case #selector(selectCustomThemeMenu(_:)): i.state = currentThemeId == "custom" ? .on : .off
        case #selector(dailyMenu(_:)): i.state = prefs.bool(forKey: "onceDaily") ? .on : .off
        case #selector(loginMenu(_:)): i.state = SMAppService.mainApp.status == .enabled ? .on : .off
        case #selector(toggleSpecificWindow(_:)):
            if let id = i.representedObject as? String, let w = windows.first(where: { $0.id == id }) {
                i.state = w.isVisible ? .on : .off
            }
        default: break
        }
        return true
    }

    // MARK: - BoardWindowHost

    func boardWindowDidBecomeKey(_ controller: BoardWindowController) {
        activeWindow = controller
    }

    func boardWindowDidChangeState(_ controller: BoardWindowController) {
        saveSession()
        menus()
    }

    func boardWindowDidChangeVisibility(_ controller: BoardWindowController) {
        menus()
    }

    func boardWindowRequestsClose(_ controller: BoardWindowController) {
        if windows.count <= 1 {
            controller.hide(markHidden: true)
            return
        }
        controller.teardown()
        windows.removeAll { $0.id == controller.id }
        lastVisibleIDs.removeAll { $0 == controller.id }
        if activeWindow?.id == controller.id {
            activeWindow = windows.first(where: \.isVisible) ?? windows.first
        }
        saveSession()
        menus()
        refreshAll(force: true)
    }

    func boardWindowRequestsNewWindow(from controller: BoardWindowController) {
        activeWindow = controller
        newWindow()
    }

    func boardWindow(_ controller: BoardWindowController, canSwitchTo url: URL) -> Bool {
        let normalized = WindowSession.normalizePath(url.path)
        if let existing = windows.first(where: { $0.id != controller.id && WindowSession.normalizePath($0.store.url.path) == normalized }) {
            existing.show(activate: true)
            activeWindow = existing
            existing.send("toast", label("该看板已在另一个窗口中打开。", "This board is already open in another window."))
            return false
        }
        return true
    }

    func boardWindow(_ controller: BoardWindowController, setLanguage lang: String) {
        prefs.set(lang, forKey: "uiLanguage")
        menus()
        for w in windows { w.send("setLanguage", lang) }
        refreshAll(force: true)
    }

    func boardWindowRequestsImportTheme(_ controller: BoardWindowController) {
        performImportTheme(for: controller)
    }

    func boardWindow(_ controller: BoardWindowController, setCustomHotKey code: UInt32, modifiers: UInt32, label: String) {
        registerCustomKey(code: code, modifiers: modifiers, labelText: label)
    }

    func boardWindowRequestsToggleHideDock(_ controller: BoardWindowController) {
        dockMenu(NSMenuItem())
    }

    func boardWindowRequestsToggleOnceDaily(_ controller: BoardWindowController) {
        dailyMenu(NSMenuItem())
    }

    func boardWindowRequestsToggleLaunchAtLogin(_ controller: BoardWindowController) {
        loginMenu(NSMenuItem())
    }

    func boardWindowRequestsOpenAgentGuide(_ controller: BoardWindowController) {
        openAgentGuide()
    }

    func boardWindow(_ controller: BoardWindowController, copyAgentPromptFor url: URL) {
        copyPrompt(for: url, notify: controller)
    }
}

let app = NSApplication.shared
app.setActivationPolicy(UserDefaults.standard.bool(forKey: "hideDock") ? .accessory : .regular)
private let dashboard = Dashboard()
app.delegate = dashboard
app.run()
