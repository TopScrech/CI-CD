import Foundation
import OSLog

private let logger = Logger(subsystem: "dev.topscrech.CI-CD", category: "CoolifyAppVM")

@Observable
final class CoolifyAppVM {
    let actionError = ActionErrorVM()
    var isConfirmingStop = false

    func deploy(_ appUUID: String, force: Bool = false, store: ValueStore) async {
        await perform(store: store) {
            CoolifyAPIEndpoint.deploy(appUUID, domain: $0)?
                .appending(queryItems: [URLQueryItem(name: "force", value: force.description)])
        }
    }

    func stop(_ appUUID: String, store: ValueStore) async {
        await perform(store: store, startsDeployment: false) {
            CoolifyAPIEndpoint.stop(appUUID, domain: $0)
        }
    }

    func restart(_ appUUID: String, store: ValueStore) async {
        await perform(store: store) {
            CoolifyAPIEndpoint.restart(appUUID, domain: $0)
        }
    }

    private func perform(store: ValueStore, startsDeployment: Bool = true, url: (String) -> URL?) async {
        guard !store.coolifyDemoMode, let account = store.coolifyAccount, account.isAuthorized else {
            return
        }

        do {
            let response = try await CoolifyAPIClient(account: account).post(url(account.domain))
            if startsDeployment, let message = response?.skippedMessage {
                actionError.present(String(localized: "Coolify skipped the deployment"), message: message)
            }
        } catch {
            logger.error("Coolify app action failed: \(error)")
            actionError.present(String(localized: "Coolify action failed"), message: error.localizedDescription)
        }
    }
}
