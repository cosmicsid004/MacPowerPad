import Cocoa
import Combine

final class ShortcutStore: ObservableObject {
    static let shared = ShortcutStore()
    private let key = "ScribbleShortcutsV1"
    @Published var mappings: [String: String] = [:]   // "X" -> "/Applications/Xcode.app"

    private init() {
        if let saved = UserDefaults.standard.dictionary(forKey: key) as? [String: String] {
            mappings = saved
        } else {
            let candidates: [(String, String)] = [
                ("X", "/Applications/Xcode.app"),
                ("S", "/Applications/Safari.app"),
                ("T", "/System/Applications/Utilities/Terminal.app"),
                ("N", "/System/Applications/Notes.app"),
                ("M", "/System/Applications/Mail.app"),
                ("C", "/System/Applications/Calculator.app"),
                ("F", "/System/Library/CoreServices/Finder.app")
            ]
            for (letter, path) in candidates where FileManager.default.fileExists(atPath: path) {
                mappings[letter] = path
            }
            save()
        }
    }

    func save() { UserDefaults.standard.set(mappings, forKey: key) }

    func set(letter: String, appPath: String) {
        mappings[letter.uppercased()] = appPath
        save()
    }

    func remove(letter: String) {
        mappings.removeValue(forKey: letter.uppercased())
        save()
    }

    func appName(for path: String) -> String {
        URL(fileURLWithPath: path).deletingPathExtension().lastPathComponent
    }

    @discardableResult
    func launch(letter: String) -> Bool {
        guard let path = mappings[letter.uppercased()] else { return false }
        let url = URL(fileURLWithPath: path).resolvingSymlinksInPath()
        guard FileManager.default.fileExists(atPath: url.path) else { return false }

        let config = NSWorkspace.OpenConfiguration()
        config.activates = true
        config.createsNewApplicationInstance = false
        NSWorkspace.shared.openApplication(at: url, configuration: config) { runningApp, error in
            DispatchQueue.main.async {
                if let runningApp {
                    if #available(macOS 14.0, *) {
                        NSApp.yieldActivation(to: runningApp)
                    }
                    runningApp.activate()
                } else if error != nil {
                    NSWorkspace.shared.open(url)
                }
            }
        }
        return true
    }
}
