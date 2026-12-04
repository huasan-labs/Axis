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
