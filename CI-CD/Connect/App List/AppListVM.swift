import Foundation
import OSLog
import ASC

@Observable
final class AppListVM {
    var products: [CiProduct] = []
    private(set) var availableAppIDs: Set<String>?
    private(set) var errorMessage: String?
    private var fetchID = UUID()
    private var productsAccount: ConnectAccountSnapshot?
    @ObservationIgnored private var appViewModels: [String: AppVM] = [:]

    func appViewModel(for productID: String) -> AppVM {
        if let vm = appViewModels[productID] {
            return vm
        }

        let vm = AppVM()
        appViewModels[productID] = vm
        return vm
    }

    func visibleProducts(hidingRemovedApps: Bool) -> [CiProduct] {
        guard hidingRemovedApps, let availableAppIDs else {
            return products
        }

        return products.filter {
            guard $0.attributes?.productType == .app,
                  let appID = $0.relationships?.app?.data?.id else {
                return true
            }

            return availableAppIDs.contains(appID)
        }
    }
    
    func fetchProducts(store: ValueStore) async {
        let requestID = UUID()
        fetchID = requestID
        availableAppIDs = nil
        let account = store.connectAccount
        
        if productsAccount != account {
            products = []
            errorMessage = nil
            productsAccount = account
            
            if let account, account.isAuthorized, !account.demoMode {
                products = ConnectProductCache(accountID: account.id).load() ?? []
            }
        }
        
        if store.connectDemoMode {
            products = [CiProduct.preview]
            errorMessage = nil
            return
        }
        
        guard let account, account.isAuthorized else {
            products = []
            errorMessage = nil
            return
        }
        
        let provider: APIProvider
        
        do {
            guard let accountProvider = try await makeProvider(store: store) else { return }
            provider = accountProvider
            
            let request = APIEndpoint
                .v1
                .ciProducts
                .get(parameters: .init(
                    fieldsApps: [.ciProduct],
                    include: [.bundleID, .app]
                ))
            
            var fetchedProducts: [CiProduct] = []
            for try await page in provider.paged(request) {
                fetchedProducts.append(contentsOf: page.data)
            }
            
            try Task.checkCancellation()
            guard fetchID == requestID, store.connectAccount == account else { return }
            
            products = fetchedProducts
            errorMessage = nil
            saveCache(for: account)
        } catch {
            guard !Task.isCancelled, fetchID == requestID, store.connectAccount == account else { return }
            
            if ConnectAPIError.isUnauthorized(error) {
                ConnectProductCache(accountID: account.id).remove()
            }
            
            errorMessage = ConnectAPIError.message(for: error)
            Logger().error("Failed to fetch products: \(error)")
            return
        }
        
        do {
            var appIDs: Set<String> = []
            let appsRequest = APIEndpoint.v1.apps.get(parameters: .init(fieldsApps: [.name], limit: 200))
            for try await page in provider.paged(appsRequest) {
                appIDs.formUnion(page.data.map(\.id))
            }

            try Task.checkCancellation()
            guard fetchID == requestID, store.connectAccount == account else { return }

            // Only filter after every page succeeds; an incomplete list could hide active apps
            availableAppIDs = appIDs
        } catch {
            Logger().error("Failed to fetch available apps: \(error)")
        }
    }
    
    private func makeProvider(store: ValueStore) async throws -> APIProvider? {
        try await provider(store: store)
    }
    
    private func saveCache(for account: ConnectAccountSnapshot) {
        do {
            try ConnectProductCache(accountID: account.id).save(products)
        } catch {
            Logger().error("Failed to cache products: \(error)")
        }
    }
}
