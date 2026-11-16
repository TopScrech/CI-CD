import ScrechKit

struct CoolifyEnvironmentVariableEditorView: View {
    let appUUID: String
    let account: CoolifyAccountSnapshot?
    @Bindable var draft: CoolifyEnvironmentVariableDraft
    @Environment(CoolifyEnvironmentVariablesVM.self) private var vm
    @EnvironmentObject private var store: ValueStore
    @Environment(\.dismiss) private var dismiss
    @State private var revealsValue = false
    @State private var confirmsDelete = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Name", text: $draft.key)
                        .autocorrectionDisabled()
                        .disabled(draft.original != nil)

                    if draft.hasHiddenValue {
                        Toggle("Replace hidden value", isOn: $draft.replacesHiddenValue)
                    }

                    if !draft.hasHiddenValue || draft.replacesHiddenValue {
                        Toggle("Show value", isOn: $revealsValue)

                        if revealsValue {
                            TextField("Value", text: $draft.value, axis: .vertical)
                                .autocorrectionDisabled()
                        } else {
                            SecureField("Value", text: $draft.value)
                                .autocorrectionDisabled()
                        }
                    }
                } footer: {
                    if draft.hasHiddenValue {
                        Text("Coolify did not return this value — enter a replacement to save changes")
                    } else {
                        Text("Names can contain letters, numbers, and underscores and cannot start with a number")
                    }
                }

                Section("Availability") {
                    Toggle("Build time", isOn: $draft.isBuildtime)
                    Toggle("Runtime", isOn: $draft.isRuntime)
                    Toggle("Preview deployments", isOn: $draft.isPreview)
                        .disabled(draft.original != nil)
                }

                Section {
                    Toggle("Literal value", isOn: $draft.isLiteral)
                    Toggle("Multiline value", isOn: $draft.isMultiline)
                    Toggle("Hide value after saving", isOn: $draft.isShownOnce)
                        .disabled(draft.original?.isShownOnce == true)
                } footer: {
                    Text("Hidden values cannot be read back from Coolify")
                }

                if let error = vm.error {
                    Section {
                        Text(error)
                            .foregroundStyle(.red)
                    }
                }

                if draft.original != nil {
                    Section {
                        Button("Delete variable", systemImage: "trash", role: .destructive) {
                            confirmsDelete = true
                        }
                    }
                }
            }
            .privacySensitive()
            .disabled(vm.isSaving)
            .navigationTitle(draft.original == nil ? "Add variable" : "Edit variable")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                        .privacySensitive()
            .disabled(vm.isSaving)
                }

                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", systemImage: "checkmark") {
                        Task {
                            if await vm.save(draft, appUUID: appUUID, expectedAccount: account, store: store) { dismiss() }
                        }
                    }
                    .disabled(!draft.isValid || vm.isSaving)
                }
            }
            .interactiveDismissDisabled(vm.isSaving)
            .confirmationDialog("Delete \(draft.key)?", isPresented: $confirmsDelete, titleVisibility: .visible) {
                Button("Delete variable", role: .destructive) {
                    Task {
                        if let variable = draft.original,
                           await vm.delete(variable, appUUID: appUUID, expectedAccount: account, store: store) {
                            dismiss()
                        }
                    }
                }
            } message: {
                Text("This removes the variable from Coolify")
            }
        }
    }
}
