import ScrechKit
import ASC

struct ActionCard: View {
    @State private var vm = ActionVM()
    @EnvironmentObject private var store: ValueStore
    
    private let action: CiBuildAction
    
    init(_ action: CiBuildAction) {
        self.action = action
    }
    
    var body: some View {
        NavigationLink {
            ActionDetails()
                .environment(vm)
        } label: {
            VStack(alignment: .leading, spacing: 5) {
                Text(action.attributes?.name ?? "-")
                    .semibold()
                    .padding(.bottom, 2)
                
                ActionProgressView(action)

                if vm.artifacts.count > 0 {
                    Text("\(vm.artifacts.count) Artifacts")
                }
                
                if let errors = vm.errorCount, errors > 0 {
                    Text("\(errors) Errors")
                }
                
                if let warnings = vm.warningCount, warnings > 0 {
                    Text("⚠️ \(warnings) Warnings")
                }
                
                if let analyzerWarnings = vm.analyzerWarningCount, analyzerWarnings > 0 {
                    Text("⚠️ \(analyzerWarnings) Analyzer Warnings")
                }
                
                if let testFailures = vm.testFailureCount, testFailures > 0 {
                    Text("⛔️ \(testFailures) Test Failures")
                }
            }
            .animation(.default, value: vm.errorCount)
            .animation(.default, value: vm.warningCount)
            .animation(.default, value: vm.analyzerWarningCount)
            .animation(.default, value: vm.testFailureCount)
        }
        .task {
            load()
        }
        .onChange(of: action.attributes?.completionStatus) {
            load()
        }
        .onChange(of: store.connectAccount?.id) {
            vm.reset()
            load()
        }
        .onChange(of: store.connectRefreshToken) {
            vm.reset()
            load()
        }
        .contextMenu {
            Button {
                Pasteboard.copy(action.id)
            } label: {
                Text("Copy action id")
                
                Text(action.id)
                
                Image(systemName: "hammer.fill")
            }
        }
    }

    private func load() {
        let actionID = action.id

        Task {
            guard !store.connectDemoMode else { return }

            async let issues: () = vm.buildIssues(actionID, store: store)
            async let artifacts: () = vm.buildArtifacts(actionID, store: store)

            _ = try? await (issues, artifacts)
        }
    }
}
