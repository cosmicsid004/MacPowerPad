import Foundation
import Combine

final class WheelModel: ObservableObject {
    @Published var actions: [WheelAction] = WheelAction.defaultActions()
    @Published var targetURL: URL?
    @Published var isPresented = false
    private var lastPulse = Date.distantPast

    @Published var selectedIndex: Int? {
        didSet {
            guard selectedIndex != oldValue, selectedIndex != nil else { return }
            let now = Date()
            if now.timeIntervalSince(lastPulse) > 0.12 {
                lastPulse = now
                Feedback.pulse()
            }
        }
    }
}
