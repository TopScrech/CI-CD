import ScrechKit
import SwiftData

struct GitHubAuthView: View {
    @State private var secretVM = AccountSecretVM()
    /// A new account that stays out of the model context until the user taps Save
    @State private var newAccount: ProviderAccount?
    @EnvironmentObject private var store: ValueStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    
    @Query(
        filter: #Predicate<ProviderAccount> { $0.providerRawValue == "github" },
        sort: \ProviderAccount.createdAt,
        order: .reverse
    ) private var accounts: [ProviderAccount]
    
    private let showsAccountPicker: Bool
    private let onDismiss: () async -> Void
    
    init(
        showsAccountPicker: Bool = true,
        addsAccount: Bool = false,
        onDismiss: @escaping () async -> Void = {}
    ) {
        _newAccount = State(initialValue: addsAccount ? ProviderAccount(provider: .github) : nil)
        self.showsAccountPicker = showsAccountPicker
        self.onDismiss = onDismiss
    }
    
    private var selectedAccount: ProviderAccount? {
        if let newAccount {
            return newAccount
        }
        
        if let selectedID = store.githubAccount?.id,
           let match = accounts.first(where: { $0.id == selectedID }) {
            return match
        }
        
        return accounts.first
    }
    
    var body: some View {
        List {
            if showsAccountPicker {
                accountsSection
            }
            
            if let account = selectedAccount {
                AccountNameSection(account: account)
                
                AccountDemoSection(account: account) {
                    if newAccount == nil {
                        saveChanges()
                    }
                }
                
                if !account.demoMode {
                    credentialsSection(account)
                }
                
                Section {
                    AsyncButton("Save", action: save)
                }
            } else {
                ContentUnavailableView("No GitHub accounts", systemImage: "person.crop.circle.badge.plus")
            }
        }
        .accountSheetCloseButton()
        .task(id: selectedAccount?.id) {
            if let account = selectedAccount {
                secretVM.load(account: account)
            }
        }
        .animation(.default, value: accounts.count)
        .onAppear {
            ensureAccountSelection()
        }
        .onDisappear {
            secretVM.saveDraft()
            store.refreshSelection(for: .github)
        }
        .onChange(of: accounts.map(\.id)) {
            ensureAccountSelection()
            store.refreshSelection(for: .github)
        }
    }
    
    private var accountsSection: some View {
        Section("Accounts") {
            if accounts.isEmpty {
                Button("Add account", systemImage: "plus", action: addAccount)
                    .disabled(newAccount != nil)
            } else {
                ForEach(accounts) { account in
                    Button {
                        newAccount = nil
                        store.selectAccount(account.id, provider: .github)
                    } label: {
                        HStack {
                            Text(account.effectiveName)
                            
                            Spacer()
                            
                            if newAccount == nil, store.githubAccount?.id == account.id {
                                Image(systemName: "checkmark")
                            }
                        }
                    }
                    .tint(.primary)
                    .contextMenu {
                        Button("Delete", systemImage: "trash", role: .destructive) {
                            deleteAccount(account)
                        }
                    }
                }
                .onDelete(perform: deleteAccounts)
                
                Button("Add account", systemImage: "plus", action: addAccount)
                    .disabled(newAccount != nil)
            }
        }
    }
    
    private func credentialsSection(_ account: ProviderAccount) -> some View {
        @Bindable var account = account
        @Bindable var secretVM = secretVM
        
        return Section {
            TextField("https://api.github.com", text: $account.githubAPIBaseURL)
                .textContentType(.URL)
                .keyboardType(.URL)
                .autocorrectionDisabled()
                .onChange(of: account.githubAPIBaseURL, account.touch)
            
            TextField("Owner or organization", text: $account.githubOwner)
                .autocorrectionDisabled()
                .onChange(of: account.githubOwner, account.touch)
            
            SecureField("Personal access token", text: $secretVM.secret)
                .textContentType(.password)
                .autocorrectionDisabled()

            if let errorMessage = secretVM.errorMessage {
                Text(errorMessage)
                    .foregroundStyle(.red)
            }
        } header: {
            Text("Credentials")
        } footer: {
            Text("Use a token with repository access and Actions permissions. Leave owner blank to show repositories available to the authenticated user")
        }
    }
    
    private func ensureAccountSelection() {
        guard !accounts.isEmpty else {
            store.selectAccount(nil, provider: .github)
            return
        }
        
        if let selectedID = store.githubAccount?.id,
           accounts.contains(where: { $0.id == selectedID }) {
            return
        }
        
        store.selectAccount(accounts.first?.id, provider: .github)
    }
    
    private func addAccount() {
        newAccount = ProviderAccount(provider: .github)
    }
    
    private func deleteAccounts(at offsets: IndexSet) {
        let accountsToDelete = offsets.compactMap {
            accounts.indices.contains($0) ? accounts[$0] : nil
        }
        guard !accountsToDelete.isEmpty else { return }
        
        let deletingSelected = accountsToDelete.contains { $0.id == store.githubAccount?.id }
        let selectedID = store.githubAccount?.id
        
        AccountDeletion.delete(accountsToDelete, from: modelContext)
        
        saveChanges(selecting: deletingSelected ? nil : selectedID)
    }
    
    private func deleteAccount(_ account: ProviderAccount) {
        let deletingSelected = account.id == store.githubAccount?.id
        let selectedID = store.githubAccount?.id
        
        AccountDeletion.delete([account], from: modelContext)
        
        saveChanges(selecting: deletingSelected ? nil : selectedID)
    }
    
    private func save() async {
        if let account = selectedAccount, !account.demoMode, !secretVM.save(account: account) {
            return
        }
        
        if let newAccount {
            modelContext.insert(newAccount)
            saveChanges(selecting: newAccount.id)
            store.lastTab = .github
            self.newAccount = nil
        } else {
            saveChanges()
        }
        
        await onDismiss()
        dismiss()
    }
    
    private func saveChanges(selecting id: UUID? = nil) {
        let accountToTouch: ProviderAccount?
        
        if let id {
            accountToTouch = accountModel(for: id) ?? selectedAccount
        } else {
            accountToTouch = selectedAccount
        }
        
        accountToTouch?.touch()
        try? modelContext.save()
        
        if let id {
            store.selectAccount(id, provider: .github)
        }
        
        store.refreshSelection(for: .github)
        store.bumpRefreshToken(for: .github)
    }
    
    private func accountModel(for id: UUID) -> ProviderAccount? {
        var descriptor = FetchDescriptor<ProviderAccount>(
            predicate: #Predicate { $0.id == id }
        )
        
        descriptor.fetchLimit = 1
        
        return try? modelContext.fetch(descriptor).first
    }
}

#Preview {
    GitHubAuthView()
        .darkSchemePreferred()
        .environmentObject(ValueStore())
        .modelContainer(PreviewModelContainer.inMemory)
}
