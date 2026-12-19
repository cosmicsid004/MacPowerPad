import Cocoa

enum WheelActionKind: Codable, Equatable {
    case openWithApp(path: String)
    case airDrop
    case compress
}

struct WheelAction: Identifiable, Codable, Equatable {
    let id: UUID
    var title: String
    var symbol: String
    var kind: WheelActionKind

    init(id: UUID = UUID(), title: String, symbol: String, kind: WheelActionKind) {
        self.id = id
        self.title = title
        self.symbol = symbol
        self.kind = kind
    }

    var appIcon: NSImage? {
        guard case .openWithApp(let path) = kind,
              FileManager.default.fileExists(atPath: path) else { return nil }
        return NSWorkspace.shared.icon(forFile: path)
    }

    var subtitle: String {
        switch kind {
        case .openWithApp(let path): return path
        case .airDrop: return "Share via macOS AirDrop"
        case .compress: return "Create .zip archive"
        }
    }

    static func defaultActions() -> [WheelAction] {
        [
            WheelAction(title: "VS Code", symbol: "chevron.left.forwardslash.chevron.right", kind: .openWithApp(path: "/Applications/Visual Studio Code.app")),
            WheelAction(title: "Xcode", symbol: "hammer", kind: .openWithApp(path: "/Applications/Xcode.app")),
            WheelAction(title: "Antigravity", symbol: "sparkles", kind: .openWithApp(path: "/Applications/Antigravity IDE.app")),
            WheelAction(title: "Terminal", symbol: "terminal", kind: .openWithApp(path: "/System/Applications/Utilities/Terminal.app")),
            WheelAction(title: "Blip", symbol: "paperplane.circle", kind: .openWithApp(path: "/Applications/Blip.app")),
            WheelAction(title: "AirDrop", symbol: "dot.radiowaves.left.and.right", kind: .airDrop),
            WheelAction(title: "Compress", symbol: "doc.zipper", kind: .compress)
        ]
    }
}
