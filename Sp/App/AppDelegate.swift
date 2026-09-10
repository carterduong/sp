import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuItemValidation {
    let overlays = OverlayManager()
    private var controlBar: ControlBarController!
    private var statusItem: NSStatusItem?

    func applicationWillFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        buildMainMenu()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        controlBar = ControlBarController(overlays: overlays)
        controlBar.show()
        setupStatusItem()
        NSApp.activate(ignoringOtherApps: true)

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(unitDidChange),
            name: .spUnitDidChange,
            object: nil
        )
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        controlBar.show()
        return true
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    func applicationDockMenu(_ sender: NSApplication) -> NSMenu? {
        let menu = NSMenu()
        menu.addItem(withTitle: "New Box", action: #selector(newBox(_:)), keyEquivalent: "")
        menu.addItem(withTitle: "New Stick", action: #selector(newStick(_:)), keyEquivalent: "")
        menu.addItem(.separator())
        menu.addItem(withTitle: "Show Control Bar", action: #selector(showControlBar(_:)), keyEquivalent: "")
        menu.addItem(withTitle: "Close All Overlays", action: #selector(closeAll(_:)), keyEquivalent: "")
        return menu
    }

    func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        switch menuItem.action {
        case #selector(chooseCSSPixels(_:)):
            menuItem.state = MeasurementUnit.current == .cssPixels ? .on : .off
            return true
        case #selector(chooseDevicePixels(_:)):
            menuItem.state = MeasurementUnit.current == .devicePixels ? .on : .off
            return true
        case #selector(closeAll(_:)):
            return !overlays.panels.isEmpty
        default:
            return true
        }
    }

    // MARK: - Actions

    @objc func newBox(_ sender: Any?) {
        overlays.newBox()
    }

    @objc func newStick(_ sender: Any?) {
        overlays.newStick()
    }

    @objc func closeAll(_ sender: Any?) {
        overlays.closeAll()
    }

    @objc func showControlBar(_ sender: Any?) {
        controlBar.show()
    }

    @objc func chooseCSSPixels(_ sender: Any?) {
        setUnit(.cssPixels)
    }

    @objc func chooseDevicePixels(_ sender: Any?) {
        setUnit(.devicePixels)
    }

    @objc private func unitDidChange() {
        controlBar?.syncUnitTitle()
    }

    private func setUnit(_ unit: MeasurementUnit) {
        MeasurementUnit.current = unit
        controlBar.syncUnitTitle()
        overlays.refreshAll()
        NotificationCenter.default.post(name: .spUnitDidChange, object: nil)
    }

    // MARK: - Status item

    private func setupStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = NSImage(systemSymbolName: "ruler", accessibilityDescription: "sp")
        item.button?.toolTip = "sp"

        let menu = NSMenu()
        menu.addItem(withTitle: "Show Control Bar", action: #selector(showControlBar(_:)), keyEquivalent: "")
        menu.addItem(.separator())
        menu.addItem(withTitle: "New Box", action: #selector(newBox(_:)), keyEquivalent: "n")
        let stick = NSMenuItem(title: "New Stick", action: #selector(newStick(_:)), keyEquivalent: "n")
        stick.keyEquivalentModifierMask = [.command, .shift]
        menu.addItem(stick)
        menu.addItem(.separator())
        menu.addItem(withTitle: MeasurementUnit.cssPixels.menuTitle, action: #selector(chooseCSSPixels(_:)), keyEquivalent: "")
        menu.addItem(withTitle: MeasurementUnit.devicePixels.menuTitle, action: #selector(chooseDevicePixels(_:)), keyEquivalent: "")
        menu.addItem(.separator())
        menu.addItem(withTitle: "Close All Overlays", action: #selector(closeAll(_:)), keyEquivalent: "")
        menu.addItem(withTitle: "Quit sp", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        item.menu = menu
        statusItem = item
    }

    // MARK: - Main menu

    private func buildMainMenu() {
        let main = NSMenu()

        let appItem = NSMenuItem()
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: "About sp", action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: "")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "Quit sp", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appItem.submenu = appMenu
        main.addItem(appItem)

        let fileItem = NSMenuItem()
        let fileMenu = NSMenu(title: "File")
        fileMenu.addItem(withTitle: "New Box", action: #selector(newBox(_:)), keyEquivalent: "n")
        let stick = NSMenuItem(title: "New Stick", action: #selector(newStick(_:)), keyEquivalent: "n")
        stick.keyEquivalentModifierMask = [.command, .shift]
        fileMenu.addItem(stick)
        fileMenu.addItem(.separator())
        fileMenu.addItem(withTitle: "Close", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        fileMenu.addItem(withTitle: "Close All Overlays", action: #selector(closeAll(_:)), keyEquivalent: "")
        fileItem.submenu = fileMenu
        main.addItem(fileItem)

        let editItem = NSMenuItem()
        let editMenu = NSMenu(title: "Edit")
        editMenu.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editItem.submenu = editMenu
        main.addItem(editItem)

        let viewItem = NSMenuItem()
        let viewMenu = NSMenu(title: "View")
        viewMenu.addItem(withTitle: "Show Control Bar", action: #selector(showControlBar(_:)), keyEquivalent: "\\")
        viewMenu.addItem(.separator())
        viewMenu.addItem(withTitle: MeasurementUnit.cssPixels.menuTitle, action: #selector(chooseCSSPixels(_:)), keyEquivalent: "")
        viewMenu.addItem(withTitle: MeasurementUnit.devicePixels.menuTitle, action: #selector(chooseDevicePixels(_:)), keyEquivalent: "")
        viewItem.submenu = viewMenu
        main.addItem(viewItem)

        NSApp.mainMenu = main
    }
}
