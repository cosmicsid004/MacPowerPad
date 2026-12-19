import Cocoa

enum FinderHelper {
    /// Returns the currently selected file or folder in Finder when Finder is frontmost.
    static func selectedFinderItemURL() -> URL? {
        guard NSWorkspace.shared.frontmostApplication?.bundleIdentifier == "com.apple.finder" else {
            return nil
        }
        return selectedURL()
    }

    static func selectedURL() -> URL? {
        let script = """
        tell application "Finder"
            set sel to selection
            if (count of sel) > 0 then
                return POSIX path of (item 1 of sel as alias)
            end if
        end tell
        """
        var err: NSDictionary?
        let res = NSAppleScript(source: script)?.executeAndReturnError(&err)
        if let path = res?.stringValue, !path.isEmpty {
            return URL(fileURLWithPath: path)
        }
        return nil
    }

    static func execute(_ action: WheelAction, on url: URL?) {
        guard let targetURL = url else {
            HUD.shared.show("Select an item in Finder first", symbol: "folder.badge.questionmark")
            return
        }
        let name = targetURL.lastPathComponent
        switch action.kind {
        case .openWithApp(let appPath):
            let appURL = URL(fileURLWithPath: appPath)
            guard FileManager.default.fileExists(atPath: appPath) else {
                HUD.shared.show("\(action.title) not installed", symbol: "exclamationmark.triangle.fill")
                return
            }
            NSWorkspace.shared.open([targetURL], withApplicationAt: appURL, configuration: NSWorkspace.OpenConfiguration()) { _, _ in }
            HUD.shared.show("Opening in \(action.title)", symbol: "arrow.up.forward.app")

        case .airDrop:
            if let service = NSSharingService(named: .sendViaAirDrop) {
                service.perform(withItems: [targetURL])
            } else {
                HUD.shared.show("AirDrop unavailable", symbol: "wifi.exclamationmark")
            }

        case .compress:
            let parent = targetURL.deletingLastPathComponent()
            let base = targetURL.lastPathComponent
            var zipURL = parent.appendingPathComponent("\(base).zip")
            var idx = 2
            while FileManager.default.fileExists(atPath: zipURL.path) {
                zipURL = parent.appendingPathComponent("\(base) \(idx).zip")
                idx += 1
            }
            HUD.shared.show("Compressing \(base)…", symbol: "doc.zipper")
            DispatchQueue.global(qos: .userInitiated).async {
                let proc = Process()
                proc.executableURL = URL(fileURLWithPath: "/usr/bin/ditto")
                proc.arguments = ["-c", "-k", "--sequesterRsrc", "--keepParent", targetURL.path, zipURL.path]
                try? proc.run()
                proc.waitUntilExit()
                DispatchQueue.main.async {
                    if proc.terminationStatus == 0 {
                        Feedback.pulse(sound: "Glass")
                        HUD.shared.show(zipURL.lastPathComponent, symbol: "checkmark.circle.fill")
                    } else {
                        HUD.shared.show("Compression failed", symbol: "xmark.circle.fill")
                    }
                }
            }
        }
    }
}
