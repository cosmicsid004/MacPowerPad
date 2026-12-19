import Foundation
import Combine

final class ShortcutConfigModel: ObservableObject {
    @Published var selectedLetter: String = "A"
}
