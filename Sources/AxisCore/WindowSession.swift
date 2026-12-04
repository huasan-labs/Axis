import Foundation

public struct WindowRecord: Codable, Equatable {
    public var id: String
    public var path: String
    public var bookmark: Data?
    public var archivePath: String?
    public var archiveBookmark: Data?
    public var pinned: Bool
    public var compact: Bool
    public var hidden: Bool
    public var themeId: String?
    public var legacyPrimary: Bool

    public init(
        id: String = UUID().uuidString,
        path: String,
        bookmark: Data? = nil,
        archivePath: String? = nil,
        archiveBookmark: Data? = nil,
        pinned: Bool = true,
        compact: Bool = false,
        hidden: Bool = false,
        themeId: String? = nil,
        legacyPrimary: Bool = false
    ) {
        self.id = id
        self.path = path
        self.bookmark = bookmark
        self.archivePath = archivePath
        self.archiveBookmark = archiveBookmark
        self.pinned = pinned
        self.compact = compact
        self.hidden = hidden
        self.themeId = themeId
        self.legacyPrimary = legacyPrimary
    }

    public var frameName: String { legacyPrimary ? "AxisPanel" : "AxisPanel_\(id)" }
    public var fullSizeKey: String { legacyPrimary ? "fullPanelSize" : "fullPanelSize_\(id)" }
    public var miniSizeKey: String { legacyPrimary ? "miniPanelSize" : "miniPanelSize_\(id)" }
}

public enum WindowSession {
    public static let storageKey = "boardWindows"

    public static func normalizePath(_ path: String) -> String {
        URL(fileURLWithPath: path).standardizedFileURL.path
    }

    public static func load(from defaults: UserDefaults, fallbackPath: String) -> [WindowRecord] {
        if let data = defaults.data(forKey: storageKey),
           let decoded = try? JSONDecoder().decode([WindowRecord].self, from: data),
           !decoded.isEmpty {
            return deduplicate(decoded)
        }
        let legacyPath = defaults.string(forKey: "boardPath")
        let resolvedPath = (legacyPath?.isEmpty == false) ? legacyPath! : fallbackPath
        let pinned = defaults.object(forKey: "pinned") == nil ? true : defaults.bool(forKey: "pinned")
        let compact = defaults.bool(forKey: "compact")
        let record = WindowRecord(
            id: "primary",
            path: resolvedPath,
            bookmark: defaults.data(forKey: "boardBookmark"),
            archivePath: defaults.string(forKey: "archivePath"),
            archiveBookmark: defaults.data(forKey: "archiveBookmark"),
            pinned: pinned,
            compact: compact,
            hidden: false,
            themeId: defaults.string(forKey: "themeId"),
            legacyPrimary: true
        )
        return [record]
    }

    public static func save(_ records: [WindowRecord], to defaults: UserDefaults) {
        let clean = deduplicate(records)
        guard !clean.isEmpty, let data = try? JSONEncoder().encode(clean) else { return }
        defaults.set(data, forKey: storageKey)
    }

    public static func deduplicate(_ records: [WindowRecord]) -> [WindowRecord] {
        var seen = Set<String>()
        var result: [WindowRecord] = []
        for record in records {
            let key = normalizePath(record.path)
            if seen.insert(key).inserted {
                result.append(record)
            }
        }
        return result
    }
}
