import Cocoa

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    var item: NSStatusItem!
    private var inputMonitoringItem: NSMenuItem!
    private var accessibilityItem: NSMenuItem!
    private var permissionsSeparator: NSMenuItem!

    func applicationDidFinishLaunching(_ n: Notification) {
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)

        // Custom template icon if present, otherwise a system symbol so the item is never invisible.
        let icon = NSImage(named: "MenuBarIcon")
            ?? NSImage(systemSymbolName: "hand.point.up.left", accessibilityDescription: "TouchPad Power")
        icon?.isTemplate = true
        icon?.size = NSSize(width: 18, height: 18) // standard macOS menu bar size
        item.button?.image = icon
        item.button?.toolTip = "TouchPad Power"
        item.button?.setAccessibilityLabel("TouchPad Power")

        let menu = NSMenu()
        menu.delegate = self

        inputMonitoringItem = NSMenuItem(title: "Grant Input Monitoring…",
                                         action: #selector(openInputMonitoringSettings),
                                         keyEquivalent: "")
        inputMonitoringItem.target = self
        inputMonitoringItem.image = NSImage(systemSymbolName: "exclamationmark.triangle", accessibilityDescription: nil)
        menu.addItem(inputMonitoringItem)

        accessibilityItem = NSMenuItem(title: "Grant Accessibility…",
                                       action: #selector(openAccessibilitySettings),
                                       keyEquivalent: "")
        accessibilityItem.target = self
        accessibilityItem.image = NSImage(systemSymbolName: "exclamationmark.triangle", accessibilityDescription: nil)
        menu.addItem(accessibilityItem)

        permissionsSeparator = .separator()
        menu.addItem(permissionsSeparator)

        let about = NSMenuItem(title: "About TouchPad Power",
                               action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)),
                               keyEquivalent: "")
        about.target = NSApp
        about.image = NSImage(systemSymbolName: "info.circle", accessibilityDescription: nil)
        menu.addItem(about)

        menu.addItem(.separator())

        let settingsItem = NSMenuItem(title: "Settings…", action: #selector(openSettings), keyEquivalent: ",")
        settingsItem.target = self
        settingsItem.image = NSImage(systemSymbolName: "gearshape", accessibilityDescription: nil)
        menu.addItem(settingsItem)

        menu.addItem(.separator())

        let quit = NSMenuItem(title: "Quit TouchPad Power", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        quit.image = NSImage(systemSymbolName: "power", accessibilityDescription: nil)
        menu.addItem(quit)
        item.menu = menu

        Permissions.requestOnFirstLaunch()
        _ = startEventTap()
        Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { _ in
            if eventTap == nil { _ = startEventTap() }
        }
        if !startMultitouch() { alert("No Trackpad Found", "TouchPad Power couldn’t start the multitouch driver.") }
    }

    @objc func openSettings() { SettingsController.shared.show() }

    @objc func openInputMonitoringSettings() {
        _ = CGRequestListenEventAccess()
        Permissions.openSettings(.inputMonitoring)
    }

    @objc func openAccessibilitySettings() {
        Permissions.requestAll()
        Permissions.openSettings(.accessibility)
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        let needsInput = !Permissions.hasInputMonitoring
        let needsAX = !Permissions.hasAccessibility
        inputMonitoringItem.isHidden = !needsInput
        accessibilityItem.isHidden = !needsAX
        permissionsSeparator.isHidden = !(needsInput || needsAX)
    }

    func alert(_ title: String, _ text: String) {
        let a = NSAlert()
        a.alertStyle = .warning
        a.messageText = title
        a.informativeText = text
        a.addButton(withTitle: "OK")
        NSApp.activate()          // accessory apps must activate or the alert can open behind other windows
        a.runModal()
    }
}
