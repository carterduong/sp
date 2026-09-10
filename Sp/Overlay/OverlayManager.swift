import AppKit

/// Creates, tracks, duplicates, and closes overlay panels.
final class OverlayManager: NSObject, NSWindowDelegate {
    private(set) var panels: [OverlayPanel] = []
    private var cascadeOffset: CGFloat = 0

    @discardableResult
    func newBox() -> OverlayPanel {
        spawn(tool: BoxTool())
    }

    @discardableResult
    func newStick() -> OverlayPanel {
        spawn(tool: StickTool())
    }

    func duplicate(_ panel: OverlayPanel) {
        guard let canvas = panel.canvas else { return }
        let frame = panel.frame.offsetBy(dx: 24, dy: -24)
        let copy = spawn(tool: canvas.tool.duplicate(), frame: frame)
        copy.canvas?.fillColor = canvas.fillColor
        copy.alphaValue = panel.alphaValue
    }

    func closeAll() {
        for panel in panels {
            panel.close()
        }
    }

    /// Redraws every overlay, e.g. after the unit toggle changes.
    func refreshAll() {
        for panel in panels {
            panel.canvas?.needsDisplay = true
        }
    }

    func windowWillClose(_ notification: Notification) {
        guard let closing = notification.object as? OverlayPanel else { return }
        panels.removeAll { $0 === closing }
    }

    @discardableResult
    private func spawn(tool: RulerTool, frame: NSRect? = nil) -> OverlayPanel {
        let panel = OverlayPanel(tool: tool)
        panel.delegate = self

        if let frame {
            panel.setFrame(frame, display: true)
        } else {
            let screen = NSScreen.main?.visibleFrame
                ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
            let size = tool.defaultSize
            let origin = NSPoint(
                x: (screen.midX - size.width / 2 + cascadeOffset).rounded(),
                y: (screen.midY - size.height / 2 - cascadeOffset).rounded()
            )
            panel.setFrameOrigin(origin)
            cascadeOffset = cascadeOffset >= 120 ? 0 : cascadeOffset + 24
        }

        panel.canvas?.onDuplicate = { [weak self, weak panel] in
            guard let self, let panel else { return }
            self.duplicate(panel)
        }

        panels.append(panel)
        panel.orderFrontRegardless()
        panel.makeKey()
        return panel
    }
}
