import Cocoa
import SwiftUI
import UniformTypeIdentifiers

struct ShortcutConfigView: View {
    @ObservedObject var store = ShortcutStore.shared
    @StateObject private var configModel = ShortcutConfigModel()   // was @ObservedObject: reset on every re-render
    private let letters = (UnicodeScalar("A").value...UnicodeScalar("Z").value).map { String(UnicodeScalar($0)!) }

    var body: some View {
        Group {
            if store.mappings.isEmpty {
                ContentUnavailableView {
                    Label("No Shortcuts", systemImage: "scribble.variable")
                } description: {
                    Text("Choose a letter below and assign an app to launch it from the Scribble Pad.")
                }
            } else {
                List {
                    Section {
                        ForEach(store.mappings.keys.sorted(), id: \.self) { letter in
                            row(letter)
                        }
                    } header: {
                        Text("Draw a letter on the Scribble Pad to open its app.")
                            .textCase(nil)
                    }
                }
                .listStyle(.inset)
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) { addBar }
        .frame(width: 520, height: 440)
    }

    private func row(_ letter: String) -> some View {
        let path = store.mappings[letter] ?? ""
        let exists = FileManager.default.fileExists(atPath: path)
        return HStack(spacing: 12) {
            KeyCap(text: letter)
            Image(nsImage: NSWorkspace.shared.icon(forFile: path))
                .resizable()
                .frame(width: 28, height: 28)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(store.appName(for: path))
                Text(exists ? path : "App not found – choose a new one")
                    .font(.caption)
                    .foregroundStyle(exists ? Color.secondary : Color.red)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            Spacer()
            Button(role: .destructive) {
                store.remove(letter: letter)
            } label: {
                Image(systemName: "trash")
            }
            .buttonStyle(.borderless)
            .foregroundStyle(.secondary)
            .help("Remove Shortcut")
            .accessibilityLabel("Remove shortcut for \(letter)")
        }
        .padding(.vertical, 3)
        .contextMenu {
            Button("Remove Shortcut", role: .destructive) { store.remove(letter: letter) }
        }
    }

    /// Floating Liquid Glass bar; list content scrolls underneath it.
    private var addBar: some View {
        HStack(spacing: 12) {
            Picker("Letter", selection: $configModel.selectedLetter) {
                ForEach(letters, id: \.self) { Text($0).tag($0) }
            }
            .pickerStyle(.menu)
            .fixedSize()

            Spacer()

            Button(action: chooseApp) {
                Label("Assign App…", systemImage: "plus.app")
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.capsule)
            .controlSize(.large)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 10)
        .liquidGlass(in: Capsule())
        .padding(.horizontal, 16)
        .padding(.bottom, 14)
    }

    private func chooseApp() {
        let letter = configModel.selectedLetter
        let panel = NSOpenPanel()
        panel.title = "Choose an App"
        panel.message = "Choose the app to open when you draw “\(letter)”."
        panel.prompt = "Assign"
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowedContentTypes = [.application]
        panel.begin { resp in
            guard resp == .OK, let url = panel.url else { return }
            store.set(letter: letter, appPath: url.path)
        }
    }
}

/// Kept for call-site compatibility (the Scribble Pad's “Shortcuts” button).
/// Opens the Scribble tab of the single Settings window instead of a duplicate window.
final class ShortcutConfigController {
    static let shared = ShortcutConfigController()
    func show() { SettingsController.shared.show(tab: .shortcuts) }
}
