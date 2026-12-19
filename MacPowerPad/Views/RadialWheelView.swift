import Cocoa
import SwiftUI

struct RadialWheelView: View {
    @ObservedObject var model: WheelModel
    let onSelect: (WheelAction) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    static let canvas: CGFloat = 340
    private let outerR: CGFloat = 132
    private let innerR: CGFloat = 56

    private var count: Int { max(1, model.actions.count) }
    private var sliceDeg: Double { 360.0 / Double(count) }
    private var topStartDeg: Double { -90.0 - sliceDeg / 2.0 }

    private var centerTitle: String {
        if let idx = model.selectedIndex, idx >= 0 && idx < model.actions.count {
            return model.actions[idx].title
        }
        if let u = model.targetURL { return u.lastPathComponent }
        return "Select Action"
    }

    private var centerSubtitle: String? {
        if model.selectedIndex != nil, let u = model.targetURL { return u.lastPathComponent }
        return nil
    }

    var body: some View {
        ZStack {
            // Ring and selection share one glass container so they read as a single piece of glass.
            GlassGroup(spacing: 10) {
                ZStack {
                    ring
                    selectionWedge
                }
            }
            .animation(reduceMotion ? nil : .smooth(duration: 0.12), value: model.selectedIndex)

            dividers
            icons
            hub
        }
        .frame(width: Self.canvas, height: Self.canvas)
        .contentShape(Circle())
        .onTapGesture {
            if let idx = model.selectedIndex, idx >= 0 && idx < model.actions.count {
                onSelect(model.actions[idx])
            } else {
                Engine.shared.wheelActive = false
            }
        }
        .scaleEffect(model.isPresented || reduceMotion ? 1 : 0.82)
        .opacity(model.isPresented ? 1 : 0)
        .animation(reduceMotion ? .easeOut(duration: 0.15) : .spring(response: 0.28, dampingFraction: 0.78),
                   value: model.isPresented)
    }

    private var ring: some View {
        Color.clear
            .frame(width: outerR * 2, height: outerR * 2)
            .liquidGlass(in: WheelRingShape(innerRadius: innerR, outerRadius: outerR))
    }

    /// Selection is a tinted piece of glass inside the ring – no neon glow or white outline.
    @ViewBuilder
    private var selectionWedge: some View {
        if let idx = model.selectedIndex, idx >= 0 && idx < count {
            let a0 = Angle.degrees(topStartDeg + Double(idx) * sliceDeg)
            let a1 = Angle.degrees(topStartDeg + Double(idx + 1) * sliceDeg)
            Color.clear
                .frame(width: outerR * 2, height: outerR * 2)
                .liquidGlass(
                    in: WheelWedgeShape(startAngle: a0, endAngle: a1,
                                        innerRadius: innerR + 2, outerRadius: outerR - 2),
                    tint: Color.accentColor.opacity(0.55),
                    elevated: false
                )
                .transition(.opacity)
        }
    }

    private var dividers: some View {
        let c: CGFloat = Self.canvas / 2
        let r0: CGFloat = innerR + 2
        let r1: CGFloat = outerR - 2
        let slice: Double = sliceDeg
        let start: Double = topStartDeg
        let n: Int = count
        return Path { p in
            for i in 0..<n {
                let deg: Double = start + Double(i) * slice
                let a: CGFloat = CGFloat(deg * Double.pi / 180.0)
                let ca: CGFloat = cos(a)
                let sa: CGFloat = sin(a)
                p.move(to: CGPoint(x: c + ca * r0, y: c + sa * r0))
                p.addLine(to: CGPoint(x: c + ca * r1, y: c + sa * r1))
            }
        }
        .stroke(Color.primary.opacity(0.10), lineWidth: 0.75)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var icons: some View {
        ZStack {
            ForEach(Array(model.actions.enumerated()), id: \.element.id) { idx, action in
                let midDeg = topStartDeg + (Double(idx) + 0.5) * sliceDeg
                let rad = midDeg * .pi / 180.0
                let isSel = model.selectedIndex == idx
                let ringR = (innerR + outerR) / 2

                iconView(action)
                    .shadow(color: .black.opacity(0.2), radius: 1.5, y: 1)
                    .scaleEffect(isSel ? 1.18 : 1.0)
                    .offset(x: cos(rad) * ringR, y: sin(rad) * ringR)
                    .animation(reduceMotion ? nil : .spring(response: 0.2, dampingFraction: 0.75), value: isSel)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(action.title)
                    .accessibilityAddTraits(.isButton)
                    .accessibilityAction { onSelect(action) }
            }
        }
        .allowsHitTesting(false)
    }

    @ViewBuilder
    private func iconView(_ action: WheelAction) -> some View {
        if let img = action.appIcon {
            Image(nsImage: img)
                .resizable()
                .interpolation(.high)
                .aspectRatio(contentMode: .fit)
                .frame(width: 30, height: 30)
        } else {
            Image(systemName: action.symbol)
                .font(.title2.weight(.semibold))
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(.primary)
                .frame(width: 30, height: 30)
        }
    }

    private var hub: some View {
        VStack(spacing: 2) {
            Text(centerTitle)
                .font(.subheadline.weight(.semibold))
                .multilineTextAlignment(.center)
                .lineLimit(2)
            if let sub = centerSubtitle {
                Text(sub)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
        }
        .padding(.horizontal, 10)
        .frame(width: (innerR - 6) * 2, height: (innerR - 6) * 2)
        .liquidGlass(in: Circle(), tint: model.selectedIndex != nil ? Color.accentColor.opacity(0.25) : nil)
        .animation(reduceMotion ? nil : .smooth(duration: 0.15), value: model.selectedIndex)
    }
}

final class WheelOverlay {
    static let shared = WheelOverlay()
    private var panel: NSPanel?
    private let model = WheelModel()
    private var keyMonitor: Any?
    private var localMouseMonitor: Any?
    private var globalMouseMonitor: Any?

    func show(at screenPoint: NSPoint, targetURL: URL?) {
        DispatchQueue.main.async {
            self.model.actions = WheelActionStore.shared.actions
            self.model.targetURL = targetURL
            self.model.selectedIndex = nil

            let side = RadialWheelView.canvas
            if self.panel == nil {
                let size = NSSize(width: side, height: side)
                let p = NSPanel(contentRect: NSRect(origin: .zero, size: size),
                                styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
                p.level = .statusBar
                p.isOpaque = false
                p.backgroundColor = .clear
                p.hasShadow = false
                p.acceptsMouseMovedEvents = true
                p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]

                let view = RadialWheelView(model: self.model) { action in
                    let url = self.model.targetURL
                    Engine.shared.wheelActive = false
                    FinderHelper.execute(action, on: url)
                }
                let host = NSHostingView(rootView: view)
                host.frame = NSRect(origin: .zero, size: size)
                p.contentView = host
                self.panel = p
            }

            var origin = NSPoint(x: screenPoint.x - side / 2, y: screenPoint.y - side / 2)
            if let f = NSScreen.main?.visibleFrame {
                origin.x = max(f.minX + 10, min(f.maxX - side - 10, origin.x))
                origin.y = max(f.minY + 10, min(f.maxY - side - 10, origin.y))
            }
            self.panel?.setFrameOrigin(origin)
            self.panel?.orderFrontRegardless()
            DispatchQueue.main.async { self.model.isPresented = true }

            if self.keyMonitor == nil {
                self.keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { ev in
                    if ev.keyCode == 53 {
                        Engine.shared.wheelActive = false
                        return nil
                    }
                    return ev
                }
            }
            if self.localMouseMonitor == nil {
                self.localMouseMonitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] ev in
                    if let p = self?.panel, !p.frame.contains(NSEvent.mouseLocation) {
                        Engine.shared.wheelActive = false
                    }
                    return ev
                }
            }
            if self.globalMouseMonitor == nil {
                self.globalMouseMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
                    if let p = self?.panel, !p.frame.contains(NSEvent.mouseLocation) {
                        Engine.shared.wheelActive = false
                    }
                }
            }
        }
    }

    func hide() {
        DispatchQueue.main.async {
            if let km = self.keyMonitor {
                NSEvent.removeMonitor(km)
                self.keyMonitor = nil
            }
            if let lm = self.localMouseMonitor {
                NSEvent.removeMonitor(lm)
                self.localMouseMonitor = nil
            }
            if let gm = self.globalMouseMonitor {
                NSEvent.removeMonitor(gm)
                self.globalMouseMonitor = nil
            }
            self.model.isPresented = false
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                if !self.model.isPresented { self.panel?.orderOut(nil) }
            }
        }
    }

    func updateTrackpadSelection(dx: Float, dy: Float) {
        DispatchQueue.main.async {
            let current = self.model.selectedIndex
            let r = hypot(dx, dy)
            if r < (current == nil ? 0.06 : 0.04) {
                if current != nil { self.model.selectedIndex = nil }
                return
            }
            let count = max(1, self.model.actions.count)
            let sliceDeg = 360.0 / Double(count)
            let topStartDeg = -90.0 - sliceDeg / 2.0
            let deg = Double(atan2f(-dy, dx)) * 180.0 / .pi
            var rel = deg - topStartDeg
            while rel < 0 { rel += 360.0 }
            while rel >= 360.0 { rel -= 360.0 }
            let raw = min(count - 1, max(0, Int(rel / sliceDeg)))

            if let cur = current, cur != raw {
                let center = (Double(cur) + 0.5) * sliceDeg
                var diff = abs(rel - center)
                if diff > 180 { diff = 360 - diff }
                if diff < sliceDeg * 0.5 + sliceDeg * 0.15 { return }
            }
            if raw != current { self.model.selectedIndex = raw }
        }
    }

    func executeSelectedAndClose() {
        DispatchQueue.main.async {
            let url = self.model.targetURL
            if let idx = self.model.selectedIndex, idx >= 0 && idx < self.model.actions.count {
                let action = self.model.actions[idx]
                Engine.shared.wheelActive = false
                FinderHelper.execute(action, on: url)
            } else {
                Engine.shared.wheelActive = false
            }
        }
    }
}
