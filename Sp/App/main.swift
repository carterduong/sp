import AppKit

// No storyboard: the app is built entirely in code, so we set up the
// application and its delegate manually instead of using @main.
let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.run()
