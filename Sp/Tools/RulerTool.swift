import AppKit

/// Units shown on the overlay.
///
/// Browser DevTools reports **CSS pixels**. On macOS at 100% page zoom,
/// 1 CSS pixel is 1 macOS point, not 1 Retina backing pixel. Labeling the
/// backing-store size as "px" made a 320px element read as 640 on a 2×
/// display, which is why the ruler disagreed with DevTools.
enum MeasurementUnit: String {
    /// macOS points. Matches browser DevTools CSS pixels at 100% zoom.
    case cssPixels
    /// Backing-store pixels (`points × backingScaleFactor`, usually 2×).
    case devicePixels

    private static let defaultsKey = "sp.unit.v2"

    static var current: MeasurementUnit {
        get { MeasurementUnit(rawValue: UserDefaults.standard.string(forKey: defaultsKey) ?? "") ?? .cssPixels }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: defaultsKey) }
    }

    var suffix: String {
        switch self {
        case .cssPixels: return "px"
        case .devicePixels: return "device"
        }
    }

    /// Short control-bar label.
    var controlTitle: String {
        switch self {
        case .cssPixels: return "px"
        case .devicePixels: return "@2x"
        }
    }

    var help: String {
        switch self {
        case .cssPixels:
            return "CSS pixels — same as browser DevTools at 100% zoom"
        case .devicePixels:
            return "Device pixels — Retina backing pixels (usually 2× CSS pixels)"
        }
    }

    var menuTitle: String {
        switch self {
        case .cssPixels: return "CSS Pixels"
        case .devicePixels: return "Device Pixels"
        }
    }

    func value(fromPoints points: CGFloat, scale: CGFloat) -> CGFloat {
        switch self {
        case .cssPixels: return points
        case .devicePixels: return points * scale
        }
    }

    mutating func toggle() {
        self = self == .cssPixels ? .devicePixels : .cssPixels
    }
}

extension NSView {
    /// Size in screen points, which matches CSS pixels at 100% browser zoom.
    var screenPointSize: NSSize {
        guard let window else { return bounds.size }
        return window.convertToScreen(convert(bounds, to: nil)).size
    }

    func screenPoint(from local: NSPoint) -> NSPoint {
        guard let window else { return local }
        return window.convertToScreen(NSRect(origin: convert(local, to: nil), size: .zero)).origin
    }
}

extension NSRect {
    /// Whole-point rect so edges sit on CSS-pixel boundaries.
    var snappedToPoints: NSRect {
        NSRect(
            x: origin.x.rounded(),
            y: origin.y.rounded(),
            width: size.width.rounded(),
            height: size.height.rounded()
        )
    }
}

/// A measuring tool hosted inside an `OverlayPanel`.
///
/// The panel's frame is always the tool's bounding rectangle. The tool draws
/// its own shape inside that rectangle and owns hit-testing via `hitPath`, so
/// transparent regions of a non-rectangular tool (the stick today, a
/// protractor later) do not swallow clicks.
protocol RulerTool: AnyObject {
    var displayName: String { get }

    /// Window content size when the tool is first created.
    var defaultSize: NSSize { get }

    /// The visible/clickable shape in view coordinates. Used for hit-testing.
    func hitPath(in bounds: NSRect) -> NSBezierPath

    func draw(in bounds: NSRect, view: ToolCanvasView)

    /// Human-readable measurement, e.g. "320 x 180 px" or "340 px · 15°".
    func readout(in bounds: NSRect, scale: CGFloat) -> String

    func mouseDown(with event: NSEvent, in view: ToolCanvasView)
    func mouseDragged(with event: NSEvent, in view: ToolCanvasView)
    func mouseUp(with event: NSEvent, in view: ToolCanvasView)

    /// Cursor to show while hovering at `point` (view coordinates).
    func cursor(at point: NSPoint, in view: ToolCanvasView) -> NSCursor

    /// A fresh tool with the same geometry, used by "Duplicate".
    func duplicate() -> RulerTool
}

extension RulerTool {
    /// Formats a points-length in the user's current unit, without suffix.
    func formatted(_ points: CGFloat, scale: CGFloat) -> String {
        let value = MeasurementUnit.current.value(fromPoints: points, scale: scale)
        if value == value.rounded() {
            return String(format: "%.0f", value)
        }
        return String(format: "%.1f", value)
    }
}
