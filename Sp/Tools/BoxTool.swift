import AppKit

/// Axis-aligned measuring rectangle. The overlay window *is* the box: moving
/// and resizing the tool just moves and resizes the panel.
final class BoxTool: RulerTool {
    let displayName = "Box"
    let defaultSize = NSSize(width: 320, height: 180)

    private static let minSize = NSSize(width: 48, height: 36)
    private static let handleHit: CGFloat = 8
    private static let handleDot: CGFloat = 5

    private enum Handle {
        case n, s, e, w, ne, nw, se, sw, body
    }

    private enum Drag {
        case none
        case move(startOrigin: NSPoint, startMouse: NSPoint)
        case resize(handle: Handle, startFrame: NSRect, startMouse: NSPoint)
    }

    private var drag: Drag = .none

    func hitPath(in bounds: NSRect) -> NSBezierPath {
        NSBezierPath(rect: bounds)
    }

    func readout(in bounds: NSRect, scale: CGFloat) -> String {
        let unit = MeasurementUnit.current.suffix
        return "\(formatted(bounds.width, scale: scale)) × \(formatted(bounds.height, scale: scale)) \(unit)"
    }

    func duplicate() -> RulerTool {
        BoxTool()
    }

    func cursor(at point: NSPoint, in view: ToolCanvasView) -> NSCursor {
        switch handle(at: point, in: view.bounds) {
        case .n, .s: return .resizeUpDown
        case .e, .w: return .resizeLeftRight
        case .ne, .nw, .se, .sw: return .crosshair
        case .body: return .openHand
        }
    }

    func draw(in bounds: NSRect, view: ToolCanvasView) {
        view.fillColor.setFill()
        NSBezierPath(rect: bounds).fill()

        let stroke = view.contrastingStrokeColor
        stroke.setStroke()
        let context = NSGraphicsContext.current
        let wasAntialiasing = context?.shouldAntialias ?? true
        context?.shouldAntialias = false
        let border = NSBezierPath(rect: bounds.insetBy(dx: 0.5, dy: 0.5))
        border.lineWidth = 1
        border.stroke()

        drawTicks(in: bounds, color: stroke)
        drawHandles(in: bounds, color: stroke)
        context?.shouldAntialias = wasAntialiasing

        let scale = view.window?.backingScaleFactor ?? 2
        let measured = NSRect(origin: .zero, size: view.screenPointSize)
        view.drawReadout(readout(in: measured, scale: scale), centeredAt: NSPoint(x: bounds.midX, y: bounds.midY))
    }

    func mouseDown(with event: NSEvent, in view: ToolCanvasView) {
        guard !event.modifierFlags.contains(.control), let window = view.window else { return }
        let local = view.convert(event.locationInWindow, from: nil)
        let mouse = NSEvent.mouseLocation
        switch handle(at: local, in: view.bounds) {
        case .body:
            drag = .move(startOrigin: window.frame.origin, startMouse: mouse)
        case let handle:
            drag = .resize(handle: handle, startFrame: window.frame, startMouse: mouse)
        }
    }

    func mouseDragged(with event: NSEvent, in view: ToolCanvasView) {
        guard let window = view.window else { return }
        let mouse = NSEvent.mouseLocation
        let lockAspect = event.modifierFlags.contains(.shift)

        switch drag {
        case .none:
            break
        case let .move(startOrigin, startMouse):
            let origin = NSPoint(
                x: startOrigin.x + mouse.x - startMouse.x,
                y: startOrigin.y + mouse.y - startMouse.y
            )
            window.setFrameOrigin(NSPoint(x: origin.x.rounded(), y: origin.y.rounded()))
        case let .resize(handle, startFrame, startMouse):
            let dx = mouse.x - startMouse.x
            let dy = mouse.y - startMouse.y
            let frame = resized(startFrame, handle: handle, dx: dx, dy: dy, lockAspect: lockAspect).snappedToPoints
            window.setFrame(frame, display: true)
        }
        view.needsDisplay = true
    }

    func mouseUp(with event: NSEvent, in view: ToolCanvasView) {
        drag = .none
        view.needsDisplay = true
    }

    // MARK: - Geometry

    private func handle(at point: NSPoint, in bounds: NSRect) -> Handle {
        let t = Self.handleHit
        let nearL = point.x <= t
        let nearR = point.x >= bounds.width - t
        let nearB = point.y <= t
        let nearT = point.y >= bounds.height - t
        switch (nearL, nearR, nearB, nearT) {
        case (true, _, true, _): return .sw
        case (true, _, _, true): return .nw
        case (_, true, true, _): return .se
        case (_, true, _, true): return .ne
        case (true, _, _, _): return .w
        case (_, true, _, _): return .e
        case (_, _, true, _): return .s
        case (_, _, _, true): return .n
        default: return .body
        }
    }

    private func resized(_ start: NSRect, handle: Handle, dx: CGFloat, dy: CGFloat, lockAspect: Bool) -> NSRect {
        var frame = start
        let minW = Self.minSize.width
        let minH = Self.minSize.height
        let aspect = max(start.height, 1) == 0 ? 1 : start.width / max(start.height, 1)

        func applyWidth(_ width: CGFloat, anchoredMaxX: Bool) {
            let w = max(minW, width)
            if anchoredMaxX {
                frame.origin.x = start.maxX - w
            }
            frame.size.width = w
        }
        func applyHeight(_ height: CGFloat, anchoredMaxY: Bool) {
            let h = max(minH, height)
            if anchoredMaxY {
                frame.origin.y = start.maxY - h
            }
            frame.size.height = h
        }

        switch handle {
        case .e: applyWidth(start.width + dx, anchoredMaxX: false)
        case .w: applyWidth(start.width - dx, anchoredMaxX: true)
        case .n: applyHeight(start.height + dy, anchoredMaxY: false)
        case .s: applyHeight(start.height - dy, anchoredMaxY: true)
        case .ne:
            applyWidth(start.width + dx, anchoredMaxX: false)
            applyHeight(start.height + dy, anchoredMaxY: false)
        case .nw:
            applyWidth(start.width - dx, anchoredMaxX: true)
            applyHeight(start.height + dy, anchoredMaxY: false)
        case .se:
            applyWidth(start.width + dx, anchoredMaxX: false)
            applyHeight(start.height - dy, anchoredMaxY: true)
        case .sw:
            applyWidth(start.width - dx, anchoredMaxX: true)
            applyHeight(start.height - dy, anchoredMaxY: true)
        case .body:
            break
        }

        if lockAspect, handle != .n, handle != .s, handle != .e, handle != .w {
            var width = frame.width
            var height = width / aspect
            if height < minH {
                height = minH
                width = height * aspect
            }
            let fromLeft = handle == .nw || handle == .sw
            let fromBottom = handle == .sw || handle == .se
            frame.size = NSSize(width: width, height: height)
            if fromLeft { frame.origin.x = start.maxX - width }
            if fromBottom { frame.origin.y = start.maxY - height }
        }

        return frame
    }

    private func drawTicks(in bounds: NSRect, color: NSColor) {
        guard bounds.width >= 60, bounds.height >= 40 else { return }
        color.withAlphaComponent(color.alphaComponent * 0.85).setStroke()

        var x: CGFloat = 0
        while x <= bounds.width + 0.5 {
            let length = tickLength(at: x)
            if length > 0 {
                let path = NSBezierPath()
                path.move(to: NSPoint(x: x + 0.5, y: 0))
                path.line(to: NSPoint(x: x + 0.5, y: length))
                path.move(to: NSPoint(x: x + 0.5, y: bounds.height))
                path.line(to: NSPoint(x: x + 0.5, y: bounds.height - length))
                path.lineWidth = 1
                path.stroke()
            }
            x += 10
        }

        var y: CGFloat = 0
        while y <= bounds.height + 0.5 {
            let length = tickLength(at: y)
            if length > 0 {
                let path = NSBezierPath()
                path.move(to: NSPoint(x: 0, y: y + 0.5))
                path.line(to: NSPoint(x: length, y: y + 0.5))
                path.move(to: NSPoint(x: bounds.width, y: y + 0.5))
                path.line(to: NSPoint(x: bounds.width - length, y: y + 0.5))
                path.lineWidth = 1
                path.stroke()
            }
            y += 10
        }
    }

    private func tickLength(at offset: CGFloat) -> CGFloat {
        let value = Int(offset.rounded())
        if value % 100 == 0 { return 10 }
        if value % 50 == 0 { return 7 }
        if value % 10 == 0 { return 4 }
        return 0
    }

    private func drawHandles(in bounds: NSRect, color: NSColor) {
        let d = Self.handleDot
        let midX = bounds.midX - d / 2
        let midY = bounds.midY - d / 2
        let maxX = bounds.maxX - d
        let maxY = bounds.maxY - d
        let dots: [NSRect] = [
            NSRect(x: 0, y: 0, width: d, height: d),
            NSRect(x: midX, y: 0, width: d, height: d),
            NSRect(x: maxX, y: 0, width: d, height: d),
            NSRect(x: 0, y: midY, width: d, height: d),
            NSRect(x: maxX, y: midY, width: d, height: d),
            NSRect(x: 0, y: maxY, width: d, height: d),
            NSRect(x: midX, y: maxY, width: d, height: d),
            NSRect(x: maxX, y: maxY, width: d, height: d),
        ]
        color.setFill()
        for dot in dots {
            NSBezierPath(rect: dot).fill()
        }
    }
}
