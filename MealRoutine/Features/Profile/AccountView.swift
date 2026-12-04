import AuthenticationServices
import SwiftData
import SwiftUI

struct AccountView: View {
    @Environment(\.modelContext) private var modelContext
    @State private var auth = AuthSession.shared
    @State private var household = HouseholdSession.shared
    @State private var migration = LocalMigrationCenter.shared
    @State private var providerPendingUnlink: String?
    @State private var confirmsDeletion = false
    @State private var confirmsSignOut = false
    @State private var nameDraft = ""
    @FocusState private var focusedField: AccountFocus?

    private enum AccountFocus: Hashable {
        case name
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.gutterXL) {
                if auth.isWorking {
                    HStack(spacing: Theme.gutterSM) {
                        ProgressView()
                        Text("Hesap eşitleniyor")
                            .themeText(.bodySm)
                            .foregroundStyle(Theme.onSurfaceVariant)
                    }
                    .accessibilityLabel("Hesap eşitleniyor")
                }
                if let message = auth.statusMessage, !message.isEmpty {
                    Text(message)
                        .themeText(.bodySm)
                        .foregroundStyle(Theme.onSurfaceVariant)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if auth.account == nil {
                    signInCard
                } else {
                    syncCard
                    nameCard
                    identityCard
                    linkCard
                    actionCard
                    privacyCard
                    migrationCard
                }
                if auth.account == nil, HouseholdTestMode.shared.isEnabled {
                    migrationCard
                }
            }
            .padding(Theme.pageMargin)
            .padding(.bottom, Theme.sectionSpacing)
        }
        .background(Theme.background.ignoresSafeArea())
        .mealDismissKeyboardOnScroll()
        .mealKeyboardDoneButton()
        .navigationTitle("Hesap & Senkronizasyon")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(Theme.background, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .principal) {
                Text("Hesap & Senkronizasyon")
                    .themeText(.headlineMd)
                    .foregroundStyle(Theme.onSurface)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .accessibilityAddTraits(.isHeader)
            }
        }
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
        .alert("Çıkış yapılsın mı?", isPresented: $confirmsSignOut) {
            Button("Çıkış yap", role: .destructive) {
                Task { await auth.signOut() }
            }
            .accessibilityIdentifier("account.signOutConfirm")
            Button("Vazgeç", role: .cancel) {}
        } message: {
            Text("Bu telefonda oturum kapanır. Hesabındaki tarifler durur.")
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

    private var syncCard: some View {
        MRCard {
            VStack(alignment: .leading, spacing: Theme.gutterMD) {
                HStack(spacing: Theme.gutterMD) {
                    Image(systemName: syncIsBroken ? "icloud.slash" : "checkmark.icloud.fill")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(syncIsBroken ? Theme.error : Theme.onSuccessContainer)
                        .frame(width: 44, height: 44)
                        .background(
                            syncIsBroken ? Theme.errorContainer : Theme.successContainer,
                            in: RoundedRectangle(cornerRadius: Theme.radiusLg, style: .continuous)
                        )
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(syncTitle)
                            .themeText(.titleMd)
                            .foregroundStyle(Theme.onSurface)
                        HouseholdSyncStatusLine(
                            status: household.syncStatus,
                            onRetry: { refreshSync() }
                        )
                    }
                }
                Button("Yenile") {
                    refreshSync()
                }
                .buttonStyle(.mr(.outline, shape: .pill))
                .accessibilityIdentifier("account.sync")
                .accessibilityHint("Hesabı ve ev halkını yeniden eşitler")
            }
        }
    }

    private var syncTitle: String {
        switch household.syncState {
        case .syncing: "Eşitleniyor"
        case .failed: "Eşitlenemedi"
        case .offline: "Çevrimdışı"
        case .unreachable: "Sunucuya ulaşılamıyor"
        case .sessionExpired: "Oturum sona erdi"
        case .idle: "Bulut senkronizasyonu"
        }
    }

    private var syncIsBroken: Bool {
        switch household.syncState {
        case .failed, .unreachable, .sessionExpired: true
        case .idle, .syncing, .offline: false
        }
    }

    private func refreshSync() {
        Task {
            await auth.restore()
            await household.syncNow(in: modelContext)
        }
    }

    private var nameCard: some View {
        VStack(alignment: .leading, spacing: Theme.gutterSM) {
            sectionTitle("Profil adı", subtitle: "Bu ad hesapta ve ev halkında görünür.")
            MRCard {
                VStack(alignment: .leading, spacing: Theme.gutterMD) {
                    MRTextField(
                        title: "Profil adı",
                        prompt: "Görünen adın",
                        text: $nameDraft,
                        identifier: "account.name",
                        capitalization: .words,
                        focus: $focusedField,
                        tag: .name
                    )
                    Button("Kaydet") {
                        let draft = nameDraft.trimmingCharacters(in: .whitespacesAndNewlines)
                        Task {
                            await auth.saveDisplayName(draft)
                            guard auth.account?.displayName.trimmingCharacters(in: .whitespacesAndNewlines) == draft else { return }
                            household.applyOwnDisplayName(draft, in: modelContext)
                            await household.refresh(in: modelContext)
                        }
                    }
                    .buttonStyle(.mr(.primary, expands: true))
                    .disabled(!nameIsDirty)
                    .accessibilityIdentifier("account.name.save")
                }
            }
        }
    }

    private var identityCard: some View {
        VStack(alignment: .leading, spacing: Theme.gutterSM) {
            sectionTitle("Bağlı giriş yöntemleri", subtitle: "Cihaz değiştirsen bile tariflerin ve kilerin bu hesaba bağlı kalır.")
            MRCard(padding: 0) {
                if auth.identities.isEmpty {
                    Text("Bağlı giriş yok.")
                        .themeText(.bodyMd)
                        .foregroundStyle(Theme.onSurfaceVariant)
                        .padding(Theme.gutterLG)
                } else {
                    VStack(spacing: 0) {
                        ForEach(Array(auth.identities.enumerated()), id: \.element.id) { index, identity in
                            if index > 0 {
                                Divider().overlay(Theme.outlineVariant.opacity(0.5))
                            }
                            identityRow(identity)
                        }
                    }
                }
            }
        }
    }

    private func identityRow(_ identity: AuthIdentityDTO) -> some View {
        VStack(alignment: .leading, spacing: Theme.gutterSM) {
            HStack(spacing: Theme.gutterMD) {
                Image(systemName: identity.provider == "apple" ? "apple.logo" : "person.crop.circle")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(identity.provider == "apple" ? Theme.inverseOnSurface : Theme.onSurface)
                    .frame(width: 36, height: 36)
                    .background(
                        identity.provider == "apple" ? Theme.inverseSurface : Theme.surfaceContainer,
                        in: RoundedRectangle(cornerRadius: Theme.radiusSm, style: .continuous)
                    )
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(providerTitle(identity.provider))
                        .themeText(.titleMd)
                        .foregroundStyle(Theme.onSurface)
                    if identity.isPrivateRelay {
                        Text("Gizli e-posta")
                            .themeText(.bodySm)
                            .foregroundStyle(Theme.onSurfaceVariant)
                    } else if let email = identity.email, !email.isEmpty {
                        Text(email)
                            .themeText(.bodySm)
                            .foregroundStyle(Theme.onSurfaceVariant)
                            .lineLimit(1)
                    }
                }
                Spacer(minLength: 8)
                MRBadge(title: providerBadge(identity.provider), tone: .pantryMatch)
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
        .padding(Theme.gutterLG)
    }

    private var signInCard: some View {
        VStack(alignment: .leading, spacing: Theme.gutterSM) {
            sectionTitle("Giriş", subtitle: "Giriş yapınca kişisel tariflerin ve yemek hafızan bu hesaba bağlanabilir. Ev halkı ayrı kalır.")
            MRCard {
                AccountSignInButtons()
            }
        }
    }

    @ViewBuilder
    private var linkCard: some View {
        let linked = Set(auth.identities.map(\.provider))
        let googleOffered = !linked.contains("google") && AccountSignInButtons.offersGoogle
        if !linked.contains("apple") || googleOffered {
            VStack(alignment: .leading, spacing: Theme.gutterSM) {
                sectionTitle("Başka giriş bağla")
                MRCard {
                    VStack(alignment: .leading, spacing: Theme.gutterMD) {
                        if !linked.contains("apple") {
                            if HouseholdTestLaunch.allowsAppleServices {
                                Text("Apple hesabını bağla")
                                    .themeText(.bodySm)
                                    .foregroundStyle(Theme.onSurfaceVariant)
                                SignInWithAppleButton(.continue) { request in
                                    request.requestedScopes = [.fullName, .email]
                                } onCompletion: { result in
                                    Task { await auth.completeApple(result, linking: true) }
                                }
                                .frame(height: 44)
                                .accessibilityLabel("Apple hesabını bağla")
                            } else {
                                Text("Bu derleme Apple ile girişi imzalamaz. Bağlamak için Apple yetkisi olan derlemeyi kullan.")
                                    .themeText(.bodySm)
                                    .foregroundStyle(Theme.onSurfaceVariant)
                            }
                        }
                        if !linked.contains("google"), AccountSignInButtons.offersGoogle {
                            if MealRoutineConfig.googleClientID.isEmpty {
                                Text(MealRoutineConfig.googleClientMissingMessage)
                                    .themeText(.bodySm)
                                    .foregroundStyle(Theme.onSurfaceVariant)
                            } else {
                                Button("Google bağla") {
                                    Task { await auth.linkGoogle() }
                                }
                                .buttonStyle(.mr(.outline, expands: true))
                                .accessibilityIdentifier("account.linkGoogle")
                            }
                        }
                    }
                }
            }
        }
    }

    private var actionCard: some View {
        VStack(spacing: Theme.gutterSM) {
            Button {
                confirmsSignOut = true
            } label: {
                Label("Çıkış yap", systemImage: "rectangle.portrait.and.arrow.right")
            }
            .buttonStyle(.mr(.outline, expands: true))
            .accessibilityIdentifier("account.signOut")
            Button {
                confirmsDeletion = true
            } label: {
                Label("Hesabı kalıcı olarak sil", systemImage: "trash")
            }
            .buttonStyle(.mr(.destructive, expands: true))
            .accessibilityIdentifier("account.delete")
        }
    }

    private var privacyCard: some View {
        VStack(alignment: .leading, spacing: Theme.gutterSM) {
            sectionTitle("Veriler ve hesap", subtitle: AccountPrivacyCopy.confirmBody)
            MRCard {
                VStack(alignment: .leading, spacing: Theme.gutterMD) {
                    Button(AccountPrivacyCopy.exportButton) {
                        Task { await auth.exportAccount() }
                    }
                    .buttonStyle(.mr(.outline, expands: true))
                    .accessibilityIdentifier("account.export")
                    if let url = auth.exportedFile {
                        ShareLink(item: url) {
                            Text("Dışa aktarılan dosyayı paylaş")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.mr(.outline, expands: true))
                        .accessibilityIdentifier("account.exportShare")
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var migrationCard: some View {
        VStack(alignment: .leading, spacing: Theme.gutterSM) {
            sectionTitle("Aktarım")
            MRCard {
                VStack(alignment: .leading, spacing: Theme.gutterSM) {
                    Text(migration.record.headline)
                        .themeText(.bodyMd)
                        .foregroundStyle(Theme.onSurface)
                        .accessibilityIdentifier("migration.progress")
                    Text("Tarif: \(migration.record.recipes)")
                        .themeText(.bodySm)
                        .foregroundStyle(Theme.onSurfaceVariant)
                    Text("Yemek hafızası: \(migration.record.memories)")
                        .themeText(.bodySm)
                        .foregroundStyle(Theme.onSurfaceVariant)
                    Text("Geçmiş: \(migration.record.history)")
                        .themeText(.bodySm)
                        .foregroundStyle(Theme.onSurfaceVariant)
                    if migration.record.phase == .failed {
                        Button("Yeniden dene") {
                            Task { await migration.runIfNeeded(in: modelContext) }
                        }
                        .buttonStyle(.mr(.outline, expands: true))
                        .accessibilityIdentifier("migration.retry")
                    }
                    if HouseholdTestLaunch.showsTestModeControls, HouseholdTestMode.shared.isEnabled {
                        Button("Test aktarımını dene") {
                            Task { await migration.runFake(in: modelContext) }
                        }
                        .buttonStyle(.mr(.outline, expands: true))
                        .accessibilityIdentifier("migration.testRun")
                    }
                }
            }
        }
    }

    private func sectionTitle(_ title: String, subtitle: String? = nil) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .themeText(.titleMd)
                .foregroundStyle(Theme.onSurface)
            if let subtitle {
                Text(subtitle)
                    .themeText(.bodySm)
                    .foregroundStyle(Theme.onSurfaceVariant)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.horizontal, 4)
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
        VStack(alignment: .leading, spacing: Theme.gutterMD) {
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
                    .themeText(.bodySm)
                    .foregroundStyle(Theme.onSurfaceVariant)
            }

            if MealRoutineConfig.googleClientID.isEmpty {
                #if DEBUG
                Text(MealRoutineConfig.googleClientMissingMessage)
                    .themeText(.bodySm)
                    .foregroundStyle(Theme.onSurfaceVariant)
                    .accessibilityIdentifier("auth.googleMissing")
                #endif
            } else {
                Button("Google ile giriş") {
                    Task { await auth.signInWithGoogle() }
                }
                .buttonStyle(.mr(.outline, expands: true))
                .accessibilityIdentifier("auth.google")
            }

            #if HOUSEHOLD_LOCAL
            Button("Yerel test girişi") {
                Task { await auth.signInLocalTest() }
            }
            .buttonStyle(.mr(.outline, expands: true))
            .accessibilityIdentifier("auth.localTestSignIn")
            #endif
        }
    }
}
