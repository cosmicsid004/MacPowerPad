import Cocoa
import SwiftUI

struct HUDView: View {
    @ObservedObject var model: HUDModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 12) {
            if let symbol = model.symbol {
                Image(systemName: symbol)
                    .font(.title3.weight(.semibold))
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(.primary)
                    .frame(width: 28)
                    .contentTransition(.symbolEffect(.replace))
            }

            if let p = model.progress {
                ZStack(alignment: .leading) {
                    Capsule().fill(.primary.opacity(0.18))
                    Capsule()
                        .fill(.primary.opacity(0.92))
                        .frame(width: max(6, 150 * CGFloat(p)))
                }
                .frame(width: 150, height: 6)
                .animation(reduceMotion ? nil : .smooth(duration: 0.12), value: p)

                Text("\(Int((p * 100).rounded()))")
                    .font(.callout.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                    .frame(width: 30, alignment: .trailing)
            } else {
                Text(model.text)
                    .font(.headline)
                    .foregroundStyle(.primary)
                    .lineLimit(1)
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
        .liquidGlass(in: Capsule())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(model.text)
        .accessibilityValue(model.progress.map { "\(Int(($0 * 100).rounded())) percent" } ?? "")
    }
}

final class HUD {
    static let shared = HUD()
    private var panel: NSPanel?
    private let model = HUDModel()
    private var hideWork: DispatchWorkItem?

    func show(_ text: String, symbol: String? = nil, progress: Float? = nil) {
        DispatchQueue.main.async {
            self.model.text = text
            self.model.symbol = symbol
            self.model.progress = progress

            if self.panel == nil {
                let size = NSSize(width: 360, height: 100)
                let p = NSPanel(contentRect: NSRect(origin: .zero, size: size),
                                styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
                p.level = .statusBar
                p.isOpaque = false
                p.backgroundColor = .clear
                p.hasShadow = false
                p.ignoresMouseEvents = true
                p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
                let host = NSHostingView(rootView: HUDView(model: self.model))
                host.frame = NSRect(origin: .zero, size: size)
                p.contentView = host
                self.panel = p
            }
            if let screen = NSScreen.main {
                let f = screen.visibleFrame
                self.panel?.setFrameOrigin(NSPoint(x: f.midX - 180, y: f.minY + 60))
            }
            self.panel?.alphaValue = 1
            self.panel?.orderFrontRegardless()

            // Let VoiceOver announce transient messages (continuous volume/brightness updates are skipped).
            if progress == nil {
                NSAccessibility.post(
                    element: NSApp as Any,
                    notification: .announcementRequested,
                    userInfo: [.announcement: text,
                               .priority: NSAccessibilityPriorityLevel.medium.rawValue]
                )
            }

            self.hideWork?.cancel()
            let w = DispatchWorkItem {
                let reduce = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
                NSAnimationContext.runAnimationGroup({ ctx in
                    ctx.duration = reduce ? 0 : 0.25
                    self.panel?.animator().alphaValue = 0
                }, completionHandler: {
                    if self.panel?.alphaValue == 0 { self.panel?.orderOut(nil) }
                })
            }
            self.hideWork = w
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0, execute: w)
        }
    }
}
