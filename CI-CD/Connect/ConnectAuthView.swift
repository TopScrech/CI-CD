import ScrechKit
import SwiftData
import UniformTypeIdentifiers
import OSLog

struct ConnectAuthView: View {
    @State private var secretVM = AccountSecretVM()
    /// A new account that stays out of the model context until the user taps Save
    @State private var newAccount: ProviderAccount?
    @EnvironmentObject private var store: ValueStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    
    @Query(
        filter: #Predicate<ProviderAccount> { $0.providerRawValue == "connect" },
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
        _newAccount = State(initialValue: addsAccount ? ProviderAccount(provider: .connect) : nil)
        self.showsAccountPicker = showsAccountPicker
        self.onDismiss = onDismiss
    }
    
    @State private var showPicker = false
    
    private var selectedAccount: ProviderAccount? {
        if let newAccount {
            return newAccount
        }
        
        if let selectedID = store.connectAccount?.id,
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
                ContentUnavailableView("No Connect accounts", systemImage: "person.crop.circle.badge.plus")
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
            store.refreshSelection(for: .connect)
        }
        .onChange(of: accounts.map(\.id)) {
            ensureAccountSelection()
            store.refreshSelection(for: .connect)
        }
        .fileImporter(
            isPresented: $showPicker,
            allowedContentTypes: [UTType(filenameExtension: "p8")!],
            allowsMultipleSelection: false
        ) { result in
            switch result {
            case .success(let urls):
                processImportedFile(urls)
                
            case .failure(let error):
                Logger().error("Failed to pick file: \(error)")
            }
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
                        store.selectAccount(account.id, provider: .connect)
                    } label: {
                        HStack {
                            Text(account.effectiveName)
                            
                            Spacer()
                            
                            if newAccount == nil, store.connectAccount?.id == account.id {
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
    
    @ViewBuilder
    private func credentialsSection(_ account: ProviderAccount) -> some View {
        @Bindable var account = account
        @Bindable var secretVM = secretVM
        
        Section {
            HStack {
                TextField("Issuer ID", text: $account.issuerID)
                    .autocorrectionDisabled()
                    .onChange(of: account.issuerID, account.touch)
#if !os(macOS)
                    .textInputAutocapitalization(.none)
#endif
            }
            
            PlaceholderTextEditor(String(localized: "Private key"), text: $secretVM.secret)
                .autocorrectionDisabled()
#if !os(macOS)
                .textInputAutocapitalization(.none)
#endif
            TextField("Private Key ID", text: $account.privateKeyID)
                .autocorrectionDisabled()
                .onChange(of: account.privateKeyID, account.touch)
#if !os(macOS)
                .textInputAutocapitalization(.none)
#endif
            Button("Import from Files", systemImage: "document.badge.plus") {
                showPicker = true
            }
            .foregroundStyle(.foreground)

            if let errorMessage = secretVM.errorMessage {
                Text(errorMessage)
                    .foregroundStyle(.red)
            }
        } header: {
            Text("Credentials")
        } footer: {
            Text("You need an API key with the 'Admin' role from App Store Connect to start builds with external deployments. API keys with the 'Developer' role cannot be used for this")
        }
    }
    
    private func ensureAccountSelection() {
        guard !accounts.isEmpty else {
            store.selectAccount(nil, provider: .connect)
            return
        }
        
        if let selectedID = store.connectAccount?.id,
           accounts.contains(where: { $0.id == selectedID }) {
            return
        }
        
        store.selectAccount(accounts.first?.id, provider: .connect)
    }
    
    private func addAccount() {
        newAccount = ProviderAccount(provider: .connect)
    }
    
    private func deleteAccounts(at offsets: IndexSet) {
        let accountsToDelete = offsets.compactMap { index in
            accounts.indices.contains(index) ? accounts[index] : nil
        }
        guard !accountsToDelete.isEmpty else { return }
        
        let deletingSelected = accountsToDelete.contains { $0.id == store.connectAccount?.id }
        let selectedID = store.connectAccount?.id
        
        AccountDeletion.delete(accountsToDelete, from: modelContext)
        
        saveChanges(selecting: deletingSelected ? nil : selectedID)
    }
    
    private func deleteAccount(_ account: ProviderAccount) {
        let deletingSelected = account.id == store.connectAccount?.id
        let selectedID = store.connectAccount?.id
        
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
            store.lastTab = .connect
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
            store.selectAccount(id, provider: .connect)
        }
        
        store.refreshSelection(for: .connect)
        store.bumpRefreshToken(for: .connect)
    }
    
    private func accountModel(for id: UUID) -> ProviderAccount? {
        var descriptor = FetchDescriptor<ProviderAccount>(
            predicate: #Predicate { $0.id == id }
        )
        descriptor.fetchLimit = 1
        
        return try? modelContext.fetch(descriptor).first
    }
    
    private func processImportedFile(_ urls: [URL]) {
        guard let url = urls.first, let account = selectedAccount else {
            return
        }
        
        do {
            secretVM.secret = try readP8File(url)
        } catch {
            Logger().error("Failed to read private key file: \(error)")
            secretVM.present(error)
            return
        }
        
        let keyId = url.lastPathComponent
            .replacing("AuthKey_", with: "")
            .replacing(".p8", with: "")
        
        guard newAccount == nil else {
            account.privateKeyID = keyId
            return
        }
        
        guard secretVM.save(account: account) else { return }
        account.privateKeyID = keyId
        saveChanges()
    }
    
    private func readP8File(_ url: URL) throws -> String {
        let access = url.startAccessingSecurityScopedResource()
        
        defer {
            if access {
                url.stopAccessingSecurityScopedResource()
            }
        }
        
        return try String(contentsOf: url, encoding: .utf8)
            .components(separatedBy: .newlines)
            .filter { line in
                !line.trimmingCharacters(in: .whitespaces).isEmpty &&
                line != "-----BEGIN PRIVATE KEY-----" &&
                line != "-----END PRIVATE KEY-----"
            }
            .joined()
    }
}

#Preview {
    ConnectAuthView()
        .darkSchemePreferred()
        .environmentObject(ValueStore())
        .modelContainer(PreviewModelContainer.inMemory)
}
