import Foundation
import OSLog
import ASC

@Observable
final class BuildVM {
    private(set) var actions: [CiBuildAction] = []
    private(set) var errorMessage: String?

    func duration(of build: CiBuildRun, now: Date) -> Duration? {
        guard let attributes = build.attributes, let start = attributes.startedDate else { return nil }
        guard let end = attributes.finishedDate ?? (attributes.executionProgress == .running ? now : nil),
              end >= start else { return nil }
        return .seconds(end.timeIntervalSince(start))
    }

    func reset() {
        actions = []
        errorMessage = nil
    }
    
    func startRebuild(
        of buildId: String,
        in workflowId: String,
        clean: Bool = false,
        store: ValueStore
    ) async throws -> CiBuildRun {
        guard let provider = try await provider(store: store) else {
            throw URLError(.userAuthenticationRequired)
        }
        
        let request = APIEndpoint
            .v1
            .ciBuildRuns
            .post(
                .init(data: .init(
                    type: .ciBuildRuns,
                    attributes: .init(
                        isClean: clean
                    ),
                    relationships: .init(
                        buildRun: .init(
                            data: .init(
                                type: .ciBuildRuns, id: buildId
                            )
                        ),
                        workflow: .init(
                            data: .init(
                                type: .ciWorkflows,
                                id: workflowId
                            )
                        )
                    )
                ))
            )
        
        let build = try await provider.request(request).data
        Logger().info("Started build \(build.id)")
        return build
    }
    
    func refresh(_ buildID: String, productVM: AppVM, store: ValueStore) async {
        guard !store.connectDemoMode else { return }
        
        do {
            try await productVM.refreshBuild(buildID, store: store)
            try await buildActions(buildID, store: store)
            errorMessage = nil
        } catch {
            guard !Task.isCancelled else { return }
            errorMessage = ConnectAPIError.message(for: error)
            Logger().error("Failed to refresh build: \(error)")
        }
    }
    
    private func buildActions(_ buildId: String, store: ValueStore) async throws {
        guard let provider = try await provider(store: store) else {
            return
        }
        
        let request = APIEndpoint
            .v1
            .ciBuildRuns
            .id(buildId)
            .actions
            .get()
        
        var fetchedActions: [CiBuildAction] = []
        for try await page in provider.paged(request) {
            fetchedActions.append(contentsOf: page.data)
        }
        try Task.checkCancellation()
        actions = fetchedActions.sorted {
            $0.attributes?.name ?? "" < $1.attributes?.name ?? ""
        }
    }
}
