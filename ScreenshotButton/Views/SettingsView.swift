import SwiftUI

struct SettingsView: View {
    @Bindable var viewModel: HotkeySettingsViewModel
    @Bindable var saveFolderViewModel: SaveFolderViewModel

    var body: some View {
        Form {
            Section("Capture Hotkey") {
                Picker("Hotkey", selection: bindingForPicker) {
                    Text("None").tag(HotkeyBinding?.none)
                    ForEach(HotkeyBinding.allFKeys, id: \.self) { key in
                        Text(key.label).tag(HotkeyBinding?.some(key))
                    }
                }
                .pickerStyle(.menu)
                .accessibilityLabel("Capture hotkey")

                Picker("Action", selection: actionBinding) {
                    ForEach(HotkeyAction.all, id: \.self) { action in
                        Text(action.label).tag(action)
                    }
                }
                .pickerStyle(.menu)
                .accessibilityLabel("Hotkey action")

                if viewModel.permissionDenied {
                    LabeledContent {
                        Button("Open Settings") {
                            viewModel.openAccessibilitySettings()
                        }
                    } label: {
                        Text("Accessibility is required for global hotkeys.")
                            .foregroundStyle(.secondary)
                    }
                }
            }

            Section("Saving") {
                LabeledContent("Save Folder") {
                    HStack {
                        Text(saveFolderViewModel.folderDisplayName)
                            .foregroundStyle(.secondary)
                        Button("Choose…") {
                            Task { await saveFolderViewModel.choose() }
                        }
                    }
                }
                .accessibilityLabel("Save folder")

                Text("Where \u{201C}to Folder\u{201D} captures are saved.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section {
                Text("Tip: macOS may map F1\u{2013}F12 to media keys. Hold Fn or enable F-keys-as-standard-keys in System Settings \u{2192} Keyboard.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .frame(width: 480, height: 340)
    }

    private var bindingForPicker: Binding<HotkeyBinding?> {
        Binding(
            get: { viewModel.binding },
            set: { viewModel.setBinding($0) }
        )
    }

    private var actionBinding: Binding<HotkeyAction> {
        Binding(
            get: { viewModel.action },
            set: { viewModel.setAction($0) }
        )
    }
}
