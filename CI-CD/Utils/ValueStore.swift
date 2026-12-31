import SwiftUI
import SwiftData
import OSLog

#if os(macOS)
import Combine
#endif

#if canImport(Appearance)
import Appearance
#endif

final class ValueStore: ObservableObject {
    private static let connectDemoModeKey = "demo_mode"
    private static let coolifyDemoModeKey = "coolify_demo_mode"
    private static let githubDemoModeKey = "github_demo_mode"
    
    @AppStorage("last_tab") var lastTab = HomeViewTab.connect
#if os(iOS)
    @AppStorage("show_status_bar") var showStatusBar = true
#endif
    @AppStorage("connect_hide_removed_apps") var connectHideRemovedApps = true
    
#if canImport(Appearance)
    @AppStorage("appearance") var appearance: Appearance = .system
#endif
    
    @AppStorage("selected_connect_account_id") private var selectedConnectAccountIDRaw = ""
    @AppStorage("selected_coolify_account_id") private var selectedCoolifyAccountIDRaw = ""
    @AppStorage("selected_github_account_id") private var selectedGitHubAccountIDRaw = ""
    @AppStorage("accounts_migrated_v1") private var accountsMigratedV1 = false
    @AppStorage("account_demo_modes_migrated_v2") private var accountDemoModesMigratedV2 = false
    
    private var modelContext: ModelContext?
    private let defaults: UserDefaults
    
    @Published private(set) var connectAccount: ConnectAccountSnapshot?
    @Published private(set) var coolifyAccount: CoolifyAccountSnapshot?
    @Published private(set) var githubAccount: GitHubAccountSnapshot?
    @Published private(set) var connectRefreshToken = UUID()
    @Published private(set) var coolifyRefreshToken = UUID()
    @Published private(set) var githubRefreshToken = UUID()
    
    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }
    
    var connectDemoMode: Bool {
        connectAccount?.demoMode == true
    }
    
    var coolifyDemoMode: Bool {
        coolifyAccount?.demoMode == true
    }
    
    var githubDemoMode: Bool {
        githubAccount?.demoMode == true
    }
    
    var connectAuthorized: Bool {
        connectAccount?.isAuthorized == true
    }
    
    var coolifyAuthorized: Bool {
        coolifyAccount?.isAuthorized == true
    }
    
    var githubAuthorized: Bool {
        githubAccount?.isAuthorized == true
    }
    
    func configure(context: ModelContext) {
        modelContext = context
        migrateLegacyCredentialsIfNeeded()
        migrateGlobalDemoModesIfNeeded()
        migrateSecretsToKeychain()
        ConnectProductCache.removeSharedCache(from: defaults)
        refreshSelections()
    }
    
    func refreshSelections() {
        refreshSelection(for: .connect)
        refreshSelection(for: .coolify)
        refreshSelection(for: .github)
    }
    
    func refreshSelection(for provider: AccountProvider) {
        guard let modelContext else { return }
        
        let accounts = accounts(for: provider, in: modelContext)
        // Older versions on other devices may still sync secrets through CloudKit
        migrateSecretsToKeychain(accounts, in: modelContext)
        let selectedAccount = selectedAccount(from: accounts, provider: provider)
        let previousID = selectedSnapshotID(for: provider)
        let previousAccounts = (connectAccount, coolifyAccount, githubAccount)
        
        switch provider {
        case .connect:
            connectAccount = selectedAccount.map(ConnectAccountSnapshot.init)
            selectedConnectAccountID = selectedAccount?.id
            
        case .coolify:
            coolifyAccount = selectedAccount.map(CoolifyAccountSnapshot.init)
            selectedCoolifyAccountID = selectedAccount?.id
            
        case .github:
            githubAccount = selectedAccount.map(GitHubAccountSnapshot.init)
            selectedGitHubAccountID = selectedAccount?.id
        }
        
        // Credentials can change without Save, or arrive later from iCloud Keychain
        if previousID != nil, previousID == selectedAccount?.id,
           previousAccounts != (connectAccount, coolifyAccount, githubAccount) {
            bumpRefreshToken(for: provider)
        }
    }
    
    private func selectedSnapshotID(for provider: AccountProvider) -> UUID? {
        switch provider {
        case .connect: connectAccount?.id
        case .coolify: coolifyAccount?.id
        case .github: githubAccount?.id
        }
    }
    
    private func migrateSecretsToKeychain() {
        guard let modelContext else { return }
        
        for provider in AccountProvider.allCases {
            migrateSecretsToKeychain(accounts(for: provider, in: modelContext), in: modelContext)
        }
        
        // The first versions kept secrets in UserDefaults and copied them to accounts later
        for (provider, key) in [(AccountProvider.connect, "private_key"), (.coolify, "coolify_api_key")]
        where accountsMigratedV1 && defaults.object(forKey: key) != nil {
            // Older versions could mark a failed migration as finished, leaving the only copy here
            if accounts(for: provider, in: modelContext).contains(where: \.hasKeychainSecret) {
                defaults.removeObject(forKey: key)
            }
        }
    }
    
    private func migrateSecretsToKeychain(_ accounts: [ProviderAccount], in context: ModelContext) {
        let migrated = accounts.filter { $0.migrateSecretToKeychain() }
        guard !migrated.isEmpty else { return }
        
        do {
            try context.save()
        } catch {
            Logger().error("Failed to save migrated accounts: \(error)")
        }
    }
    
    func selectAccount(_ id: UUID?, provider: AccountProvider) {
        switch provider {
        case .connect:
            selectedConnectAccountID = id
            
        case .coolify:
            selectedCoolifyAccountID = id
            
        case .github:
            selectedGitHubAccountID = id
        }
        
        refreshSelection(for: provider)
        bumpRefreshToken(for: provider)
    }
    
    func bumpRefreshToken(for provider: AccountProvider) {
        switch provider {
        case .connect: connectRefreshToken = UUID()
        case .coolify: coolifyRefreshToken = UUID()
        case .github: githubRefreshToken = UUID()
        }
    }
    
    private func accounts(for provider: AccountProvider, in context: ModelContext) -> [ProviderAccount] {
        var descriptor = FetchDescriptor<ProviderAccount>(
            predicate: #Predicate { $0.providerRawValue == provider.rawValue },
            sortBy: [
                SortDescriptor(\.createdAt, order: .reverse)
            ]
        )
        
        descriptor.fetchLimit = 200
        
        return (try? context.fetch(descriptor)) ?? []
    }
    
    private func selectedAccount(from accounts: [ProviderAccount], provider: AccountProvider) -> ProviderAccount? {
        let selectedID = selectedID(for: provider)
        
        if let selectedID, let match = accounts.first(where: { $0.id == selectedID }) {
            return match
        }
        
        return accounts.first
    }
    
    private func selectedID(for provider: AccountProvider) -> UUID? {
        switch provider {
        case .connect: selectedConnectAccountID
        case .coolify: selectedCoolifyAccountID
        case .github: selectedGitHubAccountID
        }
    }
    
    private var selectedConnectAccountID: UUID? {
        get { UUID(uuidString: selectedConnectAccountIDRaw) }
        set { selectedConnectAccountIDRaw = newValue?.uuidString ?? "" }
    }
    
    private var selectedCoolifyAccountID: UUID? {
        get { UUID(uuidString: selectedCoolifyAccountIDRaw) }
        set { selectedCoolifyAccountIDRaw = newValue?.uuidString ?? "" }
    }
    
    private var selectedGitHubAccountID: UUID? {
        get { UUID(uuidString: selectedGitHubAccountIDRaw) }
        set { selectedGitHubAccountIDRaw = newValue?.uuidString ?? "" }
    }
    
    private func migrateLegacyCredentialsIfNeeded() {
        guard !accountsMigratedV1, let modelContext else { return }
        
        let issuerID = defaults.string(forKey: "issuer") ?? ""
        let privateKey = defaults.string(forKey: "private_key") ?? ""
        let privateKeyID = defaults.string(forKey: "private_key_id") ?? ""
        
        let coolifyDomain = defaults.string(forKey: "coolify_domain") ?? "https://coolify.example.com"
        let coolifyAPIKey = defaults.string(forKey: "coolify_api_key") ?? ""
        
        var migratedConnectID: UUID?
        var migratedCoolifyID: UUID?
        
        if !issuerID.isEmpty || !privateKey.isEmpty || !privateKeyID.isEmpty {
            let connectAccount = ProviderAccount(
                provider: .connect,
                name: "",
                issuerID: issuerID,
                privateKey: privateKey,
                privateKeyID: privateKeyID
            )
            
            modelContext.insert(connectAccount)
            migratedConnectID = connectAccount.id
        }
        
        if !coolifyAPIKey.isEmpty || coolifyDomain != "https://coolify.example.com" {
            let coolifyAccount = ProviderAccount(
                provider: .coolify,
                name: "",
                coolifyDomain: coolifyDomain,
                coolifyAPIKey: coolifyAPIKey
            )
            
            modelContext.insert(coolifyAccount)
            migratedCoolifyID = coolifyAccount.id
        }
        
        do {
            try modelContext.save()
        } catch {
            // Run again on the next launch, because the old copy is erased after this
            Logger().error("Failed to migrate credentials: \(error)")
            modelContext.rollback()
            return
        }
        
        if selectedConnectAccountID == nil, let migratedConnectID {
            selectedConnectAccountID = migratedConnectID
        }
        
        if selectedCoolifyAccountID == nil, let migratedCoolifyID {
            selectedCoolifyAccountID = migratedCoolifyID
        }
        
        accountsMigratedV1 = true
    }
    
    private func migrateGlobalDemoModesIfNeeded() {
        guard !accountDemoModesMigratedV2, let modelContext else { return }
        
        migrateGlobalDemoModeIfNeeded(defaults.bool(forKey: Self.connectDemoModeKey), provider: .connect, in: modelContext)
        migrateGlobalDemoModeIfNeeded(defaults.bool(forKey: Self.coolifyDemoModeKey), provider: .coolify, in: modelContext)
        migrateGlobalDemoModeIfNeeded(defaults.bool(forKey: Self.githubDemoModeKey), provider: .github, in: modelContext)
        
        try? modelContext.save()
        accountDemoModesMigratedV2 = true
    }
    
    private func migrateGlobalDemoModeIfNeeded(_ enabled: Bool, provider: AccountProvider, in context: ModelContext) {
        guard enabled else { return }
        
        let existingAccounts = accounts(for: provider, in: context)
        let account = selectedAccount(from: existingAccounts, provider: provider) ?? ProviderAccount(
            provider: provider,
            name: String(localized: "\(provider.title) demo"),
            demoMode: true
        )
        
        if existingAccounts.isEmpty {
            context.insert(account)
            selectAccount(account.id, provider: provider)
        }
        
        account.demoMode = true
        account.touch()
    }
}

struct ConnectAccountSnapshot: Identifiable, Equatable {
    let id: UUID
    let name: String
    let issuerID: String
    let privateKey: String
    let privateKeyID: String
    let demoMode: Bool
    
    init(_ account: ProviderAccount) {
        id = account.id
        name = account.name
        issuerID = account.issuerID
        privateKey = account.loadSecretForSnapshot()
        privateKeyID = account.privateKeyID
        demoMode = account.demoMode
    }
    
    var isAuthorized: Bool {
        !issuerID.isEmpty && !privateKey.isEmpty && !privateKeyID.isEmpty
    }
}

struct CoolifyAccountSnapshot: Identifiable, Equatable {
    let id: UUID
    let name: String
    let domain: String
    let apiKey: String
    let proxyEnabled: Bool
    let demoMode: Bool
    
    init(_ account: ProviderAccount) {
        id = account.id
        name = account.name
        domain = account.coolifyDomain
        apiKey = account.loadSecretForSnapshot()
        proxyEnabled = account.coolifyProxyEnabled
        demoMode = account.demoMode
    }
    
    var isAuthorized: Bool {
        !domain.isEmpty && !apiKey.isEmpty
    }
}

struct GitHubAccountSnapshot: Identifiable, Equatable {
    let id: UUID
    let name: String
    let apiBaseURL: String
    let token: String
    let owner: String
    let demoMode: Bool
    
    init(_ account: ProviderAccount) {
        id = account.id
        name = account.name
        apiBaseURL = account.githubAPIBaseURL
        token = account.loadSecretForSnapshot()
        owner = account.githubOwner
        demoMode = account.demoMode
    }
    
    var isAuthorized: Bool {
        !apiBaseURL.isEmpty && !token.isEmpty
    }
}
