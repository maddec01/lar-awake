import AppKit
import LarAwakeCore

/// Single source of truth for the Lar Awake menu bar icon.
/// Loads pixel-aligned monochrome vector template images from Assets.xcassets.
enum StatusIcon {
    static func image(active: Bool, style: MenuBarIconStyle = .clamshell) -> NSImage {
        let state = active ? "on" : "off"
        let name = NSImage.Name("MenuBarIcon-\(style.rawValue)-\(state)")
        let image = (NSImage(named: name)?.copy() as? NSImage) ?? NSImage(size: NSSize(width: 18, height: 18))
        image.size = NSSize(width: 18, height: 18)
        image.isTemplate = true
        image.accessibilityDescription = active ? "Lar Awake On" : "Lar Awake Off"
        return image
    }
}
