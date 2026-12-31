import OSLog
import SwiftUI

@Observable
final class CoolifyDeploymentLogsVM {
    var isLoading = true
    var deployment: CoolifyDeployment? {
        didSet {
            if oldValue?.logs != deployment?.logs {
                logLines = numberedLogLines(from: logs)
            }
        }
    }
    private(set) var errorMessage: String?
    private(set) var isCanceling = false
    let actionError = ActionErrorVM()
    private(set) var logLines: [CoolifyDeploymentLogLine] = []
    private var loadedAccount: CoolifyAccountSnapshot?
    private var loadedDeploymentUUID: String?
    private var latestRequestID = UUID()
    private var hasLoaded = false
    
    var logs: String {
        deployment?.logs ?? ""
    }
    
    init(fallback: CoolifyDeployment, account: CoolifyAccountSnapshot?) {
        loadedAccount = account
        loadedDeploymentUUID = fallback.uuid
        if let account, account.isAuthorized, !account.demoMode, let uuid = fallback.uuid {
            deployment = CoolifyDeploymentLogsCache(accountID: account.id, domain: account.domain, deploymentUUID: uuid).load() ?? fallback
        } else {
            deployment = fallback
        }
        logLines = numberedLogLines(from: logs)
        isLoading = logLines.isEmpty
    }
    
    func fetchDeployment(_ deploymentUUID: String, fallback: CoolifyDeployment, store: ValueStore) async {
        let requestID = UUID()
        latestRequestID = requestID
        let account = store.coolifyAccount

        if loadedAccount != account || loadedDeploymentUUID != deploymentUUID {
            deployment = nil
            errorMessage = nil
            hasLoaded = false
            loadedAccount = account
            loadedDeploymentUUID = deploymentUUID
            if let account, account.isAuthorized, !account.demoMode {
                deployment = CoolifyDeploymentLogsCache(accountID: account.id, domain: account.domain, deploymentUUID: deploymentUUID).load()
            }
        }

        if deployment == nil {
            deployment = fallback
        }
        // Live refreshes must not bring the spinner back while there are no logs yet
        isLoading = logs.isEmpty && !hasLoaded
        defer {
            if latestRequestID == requestID {
                isLoading = false
                hasLoaded = true
            }
        }

        if store.coolifyDemoMode {
            deployment = fallback
            return
        }
        
        guard let account, account.isAuthorized else {
            deployment = fallback
            return
        }
        
        do {
            let refreshedDeployment = try await CoolifyAPIClient(account: account).get(
                CoolifyDeployment.self,
                from: CoolifyAPIEndpoint.deployment(deploymentUUID, domain: account.domain)
            )
            try Task.checkCancellation()
            guard latestRequestID == requestID, store.coolifyAccount == account else { return }
            deployment = refreshedDeployment
            errorMessage = nil
            do {
                try CoolifyDeploymentLogsCache(accountID: account.id, domain: account.domain, deploymentUUID: deploymentUUID).save(refreshedDeployment)
            } catch {
                Logger().error("Failed to cache Coolify deployment logs: \(error)")
            }
        } catch {
            guard !Task.isCancelled, latestRequestID == requestID, store.coolifyAccount == account else { return }
            errorMessage = error.localizedDescription
            Logger().error("Error fetching deployment logs: \(error)")
        }
    }
    
    func cancel(store: ValueStore) async {
        guard !isCanceling, let deployment, deployment.status.isActive else { return }
        
        if store.coolifyDemoMode {
            self.deployment?.status = .canceled
            return
        }
        
        guard let account = store.coolifyAccount, account.isAuthorized, account == loadedAccount, let uuid = deployment.uuid else { return }
        
        isCanceling = true
        defer { isCanceling = false }
        
        do {
            try await CoolifyAPIClient(account: account).post(CoolifyAPIEndpoint.cancelDeployment(uuid, domain: account.domain))
        } catch {
            Logger().error("Error canceling deployment: \(error)")
            actionError.present(String(localized: "Could not cancel deployment"), message: error.localizedDescription)
        }
        
        await fetchDeployment(uuid, fallback: deployment, store: store)
    }
    
    /// Position-based identifiers keep existing rows in place while live logs grow
    private func numberedLogLines(from logs: String) -> [CoolifyDeploymentLogLine] {
        var lines = parsedLogLines(from: logs)
        for index in lines.indices {
            lines[index].id = index
        }
        return lines
    }
    
    private func parsedLogLines(from logs: String) -> [CoolifyDeploymentLogLine] {
        let trimmedLogs = logs.trimmingCharacters(in: .whitespacesAndNewlines)
        
        guard !trimmedLogs.isEmpty else {
            return []
        }
        
        if let data = trimmedLogs.data(using: .utf8),
           let json = try? JSONSerialization.jsonObject(with: data) {
            let jsonLines = logLines(from: json)
            if !jsonLines.isEmpty {
                return jsonLines.filter { !$0.message.isEmpty }
            }
        }
        
        return trimmedLogs
            .split(whereSeparator: \.isNewline)
            .map(String.init)
            .map(CoolifyDeploymentLogLine.init)
            .filter { !$0.message.isEmpty }
    }
    
    private func logLines(from json: Any) -> [CoolifyDeploymentLogLine] {
        if let strings = json as? [String] {
            return strings.map(CoolifyDeploymentLogLine.init)
        }
        
        if let objects = json as? [[String: Any]] {
            return objects.flatMap(logLines(from:))
        }
        
        if let object = json as? [String: Any] {
            if let nested = object["logs"] {
                return logLines(from: nested)
            }
            
            if let nested = object["outputs"] {
                return logLines(from: nested)
            }
            
            return logLines(from: object)
        }
        
        return []
    }
    
    private func logLines(from object: [String: Any]) -> [CoolifyDeploymentLogLine] {
        let timestamp = object["timestamp"] as? String
            ?? object["time"] as? String
            ?? object["created_at"] as? String
            ?? object["createdAt"] as? String
        
        let message = object["message"] as? String
            ?? object["output"] as? String
            ?? object["log"] as? String
            ?? object["content"] as? String
            ?? object["line"] as? String
        
        if let message, !message.isEmpty {
            return [CoolifyDeploymentLogLine(
                timestamp: timestamp.flatMap(CoolifyDeploymentLogLine.parseDate),
                message: message
            )]
        }
        
        if let nested = object["outputs"] {
            return logLines(from: nested)
        }
        
        if let nested = object["logs"] {
            return logLines(from: nested)
        }
        
        return []
    }
}
