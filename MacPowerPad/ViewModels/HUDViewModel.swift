import Foundation
import Combine

final class HUDModel: ObservableObject {
    @Published var text: String = ""
    @Published var symbol: String?
    @Published var progress: Float?
}
