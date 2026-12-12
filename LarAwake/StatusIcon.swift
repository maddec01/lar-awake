import AppKit
import LarAwakeCore

/// Single source of truth for the Lar Awake menu bar icon.
enum StatusIcon {
    private static let size = NSSize(width: 18, height: 18)

    static func image(active: Bool, style: MenuBarIconStyle = .clamshell) -> NSImage {
        let image: NSImage
        switch style {
        case .clamshell where active:
            image = awakeClamshell()
        case .clamshell, .ember, .surge:
            image = asset(style, active: active)
        case .coffee:
            image = symbol(active ? "cup.and.saucer.fill" : "cup.and.saucer", active: active)
        case .daylight:
            image = symbol(active ? "sun.max.fill" : "moon.stars", active: active)
        case .lookout:
            image = symbol(active ? "eye.fill" : "eye.slash", active: active)
        }
        image.isTemplate = true
        image.accessibilityDescription = active ? "Lar Awake On" : "Lar Awake Off"
        return image
    }

    private static func asset(_ style: MenuBarIconStyle, active: Bool) -> NSImage {
        let state = active ? "on" : "off"
        let name = NSImage.Name("MenuBarIcon-\(style.rawValue)-\(state)")
        let image = (NSImage(named: name)?.copy() as? NSImage) ?? NSImage(size: size)
        image.size = size
        return image
    }

    private static func awakeClamshell() -> NSImage {
        let laptop = asset(.clamshell, active: true)
        let bolt = asset(.surge, active: true)
        return NSImage(size: size, flipped: false) { bounds in
            // Cut the existing Surge template out of the display so the menu bar shows through.
            laptop.draw(in: bounds)
            let screen = NSRect(x: 4.5, y: 5.75, width: 9, height: 9)
            bolt.draw(in: screen, from: .zero, operation: .destinationOut, fraction: 1)
            return true
        }
    }

    private static func symbol(_ name: String, active: Bool) -> NSImage {
        guard let symbol = NSImage(systemSymbolName: name, accessibilityDescription: nil) else {
            return asset(.clamshell, active: active)
        }
        return NSImage(size: size, flipped: false) { bounds in
            let scale = 17 / max(symbol.size.width, symbol.size.height)
            let width = symbol.size.width * scale
            let height = symbol.size.height * scale
            symbol.draw(in: NSRect(x: bounds.midX - width / 2, y: bounds.midY - height / 2,
                                   width: width, height: height))
            return true
        }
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
