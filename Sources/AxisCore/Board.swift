import Foundation
import CryptoKit

public enum BoardError: String, LocalizedError {
    case stale = "文件已变更，请核对最新内容后重试。"
    case format = "Markdown 格式无法安全修改，请检查重复标题、代码围栏或文件编码。"
    case input = "请输入单行内容，并检查所选事项。"
    public var errorDescription: String? { rawValue }
}

public struct Item: Codable {
    public let line: Int
    public let text, group, stamp: String
    public let checked: Bool
}

public struct Board {
    public var fields = [String: String]()
    public var directions = [String]()
    public var tasks = [Item]()
    public var logs = [Item]()
    public let revision: String
    private var lines: [String]
    private let newline: String
    private var headers = [String: Int]()
    private var ends = [String: Int]()
    private var groups = [String: Int]()
    private var groupEnds = [String: Int]()
    private var valid = true
    public static let categories = ["学习", "实践"]

    public init(_ data: Data) throws {
        guard let raw = String(data: data, encoding: .utf8) else { throw BoardError.format }
        revision = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
        newline = raw.contains("\r\n") ? "\r\n" : "\n"
        let normalized = raw.replacingOccurrences(of: "\r\n", with: "\n")
        lines = normalized.components(separatedBy: "\n")
        if normalized.contains("\r") || (newline == "\r\n" && raw.replacingOccurrences(of:"\r\n",with:"").contains("\n")) { valid = false }
        var section = "", group = "待分类", fence = ""
        for (i, line) in lines.enumerated() {
            let s = line.trimmingCharacters(in: .whitespaces)
            if let first = s.first, first == "`" || first == "~" {
                let run = String(s.prefix { $0 == first })
                if run.count >= 3 {
                    if fence.isEmpty { fence = run }
                    else if run.hasPrefix(fence) && s == run { fence = "" }
                    continue
                }
            }
            if !fence.isEmpty { continue }
            if s.hasPrefix("# ") || s.hasPrefix("## ") {
                ends[section] = i
                if section == "今日待办" { groupEnds[group] = i }
                section = s.hasPrefix("## ") ? String(s.dropFirst(3)) : ""
                if ["主轴配置","今日待办","完成记录"].contains(section), headers[section] != nil { valid = false }
                headers[section] = i
                group = "待分类"
            } else if section == "今日待办", s.hasPrefix("### ") {
                groupEnds[group] = i
                group = String(s.dropFirst(4))
                if groups[group] != nil { valid = false }
                groups[group] = i
            } else if section == "主轴配置", s.hasPrefix("- "), let sep = s.firstIndex(of: "：") {
                let key = String(s[s.index(s.startIndex, offsetBy: 2)..<sep])
                fields[key] = String(s[s.index(after: sep)...])
            } else if section == "中长期方向", let bullet = s.first, "-+*".contains(bullet) {
                directions.append(String(s.dropFirst()).trimmingCharacters(in: .whitespaces))
            } else if section == "今日待办", let item = Self.match(#"^\s*[-*+]\s+\[([ xX])\]\s+(.+)$"#, line) {
                tasks.append(Item(line:i,text:item[2],group:group,stamp:"",checked:item[1] != " "))
            } else if section == "完成记录", let item = Self.match(#"^- \[x\] (\d{4}-\d\d-\d\d \d\d:\d\d) · (.*?) · (.+)$"#, line) {
                logs.append(Item(line:i,text:item[3],group:item[2],stamp:item[1],checked:true))
            }
        }
        let end = lines.last == "" ? lines.count - 1 : lines.count
        ends[section] = end
        if section == "今日待办" { groupEnds[group] = end }
        if !fence.isEmpty { valid = false }
    }

    private static func match(_ pattern: String, _ s: String) -> [String]? {
        guard let regex = try? NSRegularExpression(pattern:pattern),
              let m = regex.firstMatch(in:s,range:NSRange(s.startIndex...,in:s)) else { return nil }
        return (0..<m.numberOfRanges).map { (s as NSString).substring(with:m.range(at:$0)) }
    }

    private mutating func insert(_ line: String, in section: String, group: String? = nil) {
        var at = ends[section] ?? (lines.last == "" ? lines.count - 1 : lines.count)
        var chunk = [line]
        if headers[section] == nil { chunk.insert(contentsOf:["","## " + section],at:0) }
        if let g = group {
            if let end = groupEnds[g] { at = end }
            else if g == "待分类", let start = headers[section] { at = start + 1 }
            else if g != "待分类" { chunk.insert("### " + g,at:chunk.count - 1) }
        }
        lines.insert(contentsOf:chunk,at:at)
    }

    public mutating func change(_ op: String, line: Int, text: String, group: String, stamp: String) throws -> Data {
        guard valid else { throw BoardError.format }
        let title = text.trimmingCharacters(in:.whitespacesAndNewlines)
        guard !title.contains(where: { $0.isNewline }) else { throw BoardError.input }
        let t = tasks.first { $0.line == line }
        switch op {
        case "add":
            guard !title.isEmpty, Self.categories.contains(group) else { throw BoardError.input }
            insert("- [ ] " + title,in:"今日待办",group:group)
        case "edit":
            guard let t, !title.isEmpty, group == t.group || Self.categories.contains(group) else { throw BoardError.input }
            if group == t.group { lines[line] = String(lines[line].dropLast(t.text.count)) + title }
            else { insertThenRemove("- [\(t.checked ? "x" : " ")] " + title,section:"今日待办",group:group,line:line) }
        case "delete":
            guard t != nil else { throw BoardError.input }
            lines.remove(at:line)
        case "up", "down":
            guard let t else { throw BoardError.input }
            let siblings = tasks.filter { $0.group == t.group }
            guard let i = siblings.firstIndex(where: { $0.line == line }) else { throw BoardError.input }
            let other = i + (op == "up" ? -1 : 1)
            guard siblings.indices.contains(other) else { throw BoardError.input }
            lines.swapAt(line,siblings[other].line)
        case "done":
            guard let t else { throw BoardError.input }
            insertThenRemove("- [x] " + stamp + " · " + t.group + " · " + t.text,section:"完成记录",group:nil,line:line)
        case "undo":
            guard let l = logs.first(where: { $0.line == line }) else { throw BoardError.input }
            insertThenRemove("- [ ] " + l.text,section:"今日待办",group:l.group,line:line)
        default: throw BoardError.input
        }
        return Data(lines.joined(separator:newline).utf8)
    }

    private mutating func insertThenRemove(_ value: String, section: String, group: String?, line: Int) {
        // Replace with a unique marker so insertion on either side preserves the source index.
        let marker = UUID().uuidString
        lines[line] = marker
        insert(value,in:section,group:group)
        lines.removeAll { $0 == marker }
    }
}

public struct Store {
    public let url: URL
    public init(_ url: URL) { self.url = url.resolvingSymlinksInPath() }
    public func update(revision: String, operation: (inout Board) throws -> Data) throws {
        var coordination: NSError?
        var result: Result<Void, Error> = .failure(BoardError.stale)
        NSFileCoordinator().coordinate(writingItemAt:url,options:.forReplacing,error:&coordination) { path in
            result = Result {
                let handle = try FileHandle(forUpdating:path)
                defer { try? handle.close() }
                guard flock(handle.fileDescriptor,LOCK_EX) == 0 else { throw BoardError.stale }
                defer { flock(handle.fileDescriptor,LOCK_UN) }
                let bytes = try Data(contentsOf:path)
                var board = try Board(bytes)
                guard board.revision == revision else { throw BoardError.stale }
                let output = try operation(&board)
                guard try Data(contentsOf:path) == bytes else { throw BoardError.stale }
                try output.write(to:path,options:.atomic)
            }
        }
        if let coordination { throw coordination }
        try result.get()
    }
}
