import AppKit

private final class ControlBarPanel: NSPanel {
    override var canBecomeKey: Bool { true }

    override func performClose(_ sender: Any?) {
        orderOut(nil)
    }
}

/// Screenshot-style floating pill: pick a tool, toggle units, or hide.
///
/// This is the app's main surface. It is not a document window. Dismissing it
/// hides the bar; the Dock icon and menu bar stay, and clicking the Dock
/// brings the bar back.
final class ControlBarController: NSObject {
    private let overlays: OverlayManager
    private let panel: NSPanel
    private let unitButton: NSButton
    private static let frameDefaultsKey = "sp.controlBar.frame"

    init(overlays: OverlayManager) {
        self.overlays = overlays

        let panel = ControlBarPanel(
            contentRect: NSRect(x: 0, y: 0, width: 468, height: 78),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.isMovableByWindowBackground = true
        panel.becomesKeyOnlyIfNeeded = true
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.isFloatingPanel = true
        panel.animationBehavior = .utilityWindow
        panel.isExcludedFromWindowsMenu = true
        self.panel = panel

        let unitButton = NSButton(title: MeasurementUnit.current.controlTitle, target: nil, action: nil)
        self.unitButton = unitButton

        super.init()

        unitButton.target = self
        unitButton.action = #selector(toggleUnits(_:))
        style(unitButton, symbol: "switch.2", title: MeasurementUnit.current.controlTitle)
        unitButton.toolTip = MeasurementUnit.current.help

        let effect = NSVisualEffectView()
        effect.material = .hudWindow
        effect.blendingMode = .behindWindow
        effect.state = .active
        effect.wantsLayer = true
        effect.layer?.cornerRadius = 18
        effect.layer?.masksToBounds = true

        let stack = NSStackView(views: [
            makeGrip(),
            makeButton(symbol: "rectangle", title: "Box", action: #selector(newBox(_:))),
            makeButton(symbol: "ruler", title: "Stick", action: #selector(newStick(_:))),
            makeDivider(),
            unitButton,
            makeButton(symbol: "xmark.rectangle", title: "Clear", action: #selector(closeAll(_:))),
            makeDivider(),
            makeButton(symbol: "xmark", title: "Hide", action: #selector(hideBar(_:))),
        ])
        stack.orientation = .horizontal
        stack.alignment = .centerY
        stack.spacing = 6
        stack.edgeInsets = NSEdgeInsets(top: 10, left: 12, bottom: 10, right: 12)
        stack.translatesAutoresizingMaskIntoConstraints = false

        effect.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: effect.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: effect.trailingAnchor),
            stack.topAnchor.constraint(equalTo: effect.topAnchor),
            stack.bottomAnchor.constraint(equalTo: effect.bottomAnchor),
        ])
        panel.contentView = effect

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(persistFrame),
            name: NSWindow.didMoveNotification,
            object: panel
        )
    }

    func show() {
        if panel.frame.origin == .zero || !frameIsOnScreen(panel.frame) {
            panel.setFrame(restoredFrame(), display: true)
        }
        panel.orderFrontRegardless()
        syncUnitTitle()
    }

    func hide() {
        persistFrame()
        panel.orderOut(nil)
    }

    func syncUnitTitle() {
        unitButton.title = MeasurementUnit.current.controlTitle
        unitButton.toolTip = MeasurementUnit.current.help
    }

    // MARK: - Actions

    @objc private func newBox(_ sender: Any?) {
        overlays.newBox()
    }

    @objc private func newStick(_ sender: Any?) {
        overlays.newStick()
    }

    @objc private func closeAll(_ sender: Any?) {
        overlays.closeAll()
    }

    @objc private func hideBar(_ sender: Any?) {
        hide()
    }

    @objc private func toggleUnits(_ sender: Any?) {
        var unit = MeasurementUnit.current
        unit.toggle()
        MeasurementUnit.current = unit
        syncUnitTitle()
        overlays.refreshAll()
        NotificationCenter.default.post(name: .spUnitDidChange, object: nil)
    }

    @objc private func persistFrame() {
        UserDefaults.standard.set(NSStringFromRect(panel.frame), forKey: Self.frameDefaultsKey)
    }

    // MARK: - Layout helpers

    private func makeButton(symbol: String, title: String, action: Selector) -> NSButton {
        let button = NSButton(title: title, target: self, action: action)
        style(button, symbol: symbol, title: title)
        return button
    }

    private func style(_ button: NSButton, symbol: String, title: String) {
        button.title = title
        button.image = NSImage(systemSymbolName: symbol, accessibilityDescription: title)?
            .withSymbolConfiguration(.init(pointSize: 16, weight: .medium))
        button.imagePosition = .imageAbove
        button.bezelStyle = .regularSquare
        button.isBordered = false
        button.font = .systemFont(ofSize: 11, weight: .medium)
        button.contentTintColor = .labelColor
        button.imageScaling = .scaleProportionallyDown
        button.setButtonType(.momentaryChange)
        button.translatesAutoresizingMaskIntoConstraints = false
        button.widthAnchor.constraint(greaterThanOrEqualToConstant: 52).isActive = true
        button.heightAnchor.constraint(greaterThanOrEqualToConstant: 52).isActive = true
        button.toolTip = title
    }

    private func makeDivider() -> NSView {
        let view = NSView()
        view.wantsLayer = true
        view.layer?.backgroundColor = NSColor.separatorColor.withAlphaComponent(0.7).cgColor
        view.translatesAutoresizingMaskIntoConstraints = false
        view.widthAnchor.constraint(equalToConstant: 1).isActive = true
        view.heightAnchor.constraint(equalToConstant: 36).isActive = true
        return view
    }

    private func makeGrip() -> NSView {
        let image = NSImageView()
        image.image = NSImage(systemSymbolName: "line.3.horizontal", accessibilityDescription: "Drag")?
            .withSymbolConfiguration(.init(pointSize: 12, weight: .medium))
        image.contentTintColor = .secondaryLabelColor
        image.translatesAutoresizingMaskIntoConstraints = false
        image.widthAnchor.constraint(equalToConstant: 18).isActive = true
        image.toolTip = "Drag"
        return image
    }

    private func restoredFrame() -> NSRect {
        if let stored = UserDefaults.standard.string(forKey: Self.frameDefaultsKey) {
            let frame = NSRectFromString(stored)
            if frame.width > 40, frameIsOnScreen(frame) {
                return frame
            }
        }
        return defaultFrame()
    }

    private func defaultFrame() -> NSRect {
        let screen = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 800, height: 600)
        let size = panel.frame.size
        return NSRect(
            x: screen.midX - size.width / 2,
            y: screen.minY + 28,
            width: size.width,
            height: size.height
        )
    }

    private func frameIsOnScreen(_ frame: NSRect) -> Bool {
        NSScreen.screens.contains { $0.visibleFrame.intersects(frame) }
    }
}

extension Notification.Name {
    static let spUnitDidChange = Notification.Name("sp.unitDidChange")
}
