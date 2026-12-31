import Foundation
import OSLog
import ASC

private let logger = Logger(subsystem: "dev.topscrech.CI-CD", category: "AppVM")

@Observable
final class AppVM {
    var builds: [CiBuildRun] = [] {
        didSet {
            guard let latestBuildCache else { return }
            cachedLatestBuild = builds.max { ($0.attributes?.number ?? -1) < ($1.attributes?.number ?? -1) }
            do {
                try latestBuildCache.save(cachedLatestBuild)
            } catch {
                logger.error("Failed to cache latest build: \(error)")
            }
        }
    }
    private var betaStatesByBuildID: [String: [ExternalBetaState]] = [:]
    var latestBuildBetaStates: [ExternalBetaState] {
        guard let latestBuild else { return [] }
        return betaStatesByBuildID[latestBuild.id] ?? []
    }

    private var cachedLatestBuild: CiBuildRun?
    private var latestBuildCache: ProductLatestBuildCache?
    var latestBuild: CiBuildRun? {
        builds.max { ($0.attributes?.number ?? -1) < ($1.attributes?.number ?? -1) } ?? cachedLatestBuild
    }

    private(set) var buildsError: String?
    private(set) var workflowsError: String?
    private(set) var loadMoreBuildsError: String?
    private(set) var isLoadingMoreBuilds = false
    private var nextBuildsURL: String?
    private var loadedBuildPages = 1
    private var latestBuildsRequestID = UUID()

    var hasMoreBuilds: Bool {
        nextBuildsURL != nil
    }

    var hasActiveBuild: Bool {
        latestBuild?.isActive == true || builds.contains(where: \.isActive)
    }

    var workflows: [CiWorkflow] = []
    var primaryRepos: [ScmRepository] = []
    var additionalRepos: [ScmRepository] = []
    var versions: [AppStoreVersion] = []
    
    var iconURL: String?
    
    func appBuilds(_ appId: String, store: ValueStore) async throws {
        guard let accountID = store.connectAccount?.id, !store.connectDemoMode else {
            iconURL = nil
            return
        }

        let cacheKey = "connect.iconURL.\(accountID).\(appId)"
        iconURL = UserDefaults.standard.string(forKey: cacheKey)

        guard let provider = try await provider(store: store) else {
            return
        }

        do {
            let builds = try await provider.request(
                APIEndpoint.v1.apps.id(appId).builds.get()
            )
            try Task.checkCancellation()

            guard let buildID = builds.data.first?.id else {
                return
            }

            let icons = try await provider.request(
                APIEndpoint.v1.builds.id(buildID).icons.get()
            ).data
            try Task.checkCancellation()

            guard
                store.connectAccount?.id == accountID,
                let appStoreIcon = icons.first(where: { $0.attributes?.iconType == .appStore }),
                let urlTemplate = appStoreIcon.attributes?.iconAsset?.templateURL
            else {
                return
            }

            let url = urlTemplate
                .replacing("{w}", with: "1024")
                .replacing("{h}", with: "1024")
                .replacing("{f}", with: "png")

            UserDefaults.standard.set(url, forKey: cacheKey)
            iconURL = url
        } catch is CancellationError {
            return
        } catch {
            logger.error("Failed to refresh app icon: \(error)")
        }
    }

    func fetchWorkflows(_ id: String, store: ValueStore) async throws {
        guard
            let provider = try await provider(store: store)
        else {
            return
        }
        
        let request = APIEndpoint.v1
            .ciProducts
            .id(id)
            .workflows
            .get()
        
        do {
            workflows = try await provider.request(request).data
            workflowsError = nil
        } catch {
            workflowsError = ConnectAPIError.message(for: error)
            logger.error("Failed to fetch workflows: \(error)")
        }
    }
    
    func fetchWorkflow(_ id: String, store: ValueStore) async throws -> CiWorkflow {
        if store.connectDemoMode {
            guard let workflow = workflows.first(where: { $0.id == id }) else {
                throw URLError(.resourceUnavailable)
            }
            return workflow
        }

        guard let provider = try await provider(store: store) else {
            throw URLError(.userAuthenticationRequired)
        }

        let workflow = try await provider.request(APIEndpoint.v1.ciWorkflows.id(id).get(parameters: .init(include: [.xcodeVersion, .macOsVersion]))).data
        if let index = workflows.firstIndex(where: { $0.id == id }) {
            workflows[index] = workflow
        }
        return workflow
    }

    func updateWorkflow(_ workflow: CiWorkflow, name: String, description: String, restrictEditing: Bool, isClean: Bool, xcodeVersionID: String?, macOSVersionID: String?, store: ValueStore) async throws {
        let updated: CiWorkflow

        if store.connectDemoMode {
            var draft = workflow
            if draft.attributes == nil {
                draft.attributes = .init()
            }
            draft.attributes?.name = name
            draft.attributes?.description = description
            draft.attributes?.isLockedForEditing = restrictEditing
            draft.attributes?.isClean = isClean
            if draft.relationships == nil {
                draft.relationships = .init()
            }
            if let xcodeVersionID {
                draft.relationships?.xcodeVersion = .init(data: .init(type: .ciXcodeVersions, id: xcodeVersionID))
            }
            if let macOSVersionID {
                draft.relationships?.macOsVersion = .init(data: .init(type: .ciMacOsVersions, id: macOSVersionID))
            }
            updated = draft
        } else {
            guard let provider = try await provider(store: store) else {
                throw URLError(.userAuthenticationRequired)
            }

            var relationships = CiWorkflowUpdateRequest.Data.Relationships()
            if let xcodeVersionID {
                relationships.xcodeVersion = .init(data: .init(type: .ciXcodeVersions, id: xcodeVersionID))
            }
            if let macOSVersionID {
                relationships.macOsVersion = .init(data: .init(type: .ciMacOsVersions, id: macOSVersionID))
            }

            updated = try await provider.request(
                APIEndpoint.v1.ciWorkflows.id(workflow.id).patch(
                    .init(data: .init(
                        type: .ciWorkflows,
                        id: workflow.id,
                        attributes: .init(
                            name: name,
                            description: description,
                            isLockedForEditing: restrictEditing,
                            isClean: isClean
                        ),
                        relationships: relationships
                    ))
                )
            ).data
        }

        if let index = workflows.firstIndex(where: { $0.id == workflow.id }) {
            workflows[index] = updated
        }
    }

    func renameWorkflow(_ workflow: CiWorkflow, name: String, description: String, store: ValueStore) async throws {
        let updated: CiWorkflow

        if store.connectDemoMode {
            var draft = workflows.first { $0.id == workflow.id } ?? workflow
            if draft.attributes == nil {
                draft.attributes = .init()
            }
            draft.attributes?.name = name
            draft.attributes?.description = description
            updated = draft
        } else {
            guard let provider = try await provider(store: store) else {
                throw URLError(.userAuthenticationRequired)
            }

            updated = try await provider.request(
                APIEndpoint.v1.ciWorkflows.id(workflow.id).patch(
                    .init(data: .init(
                        type: .ciWorkflows,
                        id: workflow.id,
                        attributes: .init(name: name, description: description)
                    ))
                )
            ).data
        }

        if let index = workflows.firstIndex(where: { $0.id == workflow.id }) {
            workflows[index] = updated
        }
    }

    func setWorkflow(_ workflow: CiWorkflow, isEnabled: Bool, store: ValueStore) async throws {
        if !store.connectDemoMode {
            guard let provider = try await provider(store: store) else {
                throw URLError(.userAuthenticationRequired)
            }

            _ = try await provider.request(
                APIEndpoint.v1.ciWorkflows.id(workflow.id).patch(
                    .init(data: .init(
                        type: .ciWorkflows,
                        id: workflow.id,
                        attributes: .init(isEnabled: isEnabled)
                    ))
                )
            )
        }

        if let index = workflows.firstIndex(where: { $0.id == workflow.id }) {
            workflows[index].attributes?.isEnabled = isEnabled
        }
    }

    func deleteWorkflow(_ id: String, store: ValueStore) async throws {
        if !store.connectDemoMode {
            guard let provider = try await provider(store: store) else {
                throw URLError(.userAuthenticationRequired)
            }

            try await provider.request(APIEndpoint.v1.ciWorkflows.id(id).delete)
        }

        workflows.removeAll { $0.id == id }
    }

    func restoreLatestBuild(_ productID: String, store: ValueStore) {
        let accountID = store.connectAccount?.id
        guard !store.connectDemoMode, let accountID else {
            latestBuildCache = nil
            cachedLatestBuild = nil
            betaStatesByBuildID = [:]
            builds = []
            nextBuildsURL = nil
            loadedBuildPages = 1
            loadMoreBuildsError = nil
            buildsError = nil
            return
        }
        guard latestBuildCache?.accountID != accountID || latestBuildCache?.productID != productID else { return }

        latestBuildCache = nil
        builds = []
        nextBuildsURL = nil
        loadedBuildPages = 1
        loadMoreBuildsError = nil
        buildsError = nil
        let cache = ProductLatestBuildCache(accountID: accountID, productID: productID)
        cachedLatestBuild = cache.load()
        betaStatesByBuildID = cache.loadBetaStates()
        latestBuildCache = cache
    }

    func fetchBuilds(_ id: String, store: ValueStore) async throws {
        restoreLatestBuild(id, store: store)
        guard let accountID = store.connectAccount?.id, !store.connectDemoMode else { return }
        let requestID = UUID()
        latestBuildsRequestID = requestID

        do {
            guard let provider = try await provider(store: store) else { return }
            var fetchedBuilds: [CiBuildRun] = []
            var nextURL: String?
            var pageCount = 0
            let requestedPages = loadedBuildPages
            // Older pages can also contain builds that are still running
            for try await page in provider.paged(buildsRequest(id)) {
                fetchedBuilds.append(contentsOf: page.data)
                nextURL = page.links.next
                pageCount += 1
                if pageCount >= requestedPages { break }
            }
            try Task.checkCancellation()
            guard latestBuildsRequestID == requestID, store.connectAccount?.id == accountID, !store.connectDemoMode,
                  latestBuildCache?.productID == id else { return }
            // A build that was just started may be missing from the list at first
            let newestNumber = fetchedBuilds.compactMap(\.attributes?.number).max() ?? -1
            let startedBuilds = builds.reversed().filter { ($0.attributes?.number ?? -1) > newestNumber }
            let merged = PageMerge(
                refreshed: startedBuilds + fetchedBuilds,
                // Every opened page was reloaded, unless another one is arriving
                existing: isLoadingMoreBuilds || loadedBuildPages > requestedPages ? builds.reversed() : [],
                hasMore: nextURL != nil
            )
            if !merged.keptOlderItems {
                nextBuildsURL = nextURL
                loadedBuildPages = max(pageCount, 1)
            }
            builds = sorted(merged.items)
            buildsError = nil

            guard let build = latestBuild else { return }
            do {
                let betaRequest = APIEndpoint.v1.ciBuildRuns.id(build.id).builds.get(
                    parameters: .init(include: [.buildBetaDetail])
                )
                var states: [ExternalBetaState] = []
                for try await page in provider.paged(betaRequest) {
                    var includedStates: [String: ExternalBetaState] = [:]
                    for item in page.included ?? [] {
                        if case .buildBetaDetail(let detail) = item,
                           let state = detail.attributes?.externalBuildState {
                            includedStates[detail.id] = state
                        }
                    }
                    for uploadedBuild in page.data {
                        let detailID = uploadedBuild.relationships?.buildBetaDetail?.data?.id ?? uploadedBuild.id
                        if let state = includedStates[detailID] {
                            states.append(state)
                        } else {
                            // Xcode Cloud can return empty included details even when the direct endpoint has review state
                            let detail = try await provider.request(
                                APIEndpoint.v1.builds.id(uploadedBuild.id).buildBetaDetail.get()
                            ).data
                            if let state = detail.attributes?.externalBuildState {
                                states.append(state)
                            }
                        }
                    }
                }
                try Task.checkCancellation()
                guard store.connectAccount?.id == accountID, !store.connectDemoMode,
                      latestBuildCache?.productID == id, latestBuild?.id == build.id else { return }
                betaStatesByBuildID = [build.id: states]
                try latestBuildCache?.saveBetaStates(states, for: build.id)
            } catch is CancellationError {
                return
            } catch {
                logger.error("Failed to refresh latest build beta review state: \(error)")
            }
        } catch is CancellationError {
            return
        } catch {
            guard !Task.isCancelled, latestBuildsRequestID == requestID, store.connectAccount?.id == accountID else { return }
            buildsError = ConnectAPIError.message(for: error)
            logger.error("Failed to fetch builds: \(error)")
        }
    }

    func loadMoreBuilds(_ productID: String, store: ValueStore) async {
        guard !isLoadingMoreBuilds, let nextURL = nextBuildsURL,
              let accountID = store.connectAccount?.id, !store.connectDemoMode else { return }
        isLoadingMoreBuilds = true
        loadMoreBuildsError = nil
        defer { isLoadingMoreBuilds = false }

        do {
            guard let provider = try await provider(store: store) else { return }
            let currentPage = CiBuildRunsResponse(data: [], links: .init(this: nextURL, next: nextURL))
            let page = try await provider.request(buildsRequest(productID), pageAfter: currentPage)
            // A refresh may have restarted pagination in the meantime
            guard store.connectAccount?.id == accountID, latestBuildCache?.productID == productID,
                  nextBuildsURL == nextURL else { return }
            nextBuildsURL = page?.links.next
            loadedBuildPages += 1
            if let page {
                builds = sorted(PageMerge.appending(page.data, to: builds))
            }
        } catch {
            guard store.connectAccount?.id == accountID else { return }
            loadMoreBuildsError = ConnectAPIError.message(for: error)
            logger.error("Failed to load more builds: \(error)")
        }
    }

    /// Updates a single build, so its details stay current without reloading the list
    func refreshBuild(_ id: String, store: ValueStore) async throws {
        guard let accountID = store.connectAccount?.id, !store.connectDemoMode,
              let provider = try await provider(store: store) else { return }

        let build = try await provider.request(
            APIEndpoint.v1.ciBuildRuns.id(id).get(parameters: .init(include: [.workflow]))
        ).data
        try Task.checkCancellation()
        guard store.connectAccount?.id == accountID, !store.connectDemoMode else { return }
        insertBuild(build)
    }

    func insertBuild(_ build: CiBuildRun) {
        if let index = builds.firstIndex(where: { $0.id == build.id }) {
            builds[index] = build
        } else {
            builds = sorted(builds + [build])
        }
    }

    nonisolated private func buildsRequest(_ productID: String) -> Request<CiBuildRunsResponse> {
        APIEndpoint.v1
            .ciProducts
            .id(productID)
            .buildRuns
            .get(
                parameters: .init(sort: [.minusnumber], include: [.workflow])
            )
    }

    private func sorted(_ builds: [CiBuildRun]) -> [CiBuildRun] {
        builds.sorted {
            ($0.attributes?.number ?? -1) < ($1.attributes?.number ?? -1)
        }
    }
    
    func startBuild(_ workflowId: String, clean: Bool = false, store: ValueStore) async throws {
        let accountID = store.connectAccount?.id
        let productID = latestBuildCache?.productID
        guard
            let provider = try await provider(store: store)
        else {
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
        guard store.connectAccount?.id == accountID, !store.connectDemoMode,
              latestBuildCache?.productID == productID else { return }
        insertBuild(build)
    }
    
    func restoreRepositories(_ productID: String, store: ValueStore) {
        guard let accountID = store.connectAccount?.id, !store.connectDemoMode else {
            primaryRepos = []
            additionalRepos = []
            return
        }

        let cache = ProductRepositoryCache(accountID: accountID, productID: productID)
        primaryRepos = cache.load(.primary) ?? []
        additionalRepos = cache.load(.additional) ?? []
    }

    func primaryRepositories(_ productId: String, store: ValueStore) async throws {
        guard let accountID = store.connectAccount?.id, !store.connectDemoMode else { return }
        let cache = ProductRepositoryCache(accountID: accountID, productID: productId)

        do {
            guard let provider = try await provider(store: store) else { return }
            let request = APIEndpoint.v1.ciProducts.id(productId).primaryRepositories.get()
            var repositories: [ScmRepository] = []
            for try await page in provider.paged(request) {
                repositories.append(contentsOf: page.data)
            }
            try Task.checkCancellation()
            guard store.connectAccount?.id == accountID, !store.connectDemoMode else { return }

            primaryRepos = repositories
            try cache.save(repositories, for: .primary)
        } catch is CancellationError {
            return
        } catch {
            logger.error("Failed to refresh primary repositories: \(error)")
        }
    }

    func additionalRepositories(_ productId: String, store: ValueStore) async throws {
        guard let accountID = store.connectAccount?.id, !store.connectDemoMode else { return }
        let cache = ProductRepositoryCache(accountID: accountID, productID: productId)

        do {
            guard let provider = try await provider(store: store) else { return }
            let request = APIEndpoint.v1.ciProducts.id(productId).additionalRepositories.get()
            var repositories: [ScmRepository] = []
            for try await page in provider.paged(request) {
                repositories.append(contentsOf: page.data)
            }
            try Task.checkCancellation()
            guard store.connectAccount?.id == accountID, !store.connectDemoMode else { return }

            additionalRepos = repositories
            try cache.save(repositories, for: .additional)
        } catch is CancellationError {
            return
        } catch {
            logger.error("Failed to refresh additional repositories: \(error)")
        }
    }

    func getVersions(_ appId: String?, store: ValueStore) async throws {
        guard
            let appId,
            let provider = try await provider(store: store)
        else {
            return
        }
        
        let request = APIEndpoint.v1
            .apps
            .id(appId)
            .appStoreVersions
            .get()
        
        do {
            versions = try await provider.request(request).data
        } catch {
            logger.error("Failed to fetch versions: \(error)")
            throw error
        }
    }
}
