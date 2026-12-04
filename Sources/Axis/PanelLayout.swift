import AppKit

enum PanelLayout {
    static let legacyFrameName = "AxisPanel"

    static func restore(
        _ panel: NSPanel,
        frameName: String,
        compact: Bool,
        legacyPrimary: Bool,
        cascadeFrom reference: NSRect? = nil
    ) {
        var restored = panel.setFrameUsingName(frameName)
        if !restored && legacyPrimary {
            restored = panel.setFrameUsingName(compact ? "AxisMini" : "AxisFull")
        }
        if !restored, let ref = reference {
            let bounds = NSScreen.screens.first(where: { $0.visibleFrame.intersects(ref) })?.visibleFrame
                ?? NSScreen.main?.visibleFrame
                ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
            let w = panel.frame.width
            let h = panel.frame.height
            var x = ref.minX + 36
            var y = ref.maxY - h - 28
            if x + w > bounds.maxX { x = max(bounds.minX, ref.minX - 36) }
            if y < bounds.minY { y = min(bounds.maxY - h, bounds.minY + 24) }
            panel.setFrame(NSRect(x: x, y: y, width: w, height: h), display: false)
        }
        panel.setFrameAutosaveName(frameName)
    }

    static func switchMode(
        _ panel: NSPanel,
        frameName: String,
        fullKey: String,
        miniKey: String,
        toCompact: Bool,
        defaults: UserDefaults
    ) {
        let frame = panel.frame
        guard let bounds = panel.screen?.visibleFrame else { return }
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
