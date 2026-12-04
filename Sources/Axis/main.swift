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

private final class Dashboard: NSObject, NSApplicationDelegate, WKScriptMessageHandler, WKNavigationDelegate {
    var panel: NSPanel!
    var web: WKWebView!
    var store: Store!
    var scopedURL: URL?
    var timer: Timer?
    var hotKey: EventHotKeyRef?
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
                store = Store(file)
            }
        } catch { NSAlert(error:error).runModal(); NSApp.terminate(nil); return }
        let config = WKWebViewConfiguration()
        config.userContentController.add(self,name:"axis")
        web = WKWebView(frame:.zero,configuration:config)
        web.navigationDelegate = self
        panel = NSPanel(contentRect:NSRect(x:0,y:0,width:460,height:compact ? 430 : 790),styleMask:[.titled,.closable,.resizable,.miniaturizable,.nonactivatingPanel],backing:.buffered,defer:false)
        panel.isReleasedWhenClosed = false
        panel.title = label("主轴 · Axis","Axis")
        panel.minSize = NSSize(width:350,height:280)
        panel.center()
        PanelLayout.restore(panel, compact: compact)
        panel.hidesOnDeactivate = false
        panel.collectionBehavior = [.canJoinAllSpaces,.fullScreenAuxiliary,.canJoinAllApplications]
        panel.contentView = web
        style()
        menus()
        let url = Bundle.main.resourceURL!.appendingPathComponent("Web/index.html")
        web.loadFileURL(url,allowingReadAccessTo:url.deletingLastPathComponent())
        InstallEventHandler(GetApplicationEventTarget(), { _, _, context in
            guard let context else { return OSStatus(eventNotHandledErr) }
            Unmanaged<Dashboard>.fromOpaque(context).takeUnretainedValue().toggle()
            return noErr
        }, 1, [EventTypeSpec(eventClass: OSType(kEventClassKeyboard),eventKind:UInt32(kEventHotKeyPressed))], Unmanaged.passUnretained(self).toOpaque(),nil)
        registerKey(prefs.integer(forKey:"hotKey"))
        if hotKey == nil || !prefs.bool(forKey:"onceDaily") || prefs.string(forKey:"lastShown") != today { show() }
        timer = Timer.scheduledTimer(withTimeInterval:0.8,repeats:true) { [weak self] _ in self?.refresh() }
        timer?.tolerance = 0.2
    }
    var today: String { String(clock.string(from:Date()).prefix(10)) }
    func show() {
        NSApp.activate(ignoringOtherApps:true)
        panel.deminiaturize(nil)
        panel.makeKeyAndOrderFront(nil)
        prefs.set(today,forKey:"lastShown")
    }
    @objc func toggle() { if panel.isVisible && !panel.isMiniaturized { panel.orderOut(nil) } else { show() } }
    func applicationShouldHandleReopen(_ sender:NSApplication,hasVisibleWindows:Bool)->Bool { show(); return false }
    func style() {
        panel.level = pinned ? .floating : .normal
        let theme = prefs.string(forKey:"theme")
        panel.appearance = theme == "system" ? nil : NSAppearance(named:theme == "dark" ? .darkAqua : .aqua)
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
        app.addItem(withTitle:label("退出 Axis","Quit Axis"),action:#selector(NSApplication.terminate(_:)),keyEquivalent:"q")
        let menu = submenu(label("看板","Board"),bar)
        item(menu,label("选择 Markdown 文件…","Choose Markdown File…"),#selector(choose),"o")
        item(menu,label("编辑当前 Markdown…","Open Markdown in TextEdit…"),#selector(openEditor),"e")
        item(menu,label("显示 / 隐藏","Show / Hide"),#selector(toggle))
        let keys = submenu(label("全局快捷键","Global Shortcut"),menu)
        for (i,c) in combos.enumerated() { item(keys,c.0,#selector(keyMenu(_:)),"",i) }
        let themes = submenu(label("外观","Appearance"),menu)
        for (i,t) in [label("跟随系统","System"),label("浅色","Light"),label("深色","Dark")].enumerated() { item(themes,t,#selector(themeMenu(_:)),"",i) }
        item(menu,label("每天仅首次启动时自动展示","Show on First Launch Each Day"),#selector(dailyMenu(_:)))
        item(menu,label("登录时启动","Launch at Login"),#selector(loginMenu(_:)))
        let edit = submenu(label("编辑","Edit"),bar)
        for (t,s,k) in [(label("撤销","Undo"),"undo:","z"),(label("剪切","Cut"),"cut:","x"),(label("复制","Copy"),"copy:","c"),(label("粘贴","Paste"),"paste:","v"),(label("全选","Select All"),"selectAll:","a")] {
            edit.addItem(withTitle:t,action:Selector(s),keyEquivalent:k)
        }
        panel.title = label("主轴 · Axis", "Axis")
        NSApp.mainMenu = bar
    }
    @objc func keyMenu(_ i:NSMenuItem) { registerKey(i.tag) }
    @objc func themeMenu(_ i:NSMenuItem) { prefs.set(["system","light","dark"][i.tag],forKey:"theme"); style(); refresh(force:true) }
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
        case #selector(themeMenu(_:)): i.state = prefs.string(forKey:"theme") == ["system","light","dark"][i.tag] ? .on : .off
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
            previousStamp = stamp
            last = b.revision; day = today; lastError = ""
            func rows(_ a:[Item]) throws -> Any { try JSONSerialization.jsonObject(with: JSONEncoder().encode(a)) }
            let state:[String:Any] = ["language":english ? "en" : "zh","categories":b.categories,"sectionFields":Board.sectionFields,"loop":b.loop,"hasLoop":b.hasLoop,"revision":last,"sourceID":store.url.path,"fields":b.fields,"directions":b.directions,"tasks":try rows(b.tasks),"logs":try rows(b.logs),"pinned":pinned,"compact":compact,"today":day,"file":store.url.lastPathComponent,"key":hotKey == nil ? label("未注册快捷键","Shortcut unavailable") : combos[prefs.integer(forKey:"hotKey")].0,"theme":prefs.string(forKey:"theme") ?? "system"]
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
        case "source": openEditor(); return
        case "choose": choose(); return
        default:
            do {
                guard p["sourceID"] as? String == store.url.path else { throw BoardError.stale }
                let stamp = clock.string(from:Date())
                try store.update(revision:p["revision"] as? String ?? "") {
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
app.setActivationPolicy(.regular)
private let dashboard = Dashboard()
app.delegate = dashboard
app.run()
