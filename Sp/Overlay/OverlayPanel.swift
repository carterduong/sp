import AppKit

/// A borderless, transparent, always-on-top panel that hosts one tool.
///
/// The panel never activates the app when clicked (`.nonactivatingPanel`), so
/// you can measure things in another app without yanking focus away from it.
/// Its frame is just the tool's bounding rectangle; the shape you see and
/// click is drawn (and hit-tested) by `ToolCanvasView`.
final class OverlayPanel: NSPanel {
    var canvas: ToolCanvasView? {
        contentView as? ToolCanvasView
    }

    init(tool: RulerTool) {
        super.init(
            contentRect: NSRect(origin: .zero, size: tool.defaultSize),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )

        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        level = .floating
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        isMovableByWindowBackground = false
        becomesKeyOnlyIfNeeded = true
        isFloatingPanel = true
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        animationBehavior = .none
        minSize = NSSize(width: 1, height: 1)

        let canvas = ToolCanvasView(tool: tool)
        canvas.wantsLayer = true
        contentView = canvas
    }

    override var canBecomeKey: Bool { true }

    /// Borderless windows have no `.closable` style bit, so the default
    /// `performClose(_:)` would just beep. File > Close should still work.
    override func performClose(_ sender: Any?) {
        close()
    }
}
