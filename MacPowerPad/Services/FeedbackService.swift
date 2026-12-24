import Cocoa

enum Feedback {
    static func pulse(_ pattern: NSHapticFeedbackManager.FeedbackPattern = .alignment, sound name: String? = nil) {
        DispatchQueue.main.async {
            NSHapticFeedbackManager.defaultPerformer.perform(pattern, performanceTime: .now)
            if let name = name, let s = NSSound(named: NSSound.Name(name)) {
                s.volume = 0.25
                s.play()
            }
        }
    }
}
