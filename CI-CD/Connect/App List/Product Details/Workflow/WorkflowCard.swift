import ScrechKit
import ASC
import OSLog

struct WorkflowCard: View {
    @Environment(AppVM.self) private var vm
    @EnvironmentObject private var store: ValueStore
    
    @State private var renameVM = WorkflowRenameVM()
    @State private var isDeleting = false
    @State private var isConfirmingDelete = false
    @State private var isUpdating = false
    @State private var actionError = ActionErrorVM()

    private let workflow: CiWorkflow
    
    init(_ workflow: CiWorkflow) {
        self.workflow = workflow
    }
    
    private var iconColor: Color {
        if let isEnabled = workflow.attributes?.isEnabled {
            isEnabled ? .green : .red
        } else {
            .gray
        }
    }
    
    var body: some View {
        @Bindable var renameVM = renameVM

        VStack(alignment: .leading, spacing: 12) {
            Label {
                Text(workflow.attributes?.name ?? "")
                
                if let description = workflow.attributes?.description, !description.isEmpty {
                    Text(description)
                        .secondary()
                        .footnote()
                }
            } icon: {
                Image(systemName: "server.rack")
                    .bold()
                    .foregroundStyle(iconColor)
                    .frame(width: 30)
            }
            .foregroundStyle(.foreground)
            
            if let actions = workflow.attributes?.actions {
                ForEach(actions) {
                    WorkflowActionCard($0)
                }
            }
        }
        .contextMenu {
            AsyncButton("Start build", systemImage: "play") {
                await startBuild(clean: false)
            }
            
            AsyncButton("Start clean build", systemImage: "play") {
                await startBuild(clean: true)
            }

            Divider()

            Button("Rename", systemImage: "pencil") {
                renameVM.present(workflow)
            }
            .disabled(isDeleting || renameVM.isSaving)
            
            if let isEnabled = workflow.attributes?.isEnabled {
                AsyncButton(isEnabled ? "Disable" : "Enable", systemImage: isEnabled ? "pause.circle" : "checkmark.circle") {
                    await setEnabled(!isEnabled)
                }
                .disabled(isDeleting || isUpdating || renameVM.isSaving)
            }
            
            Button("Delete", systemImage: "trash", role: .destructive) {
                isConfirmingDelete = true
            }
            .disabled(isDeleting || renameVM.isSaving)
        }
        .alert("Rename workflow", isPresented: $renameVM.isPresented) {
            TextField("Name", text: $renameVM.name)
            TextField("Description", text: $renameVM.description)

            Button("Cancel", role: .cancel) {}

            Button("Save") {
                Task {
                    await renameVM.save(workflow, appVM: vm, store: store)
                }
            }
            .disabled(!renameVM.canSave)
        }
        .alert("Could not rename workflow", isPresented: $renameVM.showError) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(renameVM.errorMessage)
        }
        .alert("Delete \(workflow.attributes?.name ?? "")?", isPresented: $isConfirmingDelete) {
            Button("Cancel", role: .cancel) {}
            
            AsyncButton("Delete", role: .destructive, action: deleteWorkflow)
        } message: {
            Text("This deletes the workflow from Xcode Cloud and cannot be undone")
        }
        .actionErrorAlert(actionError)
    }
    
    private func deleteWorkflow() async {
        guard !isDeleting else { return }
        isDeleting = true
        defer { isDeleting = false }

        do {
            try await vm.deleteWorkflow(workflow.id, store: store)
        } catch {
            actionError.present(String(localized: "Could not delete workflow"), message: ConnectAPIError.message(for: error))
        }
    }
    
    private func setEnabled(_ isEnabled: Bool) async {
        guard !isUpdating else { return }
        isUpdating = true
        defer { isUpdating = false }
        
        do {
            try await vm.setWorkflow(workflow, isEnabled: isEnabled, store: store)
        } catch {
            Logger().error("Failed to update workflow: \(error)")
            actionError.present(String(localized: "Could not update workflow"), message: ConnectAPIError.message(for: error))
        }
    }

    private func startBuild(clean: Bool) async {
        if store.connectDemoMode {
            if let build = vm.builds.first {
                vm.builds.append(build)
            }
            return
        }
        
        do {
            try await vm.startBuild(workflow.id, clean: clean, store: store)
        } catch {
            Logger().error("Failed to start build: \(error)")
            actionError.present(String(localized: "Could not start build"), message: ConnectAPIError.message(for: error))
        }
    }
}

#Preview {
    List {
        WorkflowCard(CiWorkflow.preview)
    }
    .darkSchemePreferred()
    .environmentObject(ValueStore())
    .environment(AppVM())
}
