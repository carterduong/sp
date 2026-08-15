# sp

An on-screen ruler for macOS. It is the native version of using a plain-text TextEdit window as a white resizable box to measure things.

sp is a regular Mac app with a Dock icon. On launch it shows a Screenshot-style floating control bar. From there you spawn measuring overlays that stay on top of other windows without stealing focus.

## Requirements

- macOS 14 or later
- Xcode 15 or later

This project cannot be built on Linux. Open it on a Mac.

## Run

1. Open `Sp.xcodeproj` in Xcode.
2. Select the **sp** scheme.
3. If signing fails, set the team under **Signing & Capabilities**, or choose **Sign to Run Locally**.
4. Press Run.

The app appears in the Dock, and the control bar pops up near the bottom of the screen.

## Tools

**Box** is the TextEdit replacement: a white, resizable rectangle with edge tick marks and a live `W × H` readout. Drag the body to move. Drag the edges or corners to resize. Hold Shift while resizing a corner to lock the aspect ratio.

**Stick** is a thick rotatable ruler. Drag the shaft to move. Drag either endpoint to change length and angle. Hold Shift to snap the angle to 15°. The overlay window is only a bounding rectangle; clicks on the empty corners pass through the stick's shape. That is the same trick a protractor will use later.

## Controls

Control bar:

- **Box** / **Stick** — spawn an overlay
- **pt** / **px** — toggle layout points vs Retina backing pixels
- **Clear** — close every overlay
- **Hide** — dismiss the bar (the app stays in the Dock)

Also:

- Click the Dock icon to bring the control bar back
- File menu: New Box (⌘N), New Stick (⇧⌘N)
- Arrow keys nudge the selected overlay by 1 pt (Shift: 10 pt)
- Escape or File > Close closes the selected overlay
- ⌘C copies the current measurement
- Right-click an overlay for fill color, opacity, duplicate, and close
- A ruler status item in the menu bar mirrors the same actions

## Layout

Overlays are `NSPanel`s. Each panel hosts a `RulerTool` that owns its path, drawing, and hit-testing:

- `BoxTool` — the window *is* the rectangle
- `StickTool` — a capsule inside a transparent window
- A protractor would be another `RulerTool` (semicircle path, degree ticks, angle readout) without changing the window model

## Not in v1

- Protractor drawing and dual-arm angle UI
- Menu-bar-only mode that hides the Dock icon (the status item is already there)
- Inches / millimeters
- App Store signing
