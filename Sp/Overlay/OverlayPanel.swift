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
        // Shadow hides the true edge and makes it hard to match a DOM box.
        hasShadow = false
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
        // Layer-backing blurs 1pt strokes; draw directly for CSS-pixel edges.
        canvas.wantsLayer = false
        canvas.autoresizingMask = [.width, .height]
        contentView = canvas
    }

    override var canBecomeKey: Bool { true }

    /// Borderless windows have no `.closable` style bit, so the default
    /// `performClose(_:)` would just beep. File > Close should still work.
    override func performClose(_ sender: Any?) {
        close()
    }
}
