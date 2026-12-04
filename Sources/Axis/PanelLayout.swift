import AppKit

enum PanelLayout {
    static let frameName = "AxisPanel"

    static func restore(_ panel: NSPanel, compact: Bool) {
        // Upgrade the old two-frame layout from the last active mode only.
        if !panel.setFrameUsingName(frameName) {
            panel.setFrameUsingName(compact ? "AxisMini" : "AxisFull")
        }
        panel.setFrameAutosaveName(frameName)
    }

    static func switchMode(_ panel: NSPanel, toCompact: Bool, defaults: UserDefaults) {
        let frame = panel.frame
        guard let bounds = panel.screen?.visibleFrame else { return }
        let fullKey = "fullPanelSize", miniKey = "miniPanelSize"
        defaults.set(NSStringFromSize(frame.size), forKey: toCompact ? fullKey : miniKey)
        let stored = defaults.string(forKey: toCompact ? miniKey : fullKey).map(NSSizeFromString)
        let size = stored ?? NSSize(width: frame.width, height: toCompact ? 430 : 818)
        let width = min(bounds.width, max(panel.minSize.width, size.width))
        let height = min(bounds.height, max(panel.minSize.height, size.height))
        let x = min(max(frame.minX, bounds.minX), bounds.maxX - width)
        let y = min(max(frame.maxY - height, bounds.minY), bounds.maxY - height)
        panel.setFrame(NSRect(x: x, y: y, width: width, height: height), display: true)
        panel.saveFrame(usingName: frameName)
    }
}
