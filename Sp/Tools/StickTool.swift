import AppKit

/// A thick rotatable line with tick marks. The overlay window is the stick's
/// bounding rectangle; only the capsule (and its endpoint handles) is
/// clickable, which is the same shaped-window trick a protractor will use.
final class StickTool: RulerTool {
    let displayName = "Stick"
    let defaultSize = NSSize(width: 360, height: 56)

    var thickness: CGFloat = 28

    /// Endpoints in view coordinates.
    var start: NSPoint
    var end: NSPoint

    private static let minLength: CGFloat = 24
    private static let handleRadius: CGFloat = 7
    private static let padding: CGFloat = 12

    private enum Drag {
        case none
        case move(startOrigin: NSPoint, startMouse: NSPoint)
        case endpoint(draggingStart: Bool, fixed: NSPoint, startLength: CGFloat)
    }

    private var drag: Drag = .none

    init() {
        let pad = StickTool.padding + StickTool.handleRadius
        start = NSPoint(x: pad, y: 28)
        end = NSPoint(x: 360 - pad, y: 28)
    }

    func hitPath(in bounds: NSRect) -> NSBezierPath {
        let path = capsule()
        path.appendOval(in: handleRect(around: start))
        path.appendOval(in: handleRect(around: end))
        return path
    }

    func readout(in bounds: NSRect, scale: CGFloat) -> String {
        makeReadout(length: length, scale: scale)
    }

    func duplicate() -> RulerTool {
        let copy = StickTool()
        copy.start = start
        copy.end = end
        copy.thickness = thickness
        return copy
    }

    func cursor(at point: NSPoint, in view: ToolCanvasView) -> NSCursor {
        if isHandle(point, around: start) || isHandle(point, around: end) {
            return .crosshair
        }
        return .openHand
    }

    func draw(in bounds: NSRect, view: ToolCanvasView) {
        view.fillColor.setFill()
        capsule().fill()

        let stroke = view.contrastingStrokeColor
        stroke.setStroke()
        let outline = capsule()
        outline.lineWidth = 1
        outline.stroke()

        drawTicks(color: stroke)
        drawHandle(at: start, color: stroke)
        drawHandle(at: end, color: stroke)

        let scale = view.window?.backingScaleFactor ?? 2
        let a = view.screenPoint(from: start)
        let b = view.screenPoint(from: end)
        let screenLength = hypot(b.x - a.x, b.y - a.y)
        let mid = NSPoint(x: (start.x + end.x) / 2, y: (start.y + end.y) / 2)
        view.drawReadout(makeReadout(length: screenLength, scale: scale), centeredAt: mid)
    }

    private func makeReadout(length: CGFloat, scale: CGFloat) -> String {
        let unit = MeasurementUnit.current.suffix
        let degrees = atan2(end.y - start.y, end.x - start.x) * 180 / .pi
        return "\(formatted(length, scale: scale)) \(unit)  ·  \(String(format: "%.0f°", degrees))"
    }

    func mouseDown(with event: NSEvent, in view: ToolCanvasView) {
        guard !event.modifierFlags.contains(.control), let window = view.window else { return }
        let local = view.convert(event.locationInWindow, from: nil)
        let mouse = NSEvent.mouseLocation
        if isHandle(local, around: start) {
            drag = .endpoint(draggingStart: true, fixed: end, startLength: length)
        } else if isHandle(local, around: end) {
            drag = .endpoint(draggingStart: false, fixed: start, startLength: length)
        } else {
            drag = .move(startOrigin: window.frame.origin, startMouse: mouse)
        }
    }

    func mouseDragged(with event: NSEvent, in view: ToolCanvasView) {
        guard let window = view.window else { return }
        let mouse = NSEvent.mouseLocation

        switch drag {
        case .none:
            break
        case let .move(startOrigin, startMouse):
            window.setFrameOrigin(NSPoint(
                x: startOrigin.x + mouse.x - startMouse.x,
                y: startOrigin.y + mouse.y - startMouse.y
            ))
        case let .endpoint(draggingStart, fixed, startLength):
            let localMouse = view.convert(window.convertFromScreen(NSRect(origin: mouse, size: .zero)).origin, from: nil)
            var free = localMouse
            if event.modifierFlags.contains(.shift) {
                free = snapped(from: fixed, toward: localMouse, length: startLength)
            }
            if hypot(free.x - fixed.x, free.y - fixed.y) < Self.minLength {
                free = snapped(from: fixed, toward: free, length: Self.minLength)
            }
            if draggingStart {
                start = free
            } else {
                end = free
            }
            relayout(in: view)
        }
        view.needsDisplay = true
    }

    func mouseUp(with event: NSEvent, in view: ToolCanvasView) {
        drag = .none
        view.needsDisplay = true
    }

    // MARK: - Geometry

    private var length: CGFloat {
        hypot(end.x - start.x, end.y - start.y)
    }

    private func capsule() -> NSBezierPath {
        let line = NSBezierPath()
        line.move(to: start)
        line.line(to: end)
        let stroked = line.cgPath.copy(
            strokingWithWidth: thickness,
            lineCap: .round,
            lineJoin: .round,
            miterLimit: 10
        )
        return NSBezierPath(cgPath: stroked)
    }

    private func handleRect(around point: NSPoint) -> NSRect {
        let r = Self.handleRadius
        return NSRect(x: point.x - r, y: point.y - r, width: r * 2, height: r * 2)
    }

    private func isHandle(_ point: NSPoint, around center: NSPoint) -> Bool {
        hypot(point.x - center.x, point.y - center.y) <= Self.handleRadius + 4
    }

    private func drawHandle(at point: NSPoint, color: NSColor) {
        let rect = handleRect(around: point)
        NSColor.white.setFill()
        NSBezierPath(ovalIn: rect).fill()
        color.setStroke()
        let ring = NSBezierPath(ovalIn: rect.insetBy(dx: 0.5, dy: 0.5))
        ring.lineWidth = 1.5
        ring.stroke()
    }

    private func drawTicks(color: NSColor) {
        let len = length
        guard len > 20 else { return }
        let ux = (end.x - start.x) / len
        let uy = (end.y - start.y) / len
        let px = -uy
        let py = ux
        color.setStroke()

        var distance: CGFloat = 0
        while distance <= len + 0.5 {
            let tick: CGFloat
            let value = Int(distance.rounded())
            if value % 100 == 0 {
                tick = thickness / 2 - 2
            } else if value % 50 == 0 {
                tick = thickness / 3
            } else if value % 10 == 0 {
                tick = thickness / 6
            } else {
                distance += 10
                continue
            }
            let cx = start.x + ux * distance
            let cy = start.y + uy * distance
            let path = NSBezierPath()
            path.move(to: NSPoint(x: cx - px * tick, y: cy - py * tick))
            path.line(to: NSPoint(x: cx + px * tick, y: cy + py * tick))
            path.lineWidth = 1
            path.stroke()
            distance += 10
        }
    }

    private func snapped(from fixed: NSPoint, toward free: NSPoint, length: CGFloat) -> NSPoint {
        let dx = free.x - fixed.x
        let dy = free.y - fixed.y
        var degrees = atan2(dy, dx) * 180 / .pi
        degrees = (degrees / 15).rounded() * 15
        let radians = degrees * .pi / 180
        let usableLength = max(length, Self.minLength)
        return NSPoint(
            x: fixed.x + cos(radians) * usableLength,
            y: fixed.y + sin(radians) * usableLength
        )
    }

    /// Grow or shrink the overlay window so it still wraps the stick, then
    /// rewrite endpoints into the new local coordinates.
    private func relayout(in view: ToolCanvasView) {
        guard let window = view.window else { return }
        let pad = thickness / 2 + Self.handleRadius + 4
        let localBox = NSRect(
            x: min(start.x, end.x) - pad,
            y: min(start.y, end.y) - pad,
            width: abs(end.x - start.x) + pad * 2,
            height: abs(end.y - start.y) + pad * 2
        )
        let windowBox = view.convert(localBox, to: nil)
        let screen = window.convertToScreen(windowBox)
        start = NSPoint(x: start.x - localBox.origin.x, y: start.y - localBox.origin.y)
        end = NSPoint(x: end.x - localBox.origin.x, y: end.y - localBox.origin.y)
        window.setFrame(screen, display: true)
    }
}
