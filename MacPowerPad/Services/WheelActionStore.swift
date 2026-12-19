import Foundation
import SwiftUI
import Combine

final class WheelActionStore: ObservableObject {
    static let shared = WheelActionStore()
    private let key = "WheelActionsV1"
    @Published var actions: [WheelAction] = []

    private init() {
        if let data = UserDefaults.standard.data(forKey: key),
           let decoded = try? JSONDecoder().decode([WheelAction].self, from: data),
           !decoded.isEmpty {
            actions = decoded
        } else {
            actions = WheelAction.defaultActions()
            save()
        }
    }

    func save() {
        if let data = try? JSONEncoder().encode(actions) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }

    func addApp(url: URL) {
        let name = url.deletingPathExtension().lastPathComponent
        actions.append(WheelAction(title: name, symbol: "app.dashed", kind: .openWithApp(path: url.path)))
        save()
    }

    func addBuiltIn(_ kind: WheelActionKind) {
        switch kind {
        case .airDrop:
            actions.append(WheelAction(title: "AirDrop", symbol: "dot.radiowaves.left.and.right", kind: .airDrop))
        case .compress:
            actions.append(WheelAction(title: "Compress", symbol: "doc.zipper", kind: .compress))
        case .openWithApp(let path):
            let name = URL(fileURLWithPath: path).deletingPathExtension().lastPathComponent
            actions.append(WheelAction(title: name, symbol: "app.dashed", kind: .openWithApp(path: path)))
        }
        save()
    }

    func move(from source: IndexSet, to destination: Int) {
        actions.move(fromOffsets: source, toOffset: destination)
        save()
    }

    func remove(id: UUID) {
        actions.removeAll { $0.id == id }
        save()
    }

    func resetDefaults() {
        actions = WheelAction.defaultActions()
        save()
    }
}
