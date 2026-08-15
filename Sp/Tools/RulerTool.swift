import AppKit

/// Display unit for measurements. Points are macOS layout points; pixels are
/// backing-store pixels (points x the screen's backing scale factor).
enum MeasurementUnit: String {
    case points
    case pixels

    private static let defaultsKey = "sp.unit"

    static var current: MeasurementUnit {
        get { MeasurementUnit(rawValue: UserDefaults.standard.string(forKey: defaultsKey) ?? "") ?? .points }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: defaultsKey) }
    }

    var suffix: String {
        switch self {
        case .points: return "pt"
        case .pixels: return "px"
        }
    }

    func value(fromPoints points: CGFloat, scale: CGFloat) -> CGFloat {
        switch self {
        case .points: return points
        case .pixels: return points * scale
        }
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

    /// Human-readable measurement, e.g. "320 x 180 pt" or "340 pt / 15.0 deg".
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
        return String(format: "%.0f", value.rounded())
    }
}
