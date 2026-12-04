import Foundation
import CryptoKit

public enum BoardError: String, LocalizedError {
    case stale = "文件已变更，请核对最新内容后重试。"
    case format = "Markdown 格式无法安全修改，请检查重复标题、代码围栏或文件编码。"
    case occupiedCategory = "只能删除没有待办、完成记录或备注的分类，且至少需要保留一个分类。"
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
    public private(set) var bodyStartLine = 0
    public var bodyMarkdown: String {
        guard bodyStartLine <= lines.count else { return "" }
        return lines[bodyStartLine...].joined(separator: "\n")
    }
    private static func cleanHeading(_ raw: String) -> String {
        let s = raw.trimmingCharacters(in: .whitespaces)
        if s.hasPrefix("**") && s.hasSuffix("**") && s.count > 4 {
            return String(s.dropFirst(2).dropLast(2)).trimmingCharacters(in: .whitespaces)
        }
        return s
    }
    private static func isBoldHeading(_ raw: String) -> Bool {
        let s = raw.trimmingCharacters(in: .whitespaces)
        return s.hasPrefix("**") && s.hasSuffix("**") && s.count > 4
    }
    public private(set) var todoSectionName = "今日待办"
    public private(set) var todoSectionRawTitle = "今日待办"
    public var hasTodoSection: Bool { headers[todoSectionName] != nil || !tasks.isEmpty }
    private var lines: [String]
    private let newline: String
    private var headers = [String: Int]()
    private var ends = [String: Int]()
    private var groups = [String: Int]()
    private var groupEnds = [String: Int]()
    private var valid = true
    public static let defaults = ["learn", "build", "publish"]
    public static let sectionFields = [
        "长期主轴": ["主轴标题"],
        "T 型能力图": ["知识广度", "纵向能力", "当前重点补齐的能力"],
        "六个维度": ["长期打磨的手艺", "当前重点补齐的能力", "学习方式", "内容生产方式", "反馈机制", "长期事业"],
        "阶段目标": ["阶段目标", "进度"]
    ]
    public var loop = [String]()
    public var categories: [String] {
        groups.isEmpty ? Self.defaults : groups.keys.sorted { groups[$0]! < groups[$1]! }
    }
    public var hasLoop: Bool { headers["每日闭环"] != nil }
    private var fieldLines = [String: Int]()
    private var listLines = [String: [Int]]()
    private var bytes: Data { Data(lines.joined(separator: newline).utf8) }

    public init(_ data: Data) throws {
        guard let raw = String(data: data, encoding: .utf8) else { throw BoardError.format }
        revision = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
        newline = raw.contains("\r\n") ? "\r\n" : "\n"
        let normalized = raw.replacingOccurrences(of: "\r\n", with: "\n")
        lines = normalized.components(separatedBy: "\n")
        if normalized.contains("\r") || (newline == "\r\n" && raw.replacingOccurrences(of:"\r\n",with:"").contains("\n")) { valid = false }
        var section = "", group = "待分类", fence = ""
        var frontmatter = lines.first == "---"
        var frontmatterEnded = false
        for (i, line) in lines.enumerated() {
            if frontmatter {
                if i > 0 && (line == "---" || line == "...") {
                    frontmatter = false
                    frontmatterEnded = true
                    bodyStartLine = i + 1
                }
                continue
            }
            if !frontmatterEnded && i == 0 { bodyStartLine = 0 }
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
                if section == todoSectionName { groupEnds[group] = i }
                let rawH2 = s.hasPrefix("## ") ? String(s.dropFirst(3)) : ""
                section = s.hasPrefix("## ") ? Self.cleanHeading(rawH2) : ""
                if s.hasPrefix("## "), headers["今日待办"] == nil, (Self.isBoldHeading(rawH2) && section != "完成记录") {
                    if tasks.isEmpty && groups.isEmpty && headers[todoSectionName] == nil {
                        todoSectionName = section
                        todoSectionRawTitle = rawH2.trimmingCharacters(in: .whitespaces)
                    }
                }
                if (Self.sectionFields[section] != nil || ["主轴配置","中长期方向","每日闭环","今日待办","完成记录"].contains(section)), headers[section] != nil { valid = false }
                headers[section] = i
                group = "待分类"
            } else if section == todoSectionName || section == "今日待办" || (headers["今日待办"] == nil && ["待办","Todo","Actions","Daily Actions"].contains(section)), s.hasPrefix("### ") {
                if section != todoSectionName && headers["今日待办"] == nil { todoSectionName = section }
                groupEnds[group] = i
                group = String(s.dropFirst(4))
                if groups[group] != nil { valid = false }
                groups[group] = i
            } else if (section == "主轴配置" || Self.sectionFields[section] != nil), s.hasPrefix("- "), let sep = s.firstIndex(of: "：") {
                let key = String(s[s.index(s.startIndex, offsetBy: 2)..<sep])
                if fieldLines[key] != nil { valid = false }
                fieldLines[key] = i
                fields[key] = String(s[s.index(after: sep)...])
            } else if ["中长期方向","每日闭环"].contains(section), s.count >= 2,
                      ["- ", "* ", "+ "].contains(String(s.prefix(2))) {
                let value = String(s.dropFirst(2))
                listLines[section, default: []].append(i)
                if section == "每日闭环" { loop.append(value) } else { directions.append(value) }
            } else if section != "完成记录", let item = Self.match(#"^\s*[-*+]\s+\[([ xX])\]\s+(.+)$"#, line) {
                if !section.isEmpty && headers["今日待办"] == nil { todoSectionName = section }
                tasks.append(Item(line:i,text:item[2],group:group,stamp:"",checked:item[1] != " "))
            } else if section == "完成记录", let item = Self.match(#"^- \[x\] (\d{4}-\d\d-\d\d \d\d:\d\d) · (.*?) · (.+)$"#, line) {
                logs.append(Item(line:i,text:item[3],group:item[2],stamp:item[1],checked:true))
            }
        }
        let end = lines.last == "" ? lines.count - 1 : lines.count
        ends[section] = end
        if section == todoSectionName { groupEnds[group] = end }
        if !fence.isEmpty || frontmatter { valid = false }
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
        if ["add","edit"].contains(op), groups.isEmpty, Self.defaults.contains(group) {
            for key in Self.defaults {
                insert("### " + key, in: todoSectionName)
                self = try Board(bytes)
            }
        }
        switch op {
        case "add":
            guard !title.isEmpty, categories.contains(group) else { throw BoardError.input }
            insert("- [ ] " + title,in:todoSectionName,group:group)
        case "edit":
            guard let t, !title.isEmpty, group == t.group || categories.contains(group) else { throw BoardError.input }
            if group == t.group { lines[line] = String(lines[line].dropLast(t.text.count)) + title }
            else { insertThenRemove("- [\(t.checked ? "x" : " ")] " + title,section:todoSectionName,group:group,line:line) }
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
        case "editLog":
            guard let record = logs.first(where: { $0.line == line }), !title.isEmpty,
                  group == record.group || categories.contains(group) else { throw BoardError.input }
            lines[line] = "- [x] " + record.stamp + " · " + group + " · " + title
        case "undo":
            guard let l = logs.first(where: { $0.line == line }) else { throw BoardError.input }
            insertThenRemove("- [ ] " + l.text,section:todoSectionName,group:l.group,line:line)
        default: throw BoardError.input
        }
        return Data(lines.joined(separator:newline).utf8)
    }

    public mutating func updateSection(_ section: String, values: [String: String], items: [String]) throws -> Data {
        guard valid else { throw BoardError.format }
        if let keys = Self.sectionFields[section] {
            guard Set(keys) == Set(values.keys), values.values.allSatisfy({ !$0.contains(where: \.isNewline) }) else { throw BoardError.input }
            for key in keys {
                let row = "- " + key + "：" + values[key]!
                if let i = fieldLines[key] { lines[i] = row }
                else {
                    let owner = key == "当前重点补齐的能力" ? "六个维度" : section
                    insert(row, in: headers["主轴配置"] != nil && headers[owner] == nil ? "主轴配置" : owner)
                }
                self = try Board(bytes)
            }
        } else {
            guard ["中长期方向", "每日闭环"].contains(section),
                  items.allSatisfy({ !$0.isEmpty && !$0.contains(where: \.isNewline) }) else { throw BoardError.input }
            if headers[section] == nil && items.isEmpty { insert("", in:section) }
            let old = listLines[section] ?? []
            for (i,value) in zip(old,items) { lines[i] = "- " + value }
            for index in old.dropFirst(items.count).reversed() { lines.remove(at:index) }
            self = try Board(bytes)
            for value in items.dropFirst(old.count) {
                insert("- " + value, in: section)
                // The section may have just been created. Refresh offsets for subsequent inserts.
                self = try Board(bytes)
            }
        }
        return bytes
    }

    public mutating func category(_ operation: String, from old: String, to raw: String) throws -> Data {
        guard valid else { throw BoardError.format }
        let name = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if operation != "removeCategory" {
            guard !name.isEmpty, name != "待分类", !name.contains(" · "),
                  !name.contains(where: \.isNewline), !categories.contains(name) else { throw BoardError.input }
        }
        if groups.isEmpty {
            for key in Self.defaults {
                insert("### " + key, in: todoSectionName)
                self = try Board(bytes)
            }
        }
        switch operation {
        case "addCategory": insert("### " + name, in: todoSectionName)
        case "renameCategory":
            guard let i = groups[old] else { throw BoardError.input }
            lines[i] = "### " + name
            for item in logs where item.group == old {
                lines[item.line] = "- [x] " + item.stamp + " · " + name + " · " + item.text
            }
        case "removeCategory":
            guard groups.count > 1, let i = groups[old], let end = groupEnds[old],
                  lines[(i + 1)..<end].allSatisfy({ $0.trimmingCharacters(in:.whitespaces).isEmpty }),
                  !logs.contains(where: { $0.group == old }) else { throw BoardError.occupiedCategory }
            lines.remove(at:i)
        default: throw BoardError.input
        }
        return bytes
    }

    public mutating func removeLogLines(_ indices: Set<Int>) throws -> Data {
        guard valid else { throw BoardError.format }
        for idx in indices.sorted(by: >) {
            guard lines.indices.contains(idx) else { throw BoardError.input }
            lines.remove(at: idx)
        }
        return bytes
    }

    public mutating func replaceLines(start: Int, end: Int, with rawText: String) throws -> Data {
        guard valid else { throw BoardError.format }
        guard start >= bodyStartLine, start <= end, end <= lines.count else { throw BoardError.input }
        let normalized = rawText.replacingOccurrences(of: "\r\n", with: "\n")
        let replacement = normalized.isEmpty ? [String]() : normalized.components(separatedBy: "\n")
        lines.replaceSubrange(start..<end, with: replacement)
        return bytes
    }

    public mutating func appendBody(_ rawText: String) throws -> Data {
        guard valid else { throw BoardError.format }
        let normalized = rawText.replacingOccurrences(of: "\r\n", with: "\n").trimmingCharacters(in: .newlines)
        guard !normalized.isEmpty else { throw BoardError.input }
        while lines.last == "" { lines.removeLast() }
        if !lines.isEmpty { lines.append("") }
        lines.append(contentsOf: normalized.components(separatedBy: "\n"))
        lines.append("")
        return bytes
    }

    private mutating func insertThenRemove(_ value: String, section: String, group: String?, line: Int) {
        // Replace with a unique marker so insertion on either side preserves the source index.
        let marker = UUID().uuidString
        lines[line] = marker
        insert(value,in:section,group:group)
        lines.removeAll { $0 == marker }
    }
}

public enum ArchiveStore {
    private static let logPattern = #"^- \[x\] (\d{4}-\d\d-\d\d \d\d:\d\d) · (.*?) · (.+)$"#

    public static func cutoffDate(today: String, keepDays: Int = 7) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        guard let date = f.date(from: today),
              let cutoff = Calendar(identifier: .gregorian).date(byAdding: .day, value: -(max(1, keepDays) - 1), to: date) else {
            return today
        }
        return f.string(from: cutoff)
    }

    public static func archiveOlderLogs(store: Store, archiveDir: URL, today: String, keepDays: Int = 7) throws -> Int {
        let data = try Data(contentsOf: store.url)
        let board = try Board(data)
        let cutoff = cutoffDate(today: today, keepDays: keepDays)
        let cold = board.logs.filter { String($0.stamp.prefix(10)) < cutoff }
        guard !cold.isEmpty else { return 0 }

        try FileManager.default.createDirectory(at: archiveDir, withIntermediateDirectories: true)
        var byMonth = [String: [Item]]()
        for item in cold {
            let month = String(item.stamp.prefix(7))
            byMonth[month, default: []].append(item)
        }
        // Write all monthly archive files safely before trimming the main board.
        for (month, items) in byMonth {
            let fileURL = archiveDir.appendingPathComponent("\(month).md")
            var existingLines = [String]()
            if let existingData = try? Data(contentsOf: fileURL),
               let text = String(data: existingData, encoding: .utf8) {
                existingLines = text.replacingOccurrences(of: "\r\n", with: "\n").components(separatedBy: "\n")
                while existingLines.last == "" { existingLines.removeLast() }
            } else {
                existingLines = ["# 完成记录归档 · \(month)", ""]
            }
            let existingSet = Set(existingLines)
            for item in items {
                let row = "- [x] \(item.stamp) · \(item.group) · \(item.text)"
                if !existingSet.contains(row) { existingLines.append(row) }
            }
            let out = existingLines.joined(separator: "\n") + "\n"
            try Data(out.utf8).write(to: fileURL, options: .atomic)
        }

        let toRemove = Set(cold.map(\.line))
        try store.update(revision: board.revision) { b in
            try b.removeLogLines(toRemove)
        }
        return cold.count
    }

    public static func loadLogs(in archiveDir: URL) -> [Item] {
        guard let files = try? FileManager.default.contentsOfDirectory(at: archiveDir, includingPropertiesForKeys: nil) else {
            return []
        }
        let regex = try? NSRegularExpression(pattern: logPattern)
        var items = [Item]()
        for file in files where file.pathExtension == "md" {
            guard let data = try? Data(contentsOf: file),
                  let text = String(data: data, encoding: .utf8) else { continue }
            for line in text.replacingOccurrences(of: "\r\n", with: "\n").components(separatedBy: "\n") {
                guard let regex,
                      let m = regex.firstMatch(in: line, range: NSRange(line.startIndex..., in: line)) else { continue }
                let ns = line as NSString
                items.append(Item(
                    line: -1,
                    text: ns.substring(with: m.range(at: 3)),
                    group: ns.substring(with: m.range(at: 2)),
                    stamp: ns.substring(with: m.range(at: 1)),
                    checked: true
                ))
            }
        }
        return items.sorted { $0.stamp < $1.stamp }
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
