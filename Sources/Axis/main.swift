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
        panel.title = "主轴 · Axis"
        panel.minSize = NSSize(width:350,height:280)
        panel.center()
        panel.setFrameAutosaveName(compact ? "AxisMini" : "AxisFull")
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
        guard status == noErr else { alert("快捷键注册失败（\(status)）。请在「看板 → 全局快捷键」中选择其他组合。"); return }
        if let old = hotKey { UnregisterEventHotKey(old) }
        hotKey = next
        prefs.set(index,forKey:"hotKey")
        refresh(force:true)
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
        app.addItem(withTitle:"退出 Axis",action:#selector(NSApplication.terminate(_:)),keyEquivalent:"q")
        let menu = submenu("看板",bar)
        item(menu,"选择 Markdown 文件…",#selector(choose),"o")
        item(menu,"编辑当前 Markdown…",#selector(openEditor),"e")
        item(menu,"显示 / 隐藏",#selector(toggle))
        let keys = submenu("全局快捷键",menu)
        for (i,c) in combos.enumerated() { item(keys,c.0,#selector(keyMenu(_:)),"",i) }
        let themes = submenu("外观",menu)
        for (i,t) in ["跟随系统","浅色","深色"].enumerated() { item(themes,t,#selector(themeMenu(_:)),"",i) }
        item(menu,"每天仅首次启动时自动展示",#selector(dailyMenu(_:)))
        item(menu,"登录时启动",#selector(loginMenu(_:)))
        let edit = submenu("编辑",bar)
        for (t,s,k) in [("撤销","undo:","z"),("剪切","cut:","x"),("复制","copy:","c"),("粘贴","paste:","v"),("全选","selectAll:","a")] {
            edit.addItem(withTitle:t,action:Selector(s),keyEquivalent:k)
        }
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
    func webView(_ webView:WKWebView,didFinish navigation:WKNavigation!) { ready = true; refresh(force:true) }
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
            let state:[String:Any] = ["revision":last,"sourceID":store.url.path,"fields":b.fields,"directions":b.directions,"tasks":try rows(b.tasks),"logs":try rows(b.logs),"pinned":pinned,"compact":compact,"today":day,"file":store.url.lastPathComponent,"key":hotKey == nil ? "未注册快捷键" : combos[prefs.integer(forKey:"hotKey")].0,"theme":prefs.string(forKey:"theme") ?? "system"]
            send("render",state)
        } catch {
            if force || lastError != error.localizedDescription { lastError = error.localizedDescription; send("unavailable",lastError) }
        }
    }
    func userContentController(_ controller:WKUserContentController,didReceive message:WKScriptMessage) {
        guard message.frameInfo.isMainFrame, let p = message.body as? [String:Any],let op = p["op"] as? String else { return }
        switch op {
        case "pin": prefs.set(!pinned,forKey:"pinned"); style()
        case "compact","full":
            let mini = op == "compact"
            if mini != compact {
                panel.saveFrame(usingName:compact ? "AxisMini" : "AxisFull")
                prefs.set(mini,forKey:"compact")
                let name = mini ? "AxisMini" : "AxisFull"
                panel.setFrameAutosaveName(name)
                if !panel.setFrameUsingName(name) {
                    var r = panel.frame; let top = r.maxY; r.size.height = min(panel.screen?.visibleFrame.height ?? 790,mini ? 430 : 790); r.origin.y = top-r.height
                    panel.setFrame(panel.constrainFrameRect(r,to:panel.screen),display:true)
                }
            }
        case "source": openEditor(); return
        case "choose": choose(); return
        default:
            do {
                guard p["sourceID"] as? String == store.url.path else { throw BoardError.stale }
                let stamp = clock.string(from:Date())
                try store.update(revision:p["revision"] as? String ?? "") {
                    try $0.change(op,line:p["line"] as? Int ?? -1,text:p["text"] as? String ?? "",group:p["group"] as? String ?? "",stamp:stamp)
                }
                send("saved",op)
            } catch { send("notice",error.localizedDescription) }
        }
        refresh(force:true)
    }
}

let app = NSApplication.shared
app.setActivationPolicy(.regular)
private let dashboard = Dashboard()
app.delegate = dashboard
app.run()
