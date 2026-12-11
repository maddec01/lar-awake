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

    /// Compose the existing template assets at their menu bar size, off first.
    static func preview(for style: MenuBarIconStyle) -> NSImage {
        let off = image(active: false, style: style)
        let on = image(active: true, style: style)
        let gap: CGFloat = 6
        let size = NSSize(width: off.size.width + gap + on.size.width, height: off.size.height)
        let preview = NSImage(size: size, flipped: false) { _ in
            off.draw(in: NSRect(origin: .zero, size: off.size))
            on.draw(in: NSRect(origin: NSPoint(x: off.size.width + gap, y: 0), size: on.size))
            return true
        }
        preview.isTemplate = true
        preview.accessibilityDescription = "Off and on"
        return preview
    }
}
