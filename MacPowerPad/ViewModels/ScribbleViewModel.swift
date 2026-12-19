import Foundation
import Combine

final class ScribbleModel: ObservableObject {
    @Published var strokes: [[CGPoint]] = []
    @Published var matchedLetter: String?
}
