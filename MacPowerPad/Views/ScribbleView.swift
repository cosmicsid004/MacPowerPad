import Cocoa
import SwiftUI

struct ScribbleSwiftUIView: View {
    @ObservedObject var model: ScribbleModel
    @ObservedObject var store = ShortcutStore.shared
    let onConfigure: () -> Void
    let onClose: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let canvasShape = RoundedRectangle(cornerRadius: 20, style: .continuous)

    var body: some View {
        VStack(spacing: 14) {
            header
            canvas
            footer
        }
        .padding(18)
        .frame(width: 400, height: 360)
        .liquidGlass(in: RoundedRectangle(cornerRadius: 32, style: .continuous))
        .padding(14)
    }

    // Controls inside the glass panel use a flat style – no glass-on-glass.
    private var header: some View {
        HStack(spacing: 8) {
            Label("Scribble Pad", systemImage: "scribble.variable")
                .font(.headline)
                .symbolRenderingMode(.hierarchical)
            Spacer()
            Button(action: onConfigure) {
                Label("Shortcuts", systemImage: "slider.horizontal.3")
                    .font(.callout.weight(.medium))
                    .padding(.horizontal, 12)
                    .frame(height: 28)
            }
            .buttonStyle(PanelButtonStyle())
            .help("Edit Scribble Shortcuts")

            Button(action: onClose) {
                Image(systemName: "xmark")
                    .font(.system(size: 12, weight: .bold))
                    .frame(width: 28, height: 28)
            }
            .buttonStyle(PanelButtonStyle())
            .help("Close (Esc)")
            .accessibilityLabel("Close")
        }
    }

    private var canvas: some View {
        ZStack {
            canvasShape.fill(.quaternary)
            canvasShape.strokeBorder(.separator, lineWidth: 0.5)

            if let letter = model.matchedLetter {
                Text(letter)
                    .font(.system(size: 140, weight: .bold))
                    .foregroundStyle(.primary.opacity(0.07))
                    .transition(.opacity.combined(with: .scale(scale: 0.9)))
                    .accessibilityHidden(true)
            }

            if model.strokes.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "hand.draw")
                        .font(.system(size: 30, weight: .light))
                        .symbolRenderingMode(.hierarchical)
                    Text("Glide a letter on your trackpad")
                        .font(.subheadline)
                }
                .foregroundStyle(.secondary)
            }

            Canvas { ctx, size in
                var path = Path()
                for stroke in model.strokes where stroke.count >= 2 {
                    path.move(to: CGPoint(x: stroke[0].x * size.width,
                                          y: (1 - stroke[0].y) * size.height))
                    for p in stroke.dropFirst() {
                        path.addLine(to: CGPoint(x: p.x * size.width,
                                                 y: (1 - p.y) * size.height))
                    }
                }
                ctx.stroke(path, with: .color(.accentColor.opacity(0.28)),
                           style: StrokeStyle(lineWidth: 13, lineCap: .round, lineJoin: .round))
                ctx.stroke(path, with: .color(.accentColor),
                           style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round))
            }
            .padding(12)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .animation(reduceMotion ? nil : .smooth(duration: 0.2), value: model.matchedLetter)
        .animation(reduceMotion ? nil : .smooth(duration: 0.2), value: model.strokes.isEmpty)
        .accessibilityLabel("Drawing area")
    }

    private var footer: some View {
        Group {
            if let letter = model.matchedLetter {
                if let path = store.mappings[letter] {
                    HStack(spacing: 8) {
                        KeyCap(text: letter, size: 22)
                        Image(systemName: "arrow.right")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                            .accessibilityHidden(true)
                        Image(nsImage: NSWorkspace.shared.icon(forFile: path))
                            .resizable()
                            .frame(width: 18, height: 18)
                            .accessibilityHidden(true)
                        Text("Open \(store.appName(for: path))")
                            .font(.subheadline.weight(.semibold))
                    }
                    .accessibilityElement(children: .combine)
                } else {
                    HStack(spacing: 8) {
                        KeyCap(text: letter, size: 22)
                        Text("No app assigned")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .accessibilityElement(children: .combine)
                }
            } else {
                Text("Twist two fingers to toggle  ·  Tap with three fingers or press Esc to close")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
        }
        .frame(height: 24)
    }
}

final class ScribbleOverlay {
    static let shared = ScribbleOverlay()
    private var panel: NSPanel?
    private let model = ScribbleModel()
    private var keyMonitor: Any?
    private var isShown = false

    func containsMouse() -> Bool {
        guard let p = panel, p.isVisible else { return false }
        return p.frame.contains(NSEvent.mouseLocation)
    }

    /// Short fade, skipped when Reduce Motion is on.
    private func fade(to alpha: CGFloat, then completion: (() -> Void)? = nil) {
        guard let p = panel else { completion?(); return }
        if NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
            p.alphaValue = alpha
            completion?()
            return
        }
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.18
            p.animator().alphaValue = alpha
        }, completionHandler: completion)
    }

    func setVisible(_ on: Bool) {
        DispatchQueue.main.async {
            self.isShown = on

            if !on {
                if let km = self.keyMonitor {
                    NSEvent.removeMonitor(km)
                    self.keyMonitor = nil
                }
                self.fade(to: 0) {
                    guard !self.isShown else { return }
                    self.model.strokes = []
                    self.model.matchedLetter = nil
                    self.panel?.orderOut(nil)
                }
                return
            }

            if self.panel == nil {
                let size = NSSize(width: 428, height: 388)
                let p = NSPanel(contentRect: NSRect(origin: .zero, size: size),
                                styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
                p.level = .statusBar
                p.isOpaque = false
                p.backgroundColor = .clear
                p.hasShadow = false
                p.ignoresMouseEvents = false
                p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]

                let root = ScribbleSwiftUIView(
                    model: self.model,
                    onConfigure: {
                        Engine.shared.scribbleActive = false
                        ShortcutConfigController.shared.show()
                    },
                    onClose: { Engine.shared.scribbleActive = false }
                )
                let host = NSHostingView(rootView: root)
                host.frame = NSRect(origin: .zero, size: size)
                p.contentView = host
                self.panel = p
            }

            if let f = NSScreen.main?.visibleFrame {
                self.panel?.setFrameOrigin(NSPoint(x: f.midX - 214, y: f.midY - 194))
            }
            if let p = self.panel, !p.isVisible { p.alphaValue = 0 }
            self.panel?.orderFrontRegardless()
            self.fade(to: 1)

            if self.keyMonitor == nil {
                self.keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { ev in
                    if ev.keyCode == 53 {
                        Engine.shared.scribbleActive = false
                        return nil
                    }
                    return ev
                }
            }
        }
    }

    func update(strokes: [[CGPoint]], matched: String?) {
        DispatchQueue.main.async {
            self.model.strokes = strokes
            self.model.matchedLetter = matched
        }
    }
}
