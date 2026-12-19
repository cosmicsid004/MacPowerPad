import SwiftUI

@available(macOS 26.0, *)
private func makeGlass(tint: Color?, interactive: Bool) -> Glass {
    var g: Glass = .regular
    if let tint { g = g.tint(tint) }
    if interactive { g = g.interactive() }
    return g
}

extension View {
    /// Liquid Glass on macOS 26+, a material-based approximation on earlier systems.
    /// Use it for the navigation/floating layer only (panels, HUDs, bars) – never for
    /// content, and never stack one glass surface on top of another.
    @ViewBuilder
    func liquidGlass<S: Shape>(in shape: S,
                               tint: Color? = nil,
                               interactive: Bool = false,
                               elevated: Bool = true) -> some View {
        if #available(macOS 26.0, *) {
            self.glassEffect(makeGlass(tint: tint, interactive: interactive), in: shape)
        } else {
            self.background(shape.fill(tint ?? .clear))
                .background(.ultraThinMaterial, in: shape)
                .overlay(shape.stroke(Color.primary.opacity(0.12), lineWidth: 0.5))
                .shadow(color: .black.opacity(elevated ? 0.18 : 0), radius: 10, y: 4)
        }
    }

    /// Native glass button styles (macOS 26+) with bordered fallbacks.
    /// Use these for controls that float over *content*, not inside a glass panel.
    @ViewBuilder
    func glassButton(prominent: Bool = false) -> some View {
        if #available(macOS 26.0, *) {
            if prominent { self.buttonStyle(.glassProminent) } else { self.buttonStyle(.glass) }
        } else {
            if prominent { self.buttonStyle(.borderedProminent) } else { self.buttonStyle(.bordered) }
        }
    }
}

/// Lets neighbouring glass shapes blend and morph together (macOS 26+).
struct GlassGroup<Content: View>: View {
    var spacing: CGFloat = 12
    @ViewBuilder var content: () -> Content

    var body: some View {
        if #available(macOS 26.0, *) {
            GlassEffectContainer(spacing: spacing) { content() }
        } else {
            content()
        }
    }
}

/// Flat, hover-aware button style for controls that sit *on* a glass surface.
/// Avoids glass-on-glass, which Apple's HIG explicitly discourages.
struct PanelButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        PanelButtonBody(configuration: configuration)
    }
}

private struct PanelButtonBody: View {
    let configuration: ButtonStyle.Configuration
    @State private var hovering = false
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        configuration.label
            .foregroundStyle(.secondary)
            .background(
                Capsule().fill(Color.primary.opacity(configuration.isPressed ? 0.16 : (hovering ? 0.09 : 0)))
            )
            .contentShape(Capsule())
            .onHover { hovering = $0 }
            .opacity(isEnabled ? 1 : 0.4)
    }
}

/// A small rounded "key" used for letters.
struct KeyCap: View {
    let text: String
    var size: CGFloat = 28

    var body: some View {
        Text(text)
            .font(.system(size: size * 0.55, weight: .semibold))
            .frame(width: size, height: size)
            .background(.quaternary, in: RoundedRectangle(cornerRadius: size * 0.28, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                    .strokeBorder(.separator, lineWidth: 0.5)
            )
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Letter \(text)")
    }
}

struct WheelRingShape: Shape {
    let innerRadius: CGFloat
    let outerRadius: CGFloat

    func path(in rect: CGRect) -> Path {
        let c = CGPoint(x: rect.midX, y: rect.midY)
        let outer = Path(ellipseIn: CGRect(x: c.x - outerRadius, y: c.y - outerRadius,
                                           width: outerRadius * 2, height: outerRadius * 2))
        let inner = Path(ellipseIn: CGRect(x: c.x - innerRadius, y: c.y - innerRadius,
                                           width: innerRadius * 2, height: innerRadius * 2))
        return outer.subtracting(inner)
    }
}

struct WheelWedgeShape: Shape {
    let startAngle: Angle
    let endAngle: Angle
    let innerRadius: CGFloat
    let outerRadius: CGFloat

    func path(in rect: CGRect) -> Path {
        let c = CGPoint(x: rect.midX, y: rect.midY)
        var p = Path()
        p.addArc(center: c, radius: innerRadius, startAngle: startAngle, endAngle: endAngle, clockwise: false)
        p.addArc(center: c, radius: outerRadius, startAngle: endAngle, endAngle: startAngle, clockwise: true)
        p.closeSubpath()
        return p
    }
}
