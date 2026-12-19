import Cocoa
import SwiftUI

/// The tabs of the Settings window.
enum SettingsTab: Int, CaseIterable {
    case shortcuts
    case wheel

    var title: String {
        switch self {
        case .shortcuts: return "Scribble"
        case .wheel:     return "Action Wheel"
        }
    }

    var symbol: String {
        switch self {
        case .shortcuts: return "scribble.variable"
        case .wheel:     return "circle.hexagongrid"
        }
    }

    @ViewBuilder var content: some View {
        switch self {
        case .shortcuts: ShortcutConfigView()
        case .wheel:     WheelConfigView()
        }
    }
}

/// Standard macOS Settings window: toolbar-style tabs with icons, window title follows the
/// selected tab, and the window adopts the system (Liquid Glass) toolbar on macOS 26.
final class SettingsController {
    static let shared = SettingsController()
    private var window: NSWindow?
    private var tabs: NSTabViewController?

    func show(tab: SettingsTab? = nil) {
        DispatchQueue.main.async {
            let isNew = (self.window == nil)
            if isNew { self.build() }
            if let tab { self.tabs?.selectedTabViewItemIndex = tab.rawValue }
            if isNew { self.window?.center() }
            self.window?.makeKeyAndOrderFront(nil)
            NSApp.activate()
        }
    }

    private func build() {
        let controller = NSTabViewController()
        controller.tabStyle = .toolbar

        for tab in SettingsTab.allCases {
            let host = NSHostingController(rootView: tab.content)
            host.title = tab.title
            let item = NSTabViewItem(viewController: host)
            item.label = tab.title
            item.image = NSImage(systemSymbolName: tab.symbol, accessibilityDescription: tab.title)
            controller.addTabViewItem(item)
        }

        let w = NSWindow(contentViewController: controller)
        w.styleMask = [.titled, .closable]
        w.toolbarStyle = .preference
        w.isReleasedWhenClosed = false
        self.window = w
        self.tabs = controller
    }
}
