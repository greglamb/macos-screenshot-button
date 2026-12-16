import SwiftUI

struct SettingsView: View {
    @Bindable var viewModel: HotkeySettingsViewModel
    @Bindable var saveFolderViewModel: SaveFolderViewModel

    var body: some View {
        Form {
            Section("Capture Hotkey") {
                LabeledContent("Shortcut") {
                    HStack {
                        Button(recorderLabel) {
                            if viewModel.isRecording {
                                viewModel.cancelRecording()
                            } else {
                                viewModel.beginRecording()
                            }
                        }
                        .accessibilityLabel("Capture hotkey")

                        Button("Clear") { viewModel.setBinding(nil) }
                            .disabled(viewModel.binding == nil || viewModel.isRecording)
                            .accessibilityLabel("Clear capture hotkey")
                    }
                }

                if viewModel.isRecording {
                    Text(viewModel.recordingHint ?? "Esc cancels. Delete clears the shortcut.")
                        .font(.caption)
                        .foregroundStyle(viewModel.recordingHint == nil ? .secondary : .primary)
                }

                Picker("Action", selection: actionBinding) {
                    ForEach(HotkeyAction.all, id: \.self) { action in
                        Text(action.label).tag(action)
                    }
                }
                .pickerStyle(.menu)
                .accessibilityLabel("Hotkey action")

                Toggle(isOn: freezesScreenBinding) {
                    Text("Freeze Screen")
                    Text(
                        "Captures from a still picture, so open menus are included. The display under the pointer looks paused until you capture or press Esc."
                    )
                }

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
                        .disabled(saveFolderViewModel.isChoosing)
                        .accessibilityLabel("Choose save folder")
                    }
                }

                Text(#"Where "to Folder" captures are saved."#)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section {
                if !viewModel.freezesScreen {
                    Text("The shortcut also reaches whatever app you are using, so pick a combination that app does not already take.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Text(#"Function keys work on their own. macOS may map F1–F12 to media keys — hold Fn, or turn on standard function keys in System Settings → Keyboard."#)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .frame(width: 480, height: 450)
        // Settings can be dismissed mid-recording; leaving the local event
        // monitor installed would keep swallowing key presses.
        .onDisappear { viewModel.cancelRecording() }
    }

    private var recorderLabel: String {
        if viewModel.isRecording { return "Type a shortcut…" }
        return viewModel.binding?.label ?? "Record Shortcut"
    }

    private var actionBinding: Binding<HotkeyAction> {
        Binding(
            get: { viewModel.action },
            set: { viewModel.setAction($0) }
        )
    }

    private var freezesScreenBinding: Binding<Bool> {
        Binding(
            get: { viewModel.freezesScreen },
            set: { viewModel.setFreezesScreen($0) }
        )
    }
}
