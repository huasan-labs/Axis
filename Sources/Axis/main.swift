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

private final class Dashboard: NSObject, NSApplicationDelegate, NSWindowDelegate, WKScriptMessageHandler, WKNavigationDelegate {
    var panel: NSPanel!
    var web: WKWebView!
    var store: Store!
    var scopedURL: URL?
    var scopedArchiveURL: URL?
    var timer: Timer?
    var hotKey: EventHotKeyRef?
    var statusItem: NSStatusItem?
    var last = "", lastError = "", day = ""
    var ready = false
    struct FileStamp: Equatable {
        let inode: UInt64
        let size: UInt64
        let modified: Date
        init(_ url: URL) throws {
            let a = try FileManager.default.attributesOfItem(atPath:url.path)
            inode = (a[.systemFileNumber] as? NSNumber)?.uint64Value ?? 0
            size = (a[.size] as? NSNumber)?.uint64Value ?? 0
            modified = a[.modificationDate] as? Date ?? .distantPast
        }
    }
    var previousStamp: FileStamp?
    var pinned: Bool { prefs.bool(forKey:"pinned") }
    var compact: Bool { prefs.bool(forKey:"compact") }
    var hideDock: Bool { prefs.bool(forKey:"hideDock") }
    let clock: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier:"en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd HH:mm"
        return f
    }()
    func applicationDidFinishLaunching(_ n: Notification) {
        prefs.register(defaults:["pinned":true, "hotKey":0, "theme":"system"])
        do {
            if let path = prefs.string(forKey:"boardPath") {
                var selected = URL(fileURLWithPath:path)
                var stale = false
                if let bookmark = prefs.data(forKey:"boardBookmark"),
                   let resolved = try? URL(resolvingBookmarkData:bookmark,options:[.withoutUI],relativeTo:nil,bookmarkDataIsStale:&stale) {
                    selected = resolved
                    if resolved.startAccessingSecurityScopedResource() { scopedURL = resolved }
                    if stale { saveSelection(resolved) }
                }
                store = Store(selected)
            }
            else {
                let dir = try FileManager.default.url(for:.applicationSupportDirectory,in:.userDomainMask,appropriateFor:nil,create:true).appendingPathComponent("Axis")
                try FileManager.default.createDirectory(at:dir,withIntermediateDirectories:true)
                let file = dir.appendingPathComponent("Board.md")
                if !FileManager.default.fileExists(atPath:file.path) {
                    try FileManager.default.copyItem(at:Bundle.main.resourceURL!.appendingPathComponent("Example.md"),to:file)
                }
                let guideDest = dir.appendingPathComponent("AXIS-FORMAT.md")
                if !FileManager.default.fileExists(atPath:guideDest.path),
                   let guideSrc = Bundle.main.resourceURL?.appendingPathComponent("AXIS-FORMAT.md"),
                   FileManager.default.fileExists(atPath:guideSrc.path) {
                    try? FileManager.default.copyItem(at:guideSrc,to:guideDest)
                }
                store = Store(file)
            }
        } catch { NSAlert(error:error).runModal(); NSApp.terminate(nil); return }
        let config = WKWebViewConfiguration()
        config.userContentController.add(self,name:"axis")
        web = WKWebView(frame:.zero,configuration:config)
        web.navigationDelegate = self
        panel = NSPanel(contentRect:NSRect(x:0,y:0,width:420,height:compact ? 420 : 720),styleMask:[.titled,.closable,.resizable,.miniaturizable,.fullSizeContentView],backing:.buffered,defer:false)
        panel.isReleasedWhenClosed = false
        panel.title = label("主轴 · Axis","Axis")
        panel.titlebarAppearsTransparent = true
        panel.titleVisibility = .hidden
        panel.isMovableByWindowBackground = true
        panel.minSize = NSSize(width:350,height:280)
        panel.center()
        PanelLayout.restore(panel, compact: compact)
        panel.delegate = self
        panel.hidesOnDeactivate = false
        panel.collectionBehavior = [.canJoinAllSpaces,.fullScreenAuxiliary,.canJoinAllApplications]
        panel.contentView = web
        style()
        applyDockPolicy()
        menus()
        let url = Bundle.main.resourceURL!.appendingPathComponent("Web/index.html")
        web.loadFileURL(url,allowingReadAccessTo:url.deletingLastPathComponent())
        InstallEventHandler(GetApplicationEventTarget(), { _, _, context in
            guard let context else { return OSStatus(eventNotHandledErr) }
            Unmanaged<Dashboard>.fromOpaque(context).takeUnretainedValue().toggle()
            return noErr
        }, 1, [EventTypeSpec(eventClass: OSType(kEventClassKeyboard),eventKind:UInt32(kEventHotKeyPressed))], Unmanaged.passUnretained(self).toOpaque(),nil)
        restoreHotKey()
        if hotKey == nil || !prefs.bool(forKey:"onceDaily") || prefs.string(forKey:"lastShown") != today { show() }
        timer = Timer.scheduledTimer(withTimeInterval:0.8,repeats:true) { [weak self] _ in self?.refresh() }
        timer?.tolerance = 0.2
    }
    var today: String { String(clock.string(from:Date()).prefix(10)) }
    func persistPanelFrame() {
        guard panel != nil else { return }
        panel.saveFrame(usingName: PanelLayout.frameName)
        prefs.set(NSStringFromSize(panel.frame.size), forKey: compact ? "miniPanelSize" : "fullPanelSize")
    }
    func windowDidBecomeKey(_ notification: Notification) {
        if !hideDock { NSApp.activate(ignoringOtherApps: true) }
    }
    func windowDidResize(_ notification: Notification) { persistPanelFrame() }
    func windowDidMove(_ notification: Notification) { persistPanelFrame() }
    func show() {
        NSApp.activate(ignoringOtherApps:true)
        panel.deminiaturize(nil)
        panel.makeKeyAndOrderFront(nil)
        prefs.set(today,forKey:"lastShown")
    }
    @objc func hidePanel() {
        persistPanelFrame()
        panel.orderOut(nil)
    }
    @objc func toggle() { if panel.isVisible && !panel.isMiniaturized { hidePanel() } else { show() } }
    func applicationShouldHandleReopen(_ sender:NSApplication,hasVisibleWindows:Bool)->Bool { show(); return false }
    var activeThemeId: String {
        if let stored = prefs.string(forKey: "themeId") {
            if stored == "custom", customThemePayload() != nil { return "custom" }
            if builtinThemes.contains(where: { $0.id == stored }) { return stored }
        }
        let legacy = prefs.string(forKey: "theme") ?? "system"
        if legacy == "light" { return "warm-paper" }
        if legacy == "dark" { return "signal-amber" }
        let darkNow = NSApp.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        return darkNow ? "signal-amber" : "warm-paper"
    }
    func customThemePayload() -> [String: Any]? {
        guard let data = prefs.data(forKey: "customThemeJSON"),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let tokens = obj["tokens"] as? [String: String], !tokens.isEmpty else { return nil }
        return obj
    }
    var activeThemeIsDark: Bool {
        let id = activeThemeId
        if id == "custom", let obj = customThemePayload() {
            return (obj["mode"] as? String) != "light"
        }
        return builtinThemes.first(where: { $0.id == id })?.dark ?? false
    }
    func style() {
        panel.level = pinned ? .floating : .normal
        panel.appearance = NSAppearance(named: activeThemeIsDark ? .darkAqua : .aqua)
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
        add(label("显示 / 隐藏看板", "Show / Hide Board"), #selector(toggle))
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
        guard hotKey != nil else { return label("未注册快捷键","Shortcut unavailable") }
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
        refresh(force: true)
    }
    func registerKey(_ index:Int) {
        guard combos.indices.contains(index) else { registerKey(0); return }
        let combo = combos[index]
        var next: EventHotKeyRef?
        if hotKey != nil && prefs.integer(forKey:"hotKey") == index { return }
        let status = RegisterEventHotKey(combo.1,combo.2,EventHotKeyID(signature:0x41584953,id:1),GetApplicationEventTarget(),UInt32(kEventHotKeyExclusive),&next)
        guard status == noErr else { alert(label("快捷键注册失败（\(status)）。请在「看板 → 全局快捷键」中选择其他组合。", "Shortcut registration failed (\(status)). Choose another under Board → Global Shortcut.")); return }
        if let old = hotKey { UnregisterEventHotKey(old) }
        hotKey = next
        prefs.set(index,forKey:"hotKey")
        menus()
        refresh(force:true)
    }
    var english: Bool { prefs.string(forKey: "uiLanguage") == "en" }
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
    func alert(_ message:String) { let a = NSAlert(); a.messageText = message; a.runModal() }
    func buildHotKeySubmenu() -> NSMenu {
        let keys = NSMenu(title: label("全局快捷键", "Global Shortcut"))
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
        for group in 0...1 {
            if group > 0 { themeBar.addItem(.separator()) }
            for (i, spec) in builtinThemes.enumerated() where spec.group == group {
                let item = themeBar.addItem(withTitle: spec.name, action: #selector(selectThemeMenu(_:)), keyEquivalent: "")
                item.target = self; item.tag = i
                item.state = (activeThemeId == spec.id) ? .on : .off
            }
        }
        themeBar.addItem(.separator())
        if let custom = customThemePayload() {
            let customName = (custom["name"] as? String).flatMap { $0.isEmpty ? nil : $0 } ?? label("自定义主题","Custom Theme")
            let item = themeBar.addItem(withTitle: customName, action: #selector(selectCustomThemeMenu(_:)), keyEquivalent: "")
            item.target = self
            item.state = (activeThemeId == "custom") ? .on : .off
        }
        let imp = themeBar.addItem(withTitle: label("导入主题…","Import Theme…"), action: #selector(importTheme), keyEquivalent: "")
        imp.target = self
        return themeBar
    }
    func menus() {
        let bar = NSMenu()
        func submenu(_ title:String, _ parent:NSMenu)->NSMenu {
            let i = parent.addItem(withTitle:title,action:nil,keyEquivalent:"")
            let m = NSMenu(title:title); i.submenu = m; return m
        }
        func item(_ menu:NSMenu,_ label:String,_ action:Selector,_ key:String = "",_ tag:Int = 0) {
            let i = menu.addItem(withTitle:label,action:action,keyEquivalent:key); i.target = self; i.tag = tag
        }
        let app = submenu("Axis",bar)
        item(app,label("关于 Axis","About Axis"),#selector(aboutAxis))
        app.addItem(.separator())
        item(app,label("设置…","Settings…"),#selector(openAppSettings),",")
        app.addItem(.separator())
        item(app,label("隐藏 Axis","Hide Axis"),#selector(hidePanel),"h")
        app.addItem(.separator())
        app.addItem(withTitle:label("退出 Axis","Quit Axis"),action:#selector(NSApplication.terminate(_:)),keyEquivalent:"q")
        let menu = submenu(label("看板","Board"),bar)
        item(menu,label("选择 Markdown 文件…","Choose Markdown File…"),#selector(choose),"o")
        item(menu,label("选择归档目录…","Choose Archive Folder…"),#selector(chooseArchiveDir))
        item(menu,label("编辑当前 Markdown…","Open Markdown in TextEdit…"),#selector(openEditor),"e")
        item(menu,label("复制 AI 生成提示词","Copy AI Prompt"),#selector(copyAgentPrompt))
        item(menu,label("打开格式语法说明 (AXIS-FORMAT.md)","Open Syntax Guide (AXIS-FORMAT.md)"),#selector(openAgentGuide))
        item(menu,label("数据位置与使用引导…","File Locations & Setup Guide…"),#selector(showOnboardingMenu))
        item(menu,label("显示 / 隐藏","Show / Hide"),#selector(toggle))
        let keyMenuItem = menu.addItem(withTitle: label("显示 / 隐藏快捷键","Show / Hide Shortcut"), action: nil, keyEquivalent: "")
        keyMenuItem.submenu = buildHotKeySubmenu()
        item(menu,label("仅在菜单栏显示（隐藏 Dock 图标）","Menu Bar Only (Hide Dock Icon)"),#selector(dockMenu(_:)))
        item(menu,label("每天仅首次启动时自动展示","Show on First Launch Each Day"),#selector(dailyMenu(_:)))
        item(menu,label("登录时启动","Launch at Login"),#selector(loginMenu(_:)))
        let themeMenuItem = bar.addItem(withTitle: label("主题","Theme"), action: nil, keyEquivalent: "")
        themeMenuItem.submenu = buildThemeSubmenu()
        let edit = submenu(label("编辑","Edit"),bar)
        for (t,s,k) in [(label("撤销","Undo"),"undo:","z"),(label("剪切","Cut"),"cut:","x"),(label("复制","Copy"),"copy:","c"),(label("粘贴","Paste"),"paste:","v"),(label("全选","Select All"),"selectAll:","a")] {
            edit.addItem(withTitle:t,action:Selector(s),keyEquivalent:k)
        }
        panel.title = label("主轴 · Axis", "Axis")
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
    @objc func copyAgentPrompt() {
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

        （如果你是本地 AI Agent，可直接读写我的看板文件：\(store.url.path) ，请保留原有 YAML Frontmatter；如果是网页端对话，直接输出干净的 Markdown 代码块方便我保存即可。）
        """
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(prompt, forType: .string)
        send("toast", label("已复制 AI 生成提示词，直接粘贴给 ChatGPT / Gemini / 本地 Agent 即可。", "Copied AI prompt for ChatGPT, Gemini, or local agents."))
    }
    @objc func aboutAxis() {
        let v = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0.1.0"
        alert(label("主轴 · Axis v\(v)\n\n本地 Markdown 浮窗看板，无云端账号，兼容 Obsidian。\nhttps://github.com/huasan-labs/Axis", "Axis v\(v)\n\nLocal Markdown floating dashboard for macOS.\nhttps://github.com/huasan-labs/Axis"))
    }
    @objc func openAppSettings() {
        show()
        send("openAppSettings", [
            "sourcePath": store.url.path,
            "archivePath": archiveURL.path,
            "key": activeHotKeyLabel,
            "hideDock": hideDock,
            "onceDaily": prefs.bool(forKey: "onceDaily"),
            "launchAtLogin": SMAppService.mainApp.status == .enabled
        ])
    }
    @objc func keyMenu(_ i:NSMenuItem) { registerKey(i.tag) }
    @objc func customKeyMenu(_ i:NSMenuItem) { show(); send("openShortcutRecorder", activeHotKeyLabel) }
    @objc func dockMenu(_ i:NSMenuItem) {
        prefs.set(!hideDock, forKey: "hideDock")
        applyDockPolicy()
        show()
    }
    var archiveURL: URL {
        if let path = prefs.string(forKey: "archivePath"), !path.isEmpty {
            if let existing = scopedArchiveURL, existing.path == path { return existing }
            var selected = URL(fileURLWithPath: path, isDirectory: true)
            var stale = false
            if let bookmark = prefs.data(forKey: "archiveBookmark"),
               let resolved = try? URL(resolvingBookmarkData: bookmark, options: [.withoutUI], relativeTo: nil, bookmarkDataIsStale: &stale) {
                selected = resolved
                if resolved.startAccessingSecurityScopedResource() { scopedArchiveURL = resolved }
            }
            return selected
        }
        return store.url.deletingLastPathComponent().appendingPathComponent("Archive", isDirectory: true)
    }
    @objc func chooseArchiveDir() {
        let picker = NSOpenPanel()
        picker.canChooseFiles = false
        picker.canChooseDirectories = true
        picker.canCreateDirectories = true
        picker.directoryURL = archiveURL.deletingLastPathComponent()
        guard picker.runModal() == .OK, let url = picker.url else { return }
        let hasAccess = url.startAccessingSecurityScopedResource()
        scopedArchiveURL?.stopAccessingSecurityScopedResource()
        scopedArchiveURL = hasAccess ? url : nil
        prefs.set(url.path, forKey: "archivePath")
        prefs.set(try? url.bookmarkData(options: [], includingResourceValuesForKeys: nil, relativeTo: nil), forKey: "archiveBookmark")
        refresh(force: true)
    }
    @objc func showOnboardingMenu() { show(); send("openOnboarding", ["sourcePath": store.url.path, "archivePath": archiveURL.path]) }
    @objc func selectThemeMenu(_ i:NSMenuItem) {
        guard builtinThemes.indices.contains(i.tag) else { return }
        prefs.set(builtinThemes[i.tag].id, forKey: "themeId")
        style(); refresh(force: true)
    }
    @objc func selectCustomThemeMenu(_ i:NSMenuItem) {
        guard customThemePayload() != nil else { return }
        prefs.set("custom", forKey: "themeId")
        style(); refresh(force: true)
    }
    @objc func importTheme() {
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
            prefs.set("custom", forKey: "themeId")
            style(); menus(); refresh(force: true)
        } catch { alert(error.localizedDescription) }
    }
    @objc func dailyMenu(_ i:NSMenuItem) { prefs.set(!prefs.bool(forKey:"onceDaily"),forKey:"onceDaily") }
    @objc func loginMenu(_ i:NSMenuItem) {
        do {
            switch SMAppService.mainApp.status {
            case .enabled: try SMAppService.mainApp.unregister()
            case .requiresApproval: SMAppService.openSystemSettingsLoginItems()
            default: try SMAppService.mainApp.register()
            }
        } catch { alert(error.localizedDescription) }
    }
    @objc func validateMenuItem(_ i:NSMenuItem)->Bool {
        switch i.action {
        case #selector(keyMenu(_:)): i.state = hotKey != nil && prefs.integer(forKey:"hotKey") == i.tag ? .on : .off
        case #selector(customKeyMenu(_:)): i.state = hotKey != nil && prefs.integer(forKey:"hotKey") == -1 ? .on : .off
        case #selector(dockMenu(_:)): i.state = hideDock ? .on : .off
        case #selector(selectThemeMenu(_:)): i.state = builtinThemes.indices.contains(i.tag) && activeThemeId == builtinThemes[i.tag].id ? .on : .off
        case #selector(selectCustomThemeMenu(_:)): i.state = activeThemeId == "custom" ? .on : .off
        case #selector(dailyMenu(_:)): i.state = prefs.bool(forKey:"onceDaily") ? .on : .off
        case #selector(loginMenu(_:)): i.state = SMAppService.mainApp.status == .enabled ? .on : .off
        default: break
        }
        return true
    }
    func saveSelection(_ url: URL) {
        prefs.set(url.path,forKey:"boardPath")
        prefs.set(try? url.bookmarkData(options:[],includingResourceValuesForKeys:nil,relativeTo:nil),forKey:"boardBookmark")
    }
    @objc func choose() {
        let picker = NSOpenPanel()
        picker.allowedContentTypes = ["md","markdown"].compactMap { UTType(filenameExtension:$0) }
        guard picker.runModal() == .OK, let url = picker.url else { return }
        do {
            _ = try Board(Data(contentsOf:url))
            let hasAccess = url.startAccessingSecurityScopedResource()
            scopedURL?.stopAccessingSecurityScopedResource()
            scopedURL = hasAccess ? url : nil
            store = Store(url); saveSelection(url); refresh(force:true)
        } catch { alert(error.localizedDescription) }
    }
    @objc func openEditor() {
        NSWorkspace.shared.open([store.url],withApplicationAt:URL(fileURLWithPath:"/System/Applications/TextEdit.app"),configuration:NSWorkspace.OpenConfiguration()) { _,error in
            if let error { DispatchQueue.main.async { self.alert(error.localizedDescription) } }
        }
    }
    func webView(_ webView:WKWebView,didFinish navigation:WKNavigation!) { ready = true; send("setLanguage", english ? "en" : "zh"); refresh(force:true) }
    func webViewWebContentProcessDidTerminate(_ webView:WKWebView) { ready = false; webView.reload() }
    func send(_ name:String,_ value:Any) {
        web.callAsyncJavaScript("window[name](value)",arguments:["name":name,"value":value],in:nil,in:.page,completionHandler:nil)
    }
    func refresh(force:Bool = false) {
        guard ready else { return }
        do {
            let stamp = try FileStamp(store.url)
            guard force || previousStamp != stamp || day != today || !lastError.isEmpty else { return }
            let data = try Data(contentsOf:store.url)
            let b = try Board(data)
            if b.tasks.contains(where: { $0.checked }) {
                let stamp = clock.string(from:Date())
                try store.update(revision:b.revision) { snapshot in
                    var updated = data
                    while let task = snapshot.tasks.first(where: { $0.checked }) {
                        updated = try snapshot.change("done",line:task.line,text:"",group:"",stamp:stamp)
                        snapshot = try Board(updated)
                    }
                    return updated
                }
                refresh(force:true)
                return
            }
            let cutoff = ArchiveStore.cutoffDate(today: today, keepDays: 7)
            if b.logs.contains(where: { String($0.stamp.prefix(10)) < cutoff }) {
                if let moved = try? ArchiveStore.archiveOlderLogs(store: store, archiveDir: archiveURL, today: today, keepDays: 7), moved > 0 {
                    refresh(force: true)
                    return
                }
            }
            previousStamp = stamp
            last = b.revision; day = today; lastError = ""
            func rows(_ a:[Item]) throws -> Any { try JSONSerialization.jsonObject(with: JSONEncoder().encode(a)) }
            let mergedLogs = ArchiveStore.loadLogs(in: archiveURL) + b.logs
            var state:[String:Any] = ["language":english ? "en" : "zh","categories":b.categories,"sectionFields":Board.sectionFields,"loop":b.loop,"hasLoop":b.hasLoop,"revision":last,"sourceID":store.url.path,"sourcePath":store.url.path,"archivePath":archiveURL.path,"bodyMarkdown":b.bodyMarkdown,"bodyStartLine":b.bodyStartLine,"todoSectionName":b.todoSectionName,"hasTodoSection":b.hasTodoSection,"showOnboarding":!prefs.bool(forKey:"onboarded"),"hideDock":hideDock,"onceDaily":prefs.bool(forKey:"onceDaily"),"launchAtLogin":SMAppService.mainApp.status == .enabled,"fields":b.fields,"directions":b.directions,"tasks":try rows(b.tasks),"logs":try rows(mergedLogs),"pinned":pinned,"compact":compact,"today":day,"file":store.url.lastPathComponent,"key":activeHotKeyLabel,"theme":activeThemeId]
            if let custom = customThemePayload() { state["customTheme"] = custom }
            send("render",state)
        } catch {
            if force || lastError != error.localizedDescription { lastError = error.localizedDescription; send("unavailable",lastError) }
        }
    }
    func userContentController(_ controller:WKUserContentController,didReceive message:WKScriptMessage) {
        guard message.frameInfo.isMainFrame, let p = message.body as? [String:Any],let op = p["op"] as? String else { return }
        switch op {
        case "language":
            guard let lang = p["language"] as? String, ["en","zh"].contains(lang) else { return }
            prefs.set(lang, forKey:"uiLanguage")
            menus()
            send("setLanguage",lang)
        case "pin": prefs.set(!pinned,forKey:"pinned"); style()
        case "compact","full":
            let mini = op == "compact"
            if mini != compact {
                PanelLayout.switchMode(panel, toCompact: mini, defaults: prefs)
                prefs.set(mini, forKey: "compact")
            }
        case "setTheme":
            guard let id = p["theme"] as? String else { return }
            if id == "custom", customThemePayload() != nil {
                prefs.set("custom", forKey: "themeId")
            } else if builtinThemes.contains(where: { $0.id == id }) {
                prefs.set(id, forKey: "themeId")
            } else { return }
            style()
        case "setCustomHotKey":
            guard let code = p["keyCode"] as? Int, let mods = p["modifiers"] as? Int, let lbl = p["label"] as? String, mods != 0, !lbl.isEmpty else { return }
            registerCustomKey(code: UInt32(code), modifiers: UInt32(mods), labelText: lbl)
            return
        case "completeOnboarding":
            prefs.set(true, forKey: "onboarded")
            return
        case "importTheme": importTheme(); return
        case "drag":
            if let event = NSApp.currentEvent { panel.performDrag(with: event) }
            return
        case "copyAgentPrompt": copyAgentPrompt(); return
        case "openAgentGuide": openAgentGuide(); return
        case "hide": hidePanel(); return
        case "toggleHideDock":
            prefs.set(!hideDock, forKey: "hideDock")
            applyDockPolicy()
            show()
        case "toggleOnceDaily":
            prefs.set(!prefs.bool(forKey: "onceDaily"), forKey: "onceDaily")
        case "toggleLaunchAtLogin":
            loginMenu(NSMenuItem())
        case "source": openEditor(); return
        case "choose": choose(); return
        case "chooseArchive": chooseArchiveDir(); return
        default:
            do {
                guard p["sourceID"] as? String == store.url.path else { throw BoardError.stale }
                let stamp = clock.string(from:Date())
                try store.update(revision:p["revision"] as? String ?? "") {
                    if op == "replaceLines" {
                        return try $0.replaceLines(start: p["start"] as? Int ?? -1, end: p["end"] as? Int ?? -1, with: p["text"] as? String ?? "")
                    }
                    if op == "appendBody" {
                        return try $0.appendBody(p["text"] as? String ?? "")
                    }
                    if op == "section" {
                        return try $0.updateSection(p["group"] as? String ?? "", values: p["values"] as? [String:String] ?? [:], items: p["items"] as? [String] ?? [])
                    }
                    if ["addCategory","renameCategory","removeCategory"].contains(op) {
                        return try $0.category(op, from:p["group"] as? String ?? "", to:p["text"] as? String ?? "")
                    }
                    return try $0.change(op,line:p["line"] as? Int ?? -1,text:p["text"] as? String ?? "",group:p["group"] as? String ?? "",stamp:stamp)
                }
                send("saved",op)
            } catch { send("notice",localError(error)) }
        }
        refresh(force:true)
    }
}

let app = NSApplication.shared
app.setActivationPolicy(UserDefaults.standard.bool(forKey: "hideDock") ? .accessory : .regular)
private let dashboard = Dashboard()
app.delegate = dashboard
app.run()
