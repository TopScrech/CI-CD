import ScrechKit

struct CoolifyEnvironmentVariablesView: View {
    let appUUID: String
    @EnvironmentObject private var store: ValueStore
    @State private var vm = CoolifyEnvironmentVariablesVM()
    @State private var editor: CoolifyEnvironmentVariableDraft?

    var body: some View {
        List {
            if let error = vm.error {
                Section {
                    Text(error)
                        .foregroundStyle(.red)

                    Button("Retry", systemImage: "arrow.clockwise") {
                        Task { await vm.load(appUUID, store: store) }
                    }
                }
            }

            Section {
                if vm.isLoading && vm.variables.isEmpty {
                    ProgressView("Loading environment variables")
                } else if vm.filteredVariables.isEmpty {
                    ContentUnavailableView(
                        vm.search.isEmpty ? "No environment variables" : "No matching variables",
                        systemImage: "list.bullet.rectangle"
                    )
                } else {
                    ForEach(vm.filteredVariables) { variable in
                        Button {
                            vm.error = nil
                            editor = CoolifyEnvironmentVariableDraft(variable)
                        } label: {
                            CoolifyEnvironmentVariableRowView(variable: variable)
                                .foregroundStyle(.primary)
                        }
                    }
                }
            } footer: {
                Text("Redeploy the app after changing environment variables to apply them")
            }
        }
        .navigationTitle("Environment variables")
        .searchable(text: $vm.search, prompt: "Search variable names")
        .toolbar {
            Button("Add variable", systemImage: "plus") {
                vm.error = nil
                editor = CoolifyEnvironmentVariableDraft()
            }
            .disabled(vm.isLoading || vm.isSaving || vm.account == nil || vm.account != store.coolifyAccount)
        }
        .refreshable { await vm.load(appUUID, store: store) }
        .task(id: appUUID) { await vm.load(appUUID, store: store) }
        .onChange(of: store.coolifyAccount) {
            editor = nil
            Task { await vm.load(appUUID, store: store) }
        }
        .sheet(item: $editor) {
            CoolifyEnvironmentVariableEditorView(appUUID: appUUID, account: vm.account, draft: $0)
                .environment(vm)
        }
    }
}
