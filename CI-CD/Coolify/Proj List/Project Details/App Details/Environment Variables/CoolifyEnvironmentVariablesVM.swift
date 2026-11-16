import Foundation

@Observable
final class CoolifyEnvironmentVariablesVM {
    var variables: [CoolifyEnvironmentVariable] = []
    var isLoading = false
    var isSaving = false
    var error: String?
    var search = ""
    private(set) var account: CoolifyAccountSnapshot?
    private var latestRequest = UUID()
    private var activeAppUUID: String?
    private var loadedDemo = false

    var filteredVariables: [CoolifyEnvironmentVariable] {
        variables.filter { search.isEmpty || $0.key.localizedStandardContains(search) }
            .sorted {
                if $0.key == $1.key { return !($0.isPreview ?? false) && ($1.isPreview ?? false) }
                return $0.key.localizedStandardCompare($1.key) == .orderedAscending
            }
    }

    func load(_ appUUID: String, store: ValueStore) async {
        let requestID = UUID()
        latestRequest = requestID
        let selectedAccount = store.coolifyAccount
        if account != selectedAccount || activeAppUUID != appUUID {
            variables = []
            error = nil
            account = selectedAccount
            activeAppUUID = appUUID
            loadedDemo = false
        }
        isLoading = true
        defer { if latestRequest == requestID { isLoading = false } }
        if store.coolifyDemoMode {
            if !loadedDemo {
                loadedDemo = true
                variables = [
                    CoolifyEnvironmentVariable(uuid: "demo-runtime", key: "APP_ENV", value: "production", isRuntime: true),
                    CoolifyEnvironmentVariable(uuid: "demo-secret", key: "API_SECRET", value: nil, isShownOnce: true)
                ]
            }
            return
        }
        guard let selectedAccount, selectedAccount.isAuthorized else { return }
        do {
            let request = try request(appUUID, account: selectedAccount)
            let (data, response) = try await CoolifyTransport.data(for: request, account: selectedAccount, sensitive: true)
            let values = try CoolifyAPIResponse.decode([CoolifyEnvironmentVariable].self, from: data, response: response)
            try Task.checkCancellation()
            guard latestRequest == requestID, store.coolifyAccount == selectedAccount else { return }
            variables = values
            error = nil
        } catch is CancellationError {
        } catch {
            guard latestRequest == requestID, store.coolifyAccount == selectedAccount else { return }
            // API error bodies may contain submitted values
            self.error = String(localized: "Couldn’t load environment variables — check your connection and API token permissions")
        }
    }

    func save(_ draft: CoolifyEnvironmentVariableDraft, appUUID: String, expectedAccount: CoolifyAccountSnapshot?, store: ValueStore) async -> Bool {
        guard draft.isValid, !isSaving, let account, account == expectedAccount, store.coolifyAccount == account, activeAppUUID == appUUID else { return false }
        if variables.contains(where: { $0.key == draft.key && ($0.isPreview ?? false) == draft.isPreview && $0.id != draft.original?.id }) {
            error = String(localized: "A variable with this name already exists in this scope")
            return false
        }
        isSaving = true
        defer { isSaving = false }
        do {
            if !store.coolifyDemoMode {
                var request = try request(appUUID, account: account)
                request.httpMethod = draft.original == nil ? "POST" : "PATCH"
                request.httpBody = try draft.encoded()
                let (_, response) = try await CoolifyTransport.data(for: request, account: account, sensitive: true)
                try validateMutation(response)
            }
            guard store.coolifyAccount == account, activeAppUUID == appUUID else { return false }
            error = nil
            if store.coolifyDemoMode {
                variables.removeAll { $0.id == draft.original?.id }
                variables.append(CoolifyEnvironmentVariable(
                    uuid: draft.original?.uuid ?? UUID().uuidString, key: draft.key,
                    value: draft.isShownOnce ? nil : draft.value, isPreview: draft.isPreview,
                    isBuildtime: draft.isBuildtime, isRuntime: draft.isRuntime,
                    isLiteral: draft.isLiteral, isMultiline: draft.isMultiline, isShownOnce: draft.isShownOnce
                ))
            } else {
                await load(appUUID, store: store)
            }
            return true
        } catch {
            guard store.coolifyAccount == account, activeAppUUID == appUUID else { return false }
            self.error = String(localized: "Couldn’t save the variable — refresh to check its current value before retrying")
            return false
        }
    }

    func delete(_ variable: CoolifyEnvironmentVariable, appUUID: String, expectedAccount: CoolifyAccountSnapshot?, store: ValueStore) async -> Bool {
        guard !isSaving, let account, account == expectedAccount, store.coolifyAccount == account, activeAppUUID == appUUID else { return false }
        isSaving = true
        defer { isSaving = false }
        do {
            if !store.coolifyDemoMode {
                var request = try request(appUUID, account: account)
                request.url = request.url?.appending(path: variable.uuid)
                request.httpMethod = "DELETE"
                let (_, response) = try await CoolifyTransport.data(for: request, account: account, sensitive: true)
                try validateMutation(response)
            }
            guard store.coolifyAccount == account, activeAppUUID == appUUID else { return false }
            variables.removeAll { $0.id == variable.id }
            error = nil
            return true
        } catch {
            guard store.coolifyAccount == account, activeAppUUID == appUUID else { return false }
            self.error = String(localized: "Couldn’t delete the variable — refresh and try again")
            return false
        }
    }

    private func request(_ appUUID: String, account: CoolifyAccountSnapshot) throws -> URLRequest {
        guard let url = CoolifyAPIEndpoint.environmentVariables(appUUID, domain: account.domain) else {
            throw CoolifyAPIError.invalidResponse
        }
        var request = URLRequest(url: url)
        // Avoid persisting environment-variable responses in URLCache
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.setValue("no-store", forHTTPHeaderField: "Cache-Control")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(account.apiKey)", forHTTPHeaderField: "Authorization")
        return request
    }

    private func validateMutation(_ response: URLResponse) throws {
        guard let response = response as? HTTPURLResponse, (200..<300).contains(response.statusCode) else {
            throw CoolifyAPIError.invalidResponse
        }
    }
}
