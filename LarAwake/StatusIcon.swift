import AppKit

/// Single source of truth for the Lar Awake menu bar icon.
/// Placeholder SF Symbols until the chosen prototype variant lands.
enum StatusIcon {
    static func image(active: Bool) -> NSImage {
        let symbolName = active ? "cup.and.saucer.fill" : "cup.and.saucer"
        let config = NSImage.SymbolConfiguration(pointSize: 15, weight: .regular)
        let image = NSImage(systemSymbolName: symbolName, accessibilityDescription: active ? "Lar Awake On" : "Lar Awake Off")?
            .withSymbolConfiguration(config) ?? NSImage(size: NSSize(width: 18, height: 18))
        image.isTemplate = true
        return image
    }
}
