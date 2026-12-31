import ScrechKit
import SwiftData

struct CoolifyAuthView: View {
    @State private var proxySettings = CoolifyProxySettingsVM()
    @State private var secretVM = AccountSecretVM()
    /// A new account that stays out of the model context until the user taps Save
    @State private var newAccount: ProviderAccount?
    @EnvironmentObject private var store: ValueStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    
    @Query(
        filter: #Predicate<ProviderAccount> { $0.providerRawValue == "coolify" },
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
        _newAccount = State(initialValue: addsAccount ? ProviderAccount(provider: .coolify) : nil)
        self.showsAccountPicker = showsAccountPicker
        self.onDismiss = onDismiss
    }
    
    private var selectedAccount: ProviderAccount? {
        if let newAccount {
            return newAccount
        }
        
        if let selectedID = store.coolifyAccount?.id,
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
                    CoolifyProxySettingsView()
                }
                
                Section {
                    AsyncButton("Save", action: save)
                }
            } else {
                ContentUnavailableView("No Coolify accounts", systemImage: "person.crop.circle.badge.plus")
            }
        }
        .accountSheetCloseButton()
        .environment(proxySettings)
        .task(id: selectedAccount?.id) {
            if let account = selectedAccount {
                proxySettings.load(account: account)
                secretVM.load(account: account)
            }
        }
        .animation(.default, value: accounts.count)
        .onAppear {
            ensureAccountSelection()
        }
        .onDisappear {
            secretVM.saveDraft()
            store.refreshSelection(for: .coolify)
        }
        .onChange(of: accounts.map(\.id)) {
            ensureAccountSelection()
            store.refreshSelection(for: .coolify)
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
                        store.selectAccount(account.id, provider: .coolify)
                    } label: {
                        HStack {
                            Text(account.effectiveName)
                            
                            Spacer()
                            
                            if newAccount == nil, store.coolifyAccount?.id == account.id {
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
            TextField("https://coolify.example.com", text: $account.coolifyDomain)
                .textContentType(.URL)
                .keyboardType(.URL)
                .autocorrectionDisabled()
                .onChange(of: account.coolifyDomain, account.touch)
            
            SecureField("API key", text: $secretVM.secret)
                .autocorrectionDisabled()

            if let errorMessage = secretVM.errorMessage {
                Text(errorMessage)
                    .foregroundStyle(.red)
            }
        } header: {
            Text("Credentials")
        } footer: {
            Text("Saved in iCloud Keychain")
        }
    }
    
    private func ensureAccountSelection() {
        guard !accounts.isEmpty else {
            store.selectAccount(nil, provider: .coolify)
            return
        }
        
        if let selectedID = store.coolifyAccount?.id,
           accounts.contains(where: { $0.id == selectedID }) {
            return
        }
        
        store.selectAccount(accounts.first?.id, provider: .coolify)
    }
    
    private func addAccount() {
        newAccount = ProviderAccount(provider: .coolify)
    }
    
    private func deleteAccounts(at offsets: IndexSet) {
        let accountsToDelete = offsets.compactMap { index in
            accounts.indices.contains(index) ? accounts[index] : nil
        }
        guard !accountsToDelete.isEmpty else { return }
        
        let deletingSelected = accountsToDelete.contains { $0.id == store.coolifyAccount?.id }
        let selectedID = store.coolifyAccount?.id
        
        AccountDeletion.delete(accountsToDelete, from: modelContext)
        
        saveChanges(selecting: deletingSelected ? nil : selectedID)
    }
    
    private func deleteAccount(_ account: ProviderAccount) {
        let deletingSelected = account.id == store.coolifyAccount?.id
        let selectedID = store.coolifyAccount?.id
        
        AccountDeletion.delete([account], from: modelContext)
        
        saveChanges(selecting: deletingSelected ? nil : selectedID)
    }
    
    private func save() async {
        if let account = selectedAccount, !account.demoMode {
            guard proxySettings.save(account: account) else { return }
            
            guard secretVM.save(account: account) else {
                // The new account may never be saved, so do not leave its proxy credentials behind
                if newAccount != nil {
                    try? CoolifyProxyKeychain.delete(accountID: account.id)
                }
                return
            }
        }
        
        if let newAccount {
            modelContext.insert(newAccount)
            saveChanges(selecting: newAccount.id)
            store.lastTab = .coolify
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
            store.selectAccount(id, provider: .coolify)
        }
        
        store.refreshSelection(for: .coolify)
        store.bumpRefreshToken(for: .coolify)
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
    CoolifyAuthView()
        .darkSchemePreferred()
        .environmentObject(ValueStore())
        .modelContainer(PreviewModelContainer.inMemory)
}
