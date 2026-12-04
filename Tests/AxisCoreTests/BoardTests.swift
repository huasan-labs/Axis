import XCTest
@testable import AxisCore

final class BoardTests: XCTestCase {
    let board = """
    ---
    tags: [dashboard]
    ---

    ## 中长期方向
    - 大方向
    ## 今日待办
    * [ ] 旧任务
    ### 学习
    - [ ] 读书
    ~~~md
    - [ ] 忽略
    ~~~
    ### 实践
    - [ ] 访谈
    ## 随笔
    自由文本

    """
    func update(_ b: inout Board,_ op:String,_ line:Int = -1,_ text:String = "",_ group:String = "") throws -> String {
        let data = try b.change(op,line:line,text:text,group:group,stamp:"2026-12-04 10:20")
        b = try Board(data)
        return String(decoding:data,as:UTF8.self)
    }
    func testLegacyAndRoundtrip() throws {
        var b = try Board(Data(board.replacingOccurrences(of:"\n",with:"\r\n").utf8))
        XCTAssertEqual(b.directions,["大方向"])
        XCTAssertEqual(b.tasks.map(\.group),["待分类","学习","实践"])
        _ = try update(&b,"add",-1,"新任务","学习")
        _ = try update(&b,"up",b.tasks[2].line)
        XCTAssertEqual(b.tasks[1].text,"新任务")
        _ = try update(&b,"edit",b.tasks[1].line,"改名","实践")
        _ = try update(&b,"done",b.tasks.last!.line)
        XCTAssertEqual(b.logs.first?.text,"改名")
        _ = try update(&b,"undo",b.logs[0].line)
        let result = try update(&b,"delete",b.tasks.last!.line)
        XCTAssertTrue(result.contains("~~~md\r\n- [ ] 忽略\r\n~~~"))
        XCTAssertTrue(result.contains("## 随笔\r\n自由文本"))
        XCTAssertEqual(b.tasks.map(\.text),["旧任务","读书","访谈"])
    }
    func testDuplicateTitlesAndArchiveBeforeTasks() throws {
        var b = try Board(Data("## 完成记录\n## 今日待办\n- [ ] 相同\n- [ ] 相同".utf8))
        _ = try update(&b,"done",b.tasks[1].line)
        _ = try update(&b,"undo",b.logs[0].line)
        XCTAssertEqual(b.tasks.map(\.group),["待分类","待分类"])
        XCTAssertEqual(b.tasks.count,2)
    }
    func testUnsafeEdits() throws {
        for raw in ["## 今日待办\n## 今日待办","~~~\n## 今日待办"] {
            var b = try Board(Data(raw.utf8))
            XCTAssertThrowsError(try update(&b,"add",-1,"任务","实践"))
        }
        var b = try Board(Data(board.utf8))
        XCTAssertThrowsError(try update(&b,"edit",b.tasks[0].line,"两\n行","学习"))
    }
    func testVersionedDiskWrite() throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at:file) }
        try Data(board.utf8).write(to:file)
        let old = try Board(Data(contentsOf:file))
        let store = Store(file)
        try store.update(revision:old.revision) { try $0.change("done",line:old.tasks[0].line,text:"",group:"",stamp:"2026-12-04 10:21") }
        let first = try Data(contentsOf:file)
        XCTAssertEqual(try Board(first).logs.first?.text,"旧任务")
        XCTAssertThrowsError(try store.update(revision:old.revision) { _ in Data() })
        XCTAssertEqual(try Data(contentsOf:file),first)
        try FileManager.default.removeItem(at:file)
        XCTAssertThrowsError(try store.update(revision:old.revision) { _ in Data() })
        XCTAssertFalse(FileManager.default.fileExists(atPath:file.path))
    }
}

extension BoardTests {
    func testMappedFieldsPreserveFrontmatterAndNotes() throws {
        let metadata = "---\ntags: [dashboard]\ndescription: |\n  ## 阶段目标\n  - 进度：勿改\n---\n"
        let original = metadata + "## 阶段目标\n- 阶段目标：旧值\n保留 #项目/课程\n- 进度：0/3\n"
        var b = try Board(Data(original.utf8))
        let result = try b.updateSection("阶段目标",values:["阶段目标":"新值","进度":"1/3"],items:[])
        XCTAssertEqual(String(decoding:result,as:UTF8.self),original.replacingOccurrences(of:"旧值",with:"新值").replacingOccurrences(of:"0/3",with:"1/3"))
        let list = try b.updateSection("每日闭环",values:[:],items:["写作","用户反馈"])
        XCTAssertEqual(try Board(list).loop,["写作","用户反馈"])
        XCTAssertThrowsError(try b.updateSection("长期主轴",values:["主轴标题":"a\nb"],items:[]))
    }

    func testCustomCategoriesSurviveHistoryAndUndo() throws {
        var b = try Board(Data("## 今日待办\n- [ ] 遗留\n".utf8))
        XCTAssertEqual(b.categories,["learn","build","publish"])
        b = try Board(b.category("addCategory",from:"",to:"访谈"))
        _ = try update(&b,"edit",b.tasks[0].line,"原文 #项目/课程","访谈")
        _ = try update(&b,"done",b.tasks[0].line)
        b = try Board(b.category("renameCategory",from:"访谈",to:"Research"))
        XCTAssertEqual(b.logs.first?.group,"Research")
        XCTAssertThrowsError(try b.category("removeCategory",from:"Research",to:""))
        _ = try update(&b,"undo",b.logs[0].line)
        XCTAssertEqual(b.tasks.first?.text,"原文 #项目/课程")
        XCTAssertEqual(b.tasks.first?.group,"Research")
        XCTAssertThrowsError(try b.category("renameCategory",from:"Research",to:"build"))
        b = try Board(b.category("removeCategory",from:"build",to:""))
        XCTAssertEqual(b.categories,["learn","publish","Research"])
    }

    func testEditArchivedRowPreservesTimeAndUndo() throws {
        var b = try Board(Data("## 完成记录\n- [x] 2026-12-04 08:20 · learn · 原任务\n".utf8))
        _ = try update(&b, "editLog", b.logs[0].line, "已更新 #读书", "build")
        XCTAssertEqual(b.logs[0].stamp, "2026-12-04 08:20")
        XCTAssertEqual(b.logs[0].text, "已更新 #读书")
        _ = try update(&b, "undo", b.logs[0].line)
        XCTAssertEqual(b.tasks[0].group, "build")
    }

    func testDiagramEditsSharedFocusInOwningSection() throws {
        let values = ["知识广度":"跨学科", "纵向能力":"写作", "当前重点补齐的能力":"访谈"]
        for row in ["", "- 当前重点补齐的能力：旧值\n"] {
            let original = "## T 型能力图\n- 知识广度：跨学科\n- 纵向能力：写作\n## 六个维度\n" + row
            var board = try Board(Data(original.utf8))
            let data = try board.updateSection("T 型能力图", values: values, items: [])
            XCTAssertEqual(String(decoding:data,as:UTF8.self),original.dropLast(row.count) + "- 当前重点补齐的能力：访谈\n")
            XCTAssertEqual(try Board(data).fields["当前重点补齐的能力"], "访谈")
        }
    }

    func testSectionConflictPreservesExternalEdit() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at:url) }
        let initial = Data("## 长期主轴\n- 主轴标题：学习\n".utf8)
        try initial.write(to:url)
        let old = try Board(initial)
        let external = initial + Data("# 另一段\n".utf8)
        try external.write(to:url)
        XCTAssertThrowsError(try Store(url).update(revision:old.revision) {
            try $0.updateSection("长期主轴",values:["主轴标题":"another"],items:[])
        })
        XCTAssertEqual(try Data(contentsOf:url),external)
    }

    func testMonthlyArchiveMovesOldLogsAndKeepsRecentSevenDays() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        let boardURL = root.appendingPathComponent("Dashboard.md")
        let archiveDir = root.appendingPathComponent("Archive")
        let raw = """
        ## 今日待办
        ### learn
        - [ ] 未完成任务
        ## 完成记录
        - [x] 2026-10-15 09:00 · learn · 十月旧记录
        - [x] 2026-11-27 18:00 · build · 超过七天记录
        - [x] 2026-11-28 08:30 · build · 恰好第七天保留
        - [x] 2026-12-04 10:00 · publish · 今日完成
        """
        try Data(raw.utf8).write(to: boardURL)
        let store = Store(boardURL)
        let moved = try ArchiveStore.archiveOlderLogs(store: store, archiveDir: archiveDir, today: "2026-12-04", keepDays: 7)
        XCTAssertEqual(moved, 2)

        // Main board keeps only recent 7 days (2026-11-28 .. 2026-12-04) and tasks untouched
        let updated = try Board(Data(contentsOf: boardURL))
        XCTAssertEqual(updated.tasks.map(\.text), ["未完成任务"])
        XCTAssertEqual(updated.logs.map(\.text), ["恰好第七天保留", "今日完成"])

        // Monthly archive files created cleanly
        let oct = try String(contentsOf: archiveDir.appendingPathComponent("2026-10.md"), encoding: .utf8)
        let nov = try String(contentsOf: archiveDir.appendingPathComponent("2026-11.md"), encoding: .utf8)
        XCTAssertTrue(oct.contains("- [x] 2026-10-15 09:00 · learn · 十月旧记录"))
        XCTAssertTrue(nov.contains("- [x] 2026-11-27 18:00 · build · 超过七天记录"))

        // Unified archive loader reads both months in chronological order
        let cold = ArchiveStore.loadLogs(in: archiveDir)
        XCTAssertEqual(cold.map(\.text), ["十月旧记录", "超过七天记录"])
        XCTAssertTrue(cold.allSatisfy { $0.line == -1 })

        // Re-running is idempotent
        let second = try ArchiveStore.archiveOlderLogs(store: store, archiveDir: archiveDir, today: "2026-12-04", keepDays: 7)
        XCTAssertEqual(second, 0)
    }

    func testReplaceLinesAndAppendBodyPreserveFrontmatter() throws {
        let initial = """
        ---
        tags:
          - axis/board
        ---

        # 自由主轴

        > 慢就是顺，顺就是快。
        """
        var board = try Board(Data(initial.utf8))
        XCTAssertEqual(board.bodyStartLine, 4)
        XCTAssertFalse(board.hasTodoSection)
        XCTAssertTrue(board.bodyMarkdown.contains("# 自由主轴"))

        // Replace H1 line cleanly
        let updated = try board.replaceLines(start: 5, end: 6, with: "# 新的标题")
        let text = String(data: updated, encoding: .utf8)!
        XCTAssertTrue(text.hasPrefix("---\ntags:\n  - axis/board\n---\n"))
        XCTAssertTrue(text.contains("# 新的标题"))
        XCTAssertFalse(text.contains("# 自由主轴"))

        // Append a new block to body
        var board2 = try Board(updated)
        let appended = try board2.appendBody("## 临时灵感\n- 记录一条金句")
        let text2 = String(data: appended, encoding: .utf8)!
        XCTAssertTrue(text2.contains("## 临时灵感\n- 记录一条金句"))
    }

    func testWindowSessionMigrationAndPersistence() throws {
        let suiteName = "AxisWindowSessionTest.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        defaults.set("/tmp/Legacy.md", forKey: "boardPath")
        defaults.set("/tmp/LegacyArchive", forKey: "archivePath")
        defaults.set(false, forKey: "pinned")
        defaults.set(true, forKey: "compact")
        defaults.set("forest-pine", forKey: "themeId")

        let migrated = WindowSession.load(from: defaults, fallbackPath: "/tmp/Fallback.md")
        XCTAssertEqual(migrated.count, 1)
        XCTAssertEqual(migrated[0].path, "/tmp/Legacy.md")
        XCTAssertEqual(migrated[0].archivePath, "/tmp/LegacyArchive")
        XCTAssertEqual(migrated[0].pinned, false)
        XCTAssertEqual(migrated[0].compact, true)
        XCTAssertEqual(migrated[0].themeId, "forest-pine")
        XCTAssertEqual(migrated[0].frameName, "AxisPanel")
        XCTAssertEqual(migrated[0].fullSizeKey, "fullPanelSize")
        XCTAssertEqual(migrated[0].miniSizeKey, "miniPanelSize")

        let second = WindowRecord(id: "w2", path: "/tmp/Second.md", pinned: true, compact: false, hidden: true, themeId: "warm-paper")
        let duplicate = WindowRecord(id: "w3", path: "/tmp//Second.md", pinned: false, compact: true)
        WindowSession.save([migrated[0], second, duplicate], to: defaults)

        let reloaded = WindowSession.load(from: defaults, fallbackPath: "/tmp/Fallback.md")
        XCTAssertEqual(reloaded.count, 2)
        XCTAssertEqual(reloaded[0].path, "/tmp/Legacy.md")
        XCTAssertEqual(reloaded[0].themeId, "forest-pine")
        XCTAssertEqual(reloaded[1].id, "w2")
        XCTAssertEqual(reloaded[1].themeId, "warm-paper")
        XCTAssertEqual(reloaded[1].frameName, "AxisPanel_w2")
        XCTAssertEqual(reloaded[1].fullSizeKey, "fullPanelSize_w2")
        XCTAssertEqual(reloaded[1].miniSizeKey, "miniPanelSize_w2")
        XCTAssertTrue(reloaded[1].hidden)
    }
}
