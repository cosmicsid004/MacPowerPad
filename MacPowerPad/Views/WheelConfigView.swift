import Cocoa
import SwiftUI
import UniformTypeIdentifiers
import Combine

final class WheelConfigModel: ObservableObject {
    @Published var confirmReset = false
}

struct WheelConfigView: View {
    @ObservedObject var store = WheelActionStore.shared
    @ObservedObject private var configModel = WheelConfigModel()

    var body: some View {
        List {
            Section {
                ForEach(store.actions) { action in
                    row(action)
                }
                .onMove { store.move(from: $0, to: $1) }
            } header: {
                Text("Drag to reorder. Actions are placed clockwise from the top.")
                    .textCase(nil)
            }
        }
        .listStyle(.inset)
        .safeAreaInset(edge: .bottom, spacing: 0) { actionBar }
        .frame(width: 520, height: 440)
        .confirmationDialog("Reset Action Wheel?", isPresented: $configModel.confirmReset, titleVisibility: .visible) {
            Button("Reset to Defaults", role: .destructive) { store.resetDefaults() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Your custom actions will be replaced with the defaults.")
        }
    }

    private func row(_ action: WheelAction) -> some View {
        HStack(spacing: 12) {
            Group {
                if let icon = action.appIcon {
                    Image(nsImage: icon).resizable()
                } else {
                    Image(systemName: action.symbol)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .foregroundStyle(.secondary)
                        .padding(3)
                }
            }
            .frame(width: 28, height: 28)
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text(action.title)
                Text(action.subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            Spacer()
            Button(role: .destructive) {
                store.remove(id: action.id)
            } label: {
                Image(systemName: "trash")
            }
            .buttonStyle(.borderless)
            .foregroundStyle(.secondary)
            .disabled(store.actions.count <= 1)
            .help(store.actions.count <= 1 ? "The wheel needs at least one action" : "Remove Action")
            .accessibilityLabel("Remove \(action.title)")
        }
        .padding(.vertical, 3)
        .contextMenu {
            Button("Remove Action", role: .destructive) { store.remove(id: action.id) }
                .disabled(store.actions.count <= 1)
        }
    }

    /// Floating Liquid Glass bar; list content scrolls underneath it.
    private var actionBar: some View {
        HStack(spacing: 10) {
            Button(action: chooseApp) {
                Label("Add App…", systemImage: "plus.app")
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.capsule)

            Menu {
                Button {
                    store.addBuiltIn(.airDrop)
                } label: {
                    Label("AirDrop", systemImage: "dot.radiowaves.left.and.right")
                }
                Button {
                    store.addBuiltIn(.compress)
                } label: {
                    Label("Compress (.zip)", systemImage: "doc.zipper")
                }
            } label: {
                Label("Add Built-in", systemImage: "square.grid.2x2")
            }
            .menuStyle(.button)
            .buttonStyle(.bordered)
            .buttonBorderShape(.capsule)
            .fixedSize()

            Spacer(minLength: 8)

            Button("Reset Defaults") { configModel.confirmReset = true }
                .buttonStyle(.bordered)
                .buttonBorderShape(.capsule)
        }
        .controlSize(.large)
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .liquidGlass(in: Capsule())
        .padding(.horizontal, 16)
        .padding(.bottom, 14)
    }

    private func chooseApp() {
        let panel = NSOpenPanel()
        panel.title = "Choose an App"
        panel.message = "Choose an app to add to the Action Wheel."
        panel.prompt = "Add"
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowedContentTypes = [.application]
        panel.begin { resp in
            guard resp == .OK, let url = panel.url else { return }
            store.addApp(url: url)
        }
    }
}

/// Kept for call-site compatibility. Opens the Action Wheel tab of the Settings window.
final class WheelConfigController {
    static let shared = WheelConfigController()
    func show() { SettingsController.shared.show(tab: .wheel) }
}
