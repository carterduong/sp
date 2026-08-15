import AppKit

/// The single content view of an `OverlayPanel`. It delegates drawing and
/// mouse handling to its `RulerTool`, and provides the shared chrome every
/// tool gets: keyboard nudging, copy-to-clipboard, and the context menu.
final class ToolCanvasView: NSView {
    let tool: RulerTool

    /// Called when the user picks "Duplicate" from the context menu.
    var onDuplicate: (() -> Void)?

    var fillColor: NSColor = .white {
        didSet { needsDisplay = true }
    }

    init(tool: RulerTool) {
        self.tool = tool
        super.init(frame: NSRect(origin: .zero, size: tool.defaultSize))
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    // MARK: - Focus & hit-testing

    override var acceptsFirstResponder: Bool { true }

    /// Lets a click make our non-activating panel key, so keyboard nudging
    /// works right after clicking a tool.
    override var needsPanelToBecomeKey: Bool { true }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    /// Only the tool's shape is clickable. This is what makes non-rectangular
    /// tools behave like shaped windows: the empty corners of the stick's
    /// bounding box (and a future protractor's) are not part of the tool.
    override func hitTest(_ point: NSPoint) -> NSView? {
        guard let superview else { return nil }
        let local = convert(point, from: superview)
        return tool.hitPath(in: bounds).contains(local) ? super.hitTest(point) : nil
    }

    // MARK: - Drawing

    override func draw(_ dirtyRect: NSRect) {
        tool.draw(in: bounds, view: self)
        // The window shadow follows the drawn shape; refresh it as we resize.
        window?.invalidateShadow()
    }

    override var isOpaque: Bool { false }

    /// Stroke/tick color with enough contrast against the current fill.
    var contrastingStrokeColor: NSColor {
        let srgb = fillColor.usingColorSpace(.sRGB) ?? fillColor
        let luminance = 0.299 * srgb.redComponent + 0.587 * srgb.greenComponent + 0.114 * srgb.blueComponent
        let isDark = luminance < 0.5 && srgb.alphaComponent > 0.5
        return (isDark ? NSColor.white : NSColor.black).withAlphaComponent(0.55)
    }

    /// Draws a small dark pill with the given text, centered at `center`.
    func drawReadout(_ text: String, centeredAt center: NSPoint) {
        let attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .medium),
            .foregroundColor: NSColor.white,
        ]
        let string = NSAttributedString(string: text, attributes: attributes)
        let textSize = string.size()
        let pill = NSRect(
            x: center.x - textSize.width / 2 - 8,
            y: center.y - textSize.height / 2 - 4,
            width: textSize.width + 16,
            height: textSize.height + 8
        )
        NSColor.black.withAlphaComponent(0.68).setFill()
        NSBezierPath(roundedRect: pill, xRadius: 6, yRadius: 6).fill()
        string.draw(at: NSPoint(x: pill.minX + 8, y: pill.minY + 4))
    }

    // MARK: - Mouse

    override func mouseDown(with event: NSEvent) {
        window?.makeKey()
        tool.mouseDown(with: event, in: self)
    }

    override func mouseDragged(with event: NSEvent) {
        tool.mouseDragged(with: event, in: self)
    }

    override func mouseUp(with event: NSEvent) {
        tool.mouseUp(with: event, in: self)
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        let area = NSTrackingArea(
            rect: bounds,
            options: [.mouseMoved, .activeAlways, .inVisibleRect],
            owner: self
        )
        addTrackingArea(area)
    }

    override func mouseMoved(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        tool.cursor(at: point, in: self).set()
    }

    // MARK: - Keyboard

    override func keyDown(with event: NSEvent) {
        guard let window else { return }
        if event.keyCode == 53 { // Escape
            window.close()
            return
        }
        let step: CGFloat = event.modifierFlags.contains(.shift) ? 10 : 1
        var origin = window.frame.origin
        switch event.keyCode {
        case 123: origin.x -= step // left
        case 124: origin.x += step // right
        case 126: origin.y += step // up
        case 125: origin.y -= step // down
        default:
            super.keyDown(with: event)
            return
        }
        window.setFrameOrigin(origin)
    }

    // MARK: - Copy

    @objc func copy(_ sender: Any?) {
        let scale = window?.backingScaleFactor ?? 2
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(tool.readout(in: bounds, scale: scale), forType: .string)
    }

    // MARK: - Context menu

    override func menu(for event: NSEvent) -> NSMenu? {
        let menu = NSMenu()

        let copyItem = NSMenuItem(title: "Copy Measurement", action: #selector(copy(_:)), keyEquivalent: "")
        copyItem.target = self
        menu.addItem(copyItem)

        let duplicateItem = NSMenuItem(title: "Duplicate", action: #selector(duplicateTool(_:)), keyEquivalent: "")
        duplicateItem.target = self
        menu.addItem(duplicateItem)

        menu.addItem(.separator())

        let fillMenu = NSMenu()
        let fills: [(String, NSColor)] = [
            ("White", .white),
            ("Yellow", .systemYellow),
            ("Black", .black),
            ("Glass", NSColor.white.withAlphaComponent(0.25)),
        ]
        for (name, color) in fills {
            let item = NSMenuItem(title: name, action: #selector(changeFill(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = color
            item.state = color == fillColor ? .on : .off
            fillMenu.addItem(item)
        }
        let fillItem = NSMenuItem(title: "Fill", action: nil, keyEquivalent: "")
        fillItem.submenu = fillMenu
        menu.addItem(fillItem)

        let opacityMenu = NSMenu()
        for percent in [100, 80, 60, 40] {
            let item = NSMenuItem(title: "\(percent)%", action: #selector(changeOpacity(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = CGFloat(percent) / 100
            if let alpha = window?.alphaValue, Int((alpha * 100).rounded()) == percent {
                item.state = .on
            }
            opacityMenu.addItem(item)
        }
        let opacityItem = NSMenuItem(title: "Opacity", action: nil, keyEquivalent: "")
        opacityItem.submenu = opacityMenu
        menu.addItem(opacityItem)

        menu.addItem(.separator())

        let closeItem = NSMenuItem(title: "Close", action: #selector(closeOverlay(_:)), keyEquivalent: "")
        closeItem.target = self
        menu.addItem(closeItem)

        return menu
    }

    @objc private func duplicateTool(_ sender: Any?) {
        onDuplicate?()
    }

    @objc private func changeFill(_ sender: NSMenuItem) {
        guard let color = sender.representedObject as? NSColor else { return }
        fillColor = color
    }

    @objc private func changeOpacity(_ sender: NSMenuItem) {
        guard let alpha = sender.representedObject as? CGFloat else { return }
        window?.alphaValue = alpha
    }

    @objc private func closeOverlay(_ sender: Any?) {
        window?.close()
    }
}
