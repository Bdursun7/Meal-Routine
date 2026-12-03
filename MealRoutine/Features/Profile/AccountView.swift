import AuthenticationServices
import SwiftData
import SwiftUI

struct AccountView: View {
    @Environment(\.modelContext) private var modelContext
    @State private var auth = AuthSession.shared
    @State private var migration = LocalMigrationCenter.shared
    @State private var providerPendingUnlink: String?
    @State private var confirmsDeletion = false
    @State private var nameDraft = ""

    var body: some View {
        Form {
            if auth.isWorking {
                Section {
                    HStack {
                        ProgressView()
                        Text("Hesap eşitleniyor…")
                    }
                    .accessibilityLabel("Hesap eşitleniyor")
                }
            }
            if let message = auth.statusMessage, !message.isEmpty {
                Section {
                    Text(message)
                        .font(.footnote)
                        .foregroundStyle(Theme.secondaryText)
                }
            }
            if auth.account == nil {
                Section {
                    Text("Giriş yapınca kişisel tariflerin ve yemek hafızan bu hesaba bağlanabilir. Ev halkı ayrı kalır.")
                        .font(.footnote)
                        .foregroundStyle(Theme.secondaryText)
                    AccountSignInButtons()
                } header: {
                    Text("Giriş")
                }
            } else {
                Section {
                    LabeledTextField(
                        title: "Profil adı",
                        prompt: "Görünen adın",
                        text: $nameDraft,
                        identifier: "account.name"
                    )
                    ProminentSaveButton(
                        title: "Görünen adı kaydet",
                        isDirty: nameIsDirty,
                        identifier: "account.name.save"
                    ) {
                        let draft = nameDraft.trimmingCharacters(in: .whitespacesAndNewlines)
                        Task {
                            await auth.saveDisplayName(draft)
                            guard auth.account?.displayName.trimmingCharacters(in: .whitespacesAndNewlines) == draft else { return }
                            HouseholdSession.shared.applyOwnDisplayName(draft, in: modelContext)
                            await HouseholdSession.shared.refresh(in: modelContext)
                        }
                    }
                } header: {
                    Text("Profil adı")
                } footer: {
                    Text("Bu ad hesapta ve ev halkında görünür.")
                }
                Section {
                    if auth.identities.isEmpty {
                        Text("Bağlı giriş yok.")
                            .foregroundStyle(Theme.secondaryText)
                    }
                    ForEach(auth.identities) { identity in
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(alignment: .center, spacing: 8) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(providerTitle(identity.provider))
                                        .font(.body.weight(.semibold))
                                    if identity.isPrivateRelay {
                                        Text("Gizli e-posta")
                                            .font(.footnote)
                                            .foregroundStyle(Theme.secondaryText)
                                    } else if let email = identity.email, !email.isEmpty {
                                        Text(email)
                                            .font(.footnote)
                                            .foregroundStyle(Theme.secondaryText)
                                    }
                                }
                                Spacer(minLength: 8)
                                Text(providerBadge(identity.provider))
                                    .font(.caption.weight(.semibold))
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .background(Theme.accent.opacity(0.15), in: Capsule())
                                    .foregroundStyle(Theme.accentText)
                            }
                            .accessibilityElement(children: .combine)
                            .accessibilityLabel(providerAccessibility(identity))
                            if auth.identities.count > 1 {
                                Button("\(providerTitle(identity.provider)) bağlantısını kaldır", role: .destructive) {
                                    providerPendingUnlink = identity.provider
                                }
                                .buttonStyle(.borderless)
                            }
                        }
                    }
                } header: {
                    Text("Bağlı giriş yöntemleri")
                } footer: {
                    Text("Her satır bir giriş yöntemi. Rozet o yöntemin bu hesapta açık olduğunu gösterir.")
                }
                linkSection
                Section {
                    Button("Oturumu kapat", role: .destructive) {
                        Task { await auth.signOut() }
                    }
                    .accessibilityIdentifier("account.signOut")
                }
                privacySection
                migrationSection
            }
            if auth.account == nil, HouseholdTestMode.shared.isEnabled {
                migrationSection
            }
        }
        .mealDismissKeyboardOnScroll()
        .navigationTitle("Hesap")
        .navigationBarTitleDisplayMode(.inline)
        // Centered system alert. confirmationDialog anchors under the nav bar on iOS 18+.
        .alert(
            "Bu girişi kaldırmak istiyor musun?",
            isPresented: Binding(
                get: { providerPendingUnlink != nil },
                set: { if !$0 { providerPendingUnlink = nil } }
            )
        ) {
            Button("Kaldır", role: .destructive) {
                let provider = providerPendingUnlink
                providerPendingUnlink = nil
                guard let provider else { return }
                Task { await auth.unlink(provider) }
            }
            Button("Vazgeç", role: .cancel) {
                providerPendingUnlink = nil
            }
        }
        .alert(
            AccountPrivacyCopy.confirmTitle,
            isPresented: $confirmsDeletion
        ) {
            Button(AccountPrivacyCopy.deleteButton, role: .destructive) {
                Task {
                    await auth.deleteAccount()
                    if auth.account == nil {
                        PantryAccountPrivacy.eraseLocal(in: modelContext)
                    }
                }
            }
            .accessibilityIdentifier("account.deleteConfirm")
            Button(AccountPrivacyCopy.cancelButton, role: .cancel) {}
        } message: {
            Text(AccountPrivacyCopy.confirmBody)
        }
        .task {
            await auth.restore()
            if nameDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                nameDraft = auth.account?.displayName ?? ""
            }
            await migration.runIfNeeded(in: modelContext)
        }
        .onChange(of: auth.account?.displayName) { old, name in
            let trimmed = nameDraft.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty || trimmed == (old ?? "") {
                nameDraft = name ?? ""
            }
        }
    }

    @ViewBuilder
    private var privacySection: some View {
        Section {
            Button(AccountPrivacyCopy.exportButton) {
                Task { await auth.exportAccount() }
            }
            .accessibilityIdentifier("account.export")
            if let url = auth.exportedFile {
                ShareLink(item: url) {
                    Text("Dışa aktarılan dosyayı paylaş")
                }
                .accessibilityIdentifier("account.exportShare")
            }
            Button(AccountPrivacyCopy.deleteButton, role: .destructive) {
                confirmsDeletion = true
            }
            .accessibilityIdentifier("account.delete")
        } header: {
            Text("Veriler ve hesap")
        } footer: {
            Text(AccountPrivacyCopy.confirmBody)
        }
    }

    @ViewBuilder
    private var migrationSection: some View {
        Section {
            Text(migration.record.headline)
                .accessibilityIdentifier("migration.progress")
            Text("Tarif: \(migration.record.recipes)")
            Text("Yemek hafızası: \(migration.record.memories)")
            Text("Geçmiş: \(migration.record.history)")
            if migration.record.phase == .failed {
                Button("Yeniden dene") {
                    Task { await migration.runIfNeeded(in: modelContext) }
                }
                .accessibilityIdentifier("migration.retry")
            }
            if HouseholdTestLaunch.showsTestModeControls, HouseholdTestMode.shared.isEnabled {
                Button("Test aktarımını dene") {
                    Task { await migration.runFake(in: modelContext) }
                }
                .accessibilityIdentifier("migration.testRun")
            }
        } header: {
            Text("Aktarım")
        }
    }

    private var savedDisplayName: String {
        auth.account?.displayName.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    }

    private var nameIsDirty: Bool {
        let draft = nameDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        return !draft.isEmpty && draft != savedDisplayName
    }

    private func providerTitle(_ provider: String) -> String {
        switch provider {
        case "apple": "Apple ile giriş"
        case "google": "Google ile giriş"
        case "dev": "Yerel test oturumu"
        default: AuthProviderLabel.title(provider)
        }
    }

    private func providerBadge(_ provider: String) -> String {
        provider == "dev" ? "Aktif" : "Bağlı"
    }

    private func providerAccessibility(_ identity: AuthIdentityDTO) -> String {
        var parts = [providerTitle(identity.provider), providerBadge(identity.provider)]
        if identity.isPrivateRelay {
            parts.append("Gizli e-posta")
        } else if let email = identity.email, !email.isEmpty {
            parts.append(email)
        }
        return parts.joined(separator: ", ")
    }

    @ViewBuilder
    private var linkSection: some View {
        let linked = Set(auth.identities.map(\.provider))
        let googleOffered = !linked.contains("google") && AccountSignInButtons.offersGoogle
        if !linked.contains("apple") || googleOffered {
            Section {
                if !linked.contains("apple") {
                    if HouseholdTestLaunch.allowsAppleServices {
                        Text("Apple hesabını bağla")
                            .font(.footnote)
                            .foregroundStyle(Theme.secondaryText)
                        SignInWithAppleButton(.continue) { request in
                            request.requestedScopes = [.fullName, .email]
                        } onCompletion: { result in
                            Task { await auth.completeApple(result, linking: true) }
                        }
                        .frame(height: 44)
                        .accessibilityLabel("Apple hesabını bağla")
                    } else {
                        Text("Bu derleme Apple ile girişi imzalamaz. Bağlamak için Apple yetkisi olan derlemeyi kullan.")
                            .font(.footnote)
                            .foregroundStyle(Theme.secondaryText)
                    }
                }
                if !linked.contains("google"), AccountSignInButtons.offersGoogle {
                    if MealRoutineConfig.googleClientID.isEmpty {
                        Text(MealRoutineConfig.googleClientMissingMessage)
                            .font(.footnote)
                            .foregroundStyle(Theme.secondaryText)
                    } else {
                        Button("Google bağla") {
                            Task { await auth.linkGoogle() }
                        }
                        .accessibilityIdentifier("account.linkGoogle")
                    }
                }
            } header: {
                Text("Başka giriş bağla")
            }
        }
    }
}

struct AccountSignInButtons: View {
    @State private var auth = AuthSession.shared

    /// Release hides the developer hint when no Google client id is compiled in.
    static var offersGoogle: Bool {
        if !MealRoutineConfig.googleClientID.isEmpty { return true }
        #if DEBUG
        return true
        #else
        return false
        #endif
    }

    var body: some View {
        if HouseholdTestLaunch.allowsAppleServices {
            SignInWithAppleButton(.signIn) { request in
                request.requestedScopes = [.fullName, .email]
            } onCompletion: { result in
                Task { await auth.completeApple(result, linking: false) }
            }
            .frame(height: 44)
            .accessibilityLabel("Apple ile giriş yap")
        } else {
            Text("Bu derleme Apple ile girişi imzalamaz. Ücretsiz deneme için Yerel test girişi sunucuya gider.")
                .font(.footnote)
                .foregroundStyle(Theme.secondaryText)
        }

        if MealRoutineConfig.googleClientID.isEmpty {
            #if DEBUG
            Text(MealRoutineConfig.googleClientMissingMessage)
                .font(.footnote)
                .foregroundStyle(Theme.secondaryText)
                .accessibilityIdentifier("auth.googleMissing")
            #endif
        } else {
            Button("Google ile giriş") {
                Task { await auth.signInWithGoogle() }
            }
            .accessibilityIdentifier("auth.google")
        }

        #if HOUSEHOLD_LOCAL
        Button("Yerel test girişi") {
            Task { await auth.signInLocalTest() }
        }
        .accessibilityIdentifier("auth.localTestSignIn")
        #endif
    }
}
