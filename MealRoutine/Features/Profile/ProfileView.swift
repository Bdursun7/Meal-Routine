import SwiftData
import SwiftUI

struct ProfileView: View {
    var isTabSelected: Bool
    @Environment(\.modelContext) private var modelContext
    @AppStorage(AppAppearance.storageKey) private var appearance = AppAppearance.system
    @Query private var prefs: [UserPrefs]
    @Query private var recipes: [Recipe]
    @Query private var feedback: [RecipeFeedback]
    @State private var viewModel = ProfileViewModel()
    @State private var household = HouseholdSession.shared
    @State private var auth = AuthSession.shared
    @State private var notificationSync = NotificationSync.shared
    @State private var showsProfile = false
    @State private var testMode = HouseholdTestMode.shared
    @State private var migration = LocalMigrationCenter.shared
    @State private var versionTaps = 0
    @State private var lastVersionTap = Date.distantPast
    @State private var showsServerAddress = false
    @State private var confirmsWeekRebuild = false
    @State private var weekRebuildPulse = 0
    @State private var avatars = AvatarLibrary.shared
    @AppStorage("mealroutine.analyticsOptOut") private var analyticsOptOut = false
    @AppStorage("mealroutine.crashReportsOptIn") private var crashReports = false

    var body: some View {
        NavigationStack {
            Group {
                if isTabSelected && showsProfile {
                    profileForm
                } else {
                    Theme.canvas
                }
            }
            .mrLeadingTitle("Profil")
        }
        .task(id: isTabSelected) {
            if !isTabSelected {
                showsProfile = false
                return
            }
            await Task.yield()
            guard !Task.isCancelled else { return }
            viewModel.load(prefs.min { $0.createdAt < $1.createdAt })
            migration.refresh(accountId: AuthSession.shared.account?.id, in: modelContext)
            showsProfile = true
            await migration.runIfNeeded(in: modelContext)
        }
    }

    private var analyticsEnabled: Binding<Bool> {
        Binding(
            get: { !analyticsOptOut },
            set: { enabled in
                analyticsOptOut = !enabled
                ProductEventQueue.setOptedOut(!enabled)
                if enabled {
                    Task { await ProductEventSync.flushIfAllowed() }
                }
            }
        )
    }

    private var crashReportsEnabled: Binding<Bool> {
        Binding(
            get: { crashReports },
            set: { enabled in
                crashReports = enabled
                DiagnosticQueue.setUploadEnabled(enabled)
            }
        )
    }

    private var profileForm: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.gutterXL) {
                identityCard
                profileSection(title: "Tercihlerim") {
                    profileDestination(
                        title: "Yemek Hafızam",
                        subtitle: "Puanlar ve sevdiğin lezzetler",
                        systemImage: "sparkles",
                        hint: "Favorileri, alışkanlıkları ve kaçınılanları açar"
                    ) {
                        memoryPage
                    }
                    profileDestination(
                        title: "Bildirimler & SKT",
                        subtitle: notificationSync.preferences.masterEnabled ? "Açık" : "Kapalı",
                        systemImage: "bell",
                        identifier: "notifications.open"
                    ) {
                        NotificationsView()
                    }
                    profileDestination(
                        title: "Tercihlerim",
                        subtitle: "Sevmediğin malzemeler ve plan",
                        systemImage: "slider.horizontal.3"
                    ) {
                        preferencesPage
                    }
                }
                profileSection(title: "Hesap ve uygulama") {
                    profileDestination(
                        title: "Hesap & Senkronizasyon",
                        subtitle: accountSubtitle,
                        systemImage: "cloud",
                        identifier: "account.open",
                        hint: "Bağlı girişler, çıkış ve oturum"
                    ) {
                        AccountView()
                    }
                    profileDestination(
                        title: "Uygulama Ayarları",
                        subtitle: appearance.title,
                        systemImage: "gearshape",
                        identifier: "profile.settings"
                    ) {
                        appSettingsPage
                    }
                }
            }
            .padding(Theme.pageMargin)
        }
        .mrLeadingTitle("Profil")
        .mealCanvas()
        .mealDismissKeyboardOnScroll()
        .profileAlerts(
            viewModel: viewModel,
            confirmsWeekRebuild: $confirmsWeekRebuild,
            weekRebuildPulse: $weekRebuildPulse,
            showsServerAddress: $showsServerAddress
        )
    }

    private var identityCard: some View {
        MRCard {
            VStack(alignment: .leading, spacing: Theme.gutterMD) {
                HStack(spacing: 14) {
                    ProfileAvatarControl(
                        name: profileName,
                        accountId: profileAccountId,
                        serverVersion: ownAvatarVersion
                    ) { version in
                        household.applyOwnAvatarVersion(version, in: modelContext)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(profileName)
                            .themeText(.headlineMd)
                            .foregroundStyle(Theme.onSurface)
                            .lineLimit(1)
                        Text(profileSubtitle)
                            .themeText(.bodySm)
                            .foregroundStyle(Theme.onSurfaceVariant)
                            .lineLimit(2)
                        if let notice = avatars.notice, !notice.isEmpty {
                            Text(notice)
                                .themeText(.bodySm)
                                .foregroundStyle(Theme.error)
                                .lineLimit(2)
                        }
                    }
                    if HouseholdTestLaunch.showsTestModeControls, testMode.isEnabled {
                        HouseholdTestBadge()
                    }
                }
                HStack(spacing: 10) {
                    NavigationLink {
                        CookingHistoryView(thisMonthOnly: true)
                    } label: {
                        statTile(value: "\(cookedThisMonth) tarif", caption: "Bu ay pişirildi", emphasize: true)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("profile.stat.cooked")
                    .accessibilityHint("Bu ay pişirilen tarifleri açar")
                    NavigationLink {
                        MealMemoryView(initialBucket: .loved)
                    } label: {
                        statTile(value: "\(lovedCount) favori", caption: "Yemek hafızanda", emphasize: false)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("profile.stat.favorites")
                    .accessibilityHint("Sevdiğin tarifleri açar")
                }
            }
        }
    }

    private func statTile(value: String, caption: String, emphasize: Bool) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value)
                .themeText(.titleMd)
                .foregroundStyle(emphasize ? Theme.primary : Theme.onSurface)
            Text(caption)
                .themeText(.bodySm)
                .foregroundStyle(Theme.onSurfaceVariant)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(Theme.surfaceContainerLow, in: RoundedRectangle(cornerRadius: Theme.radiusLg, style: .continuous))
    }

    private func profileSection<Content: View>(
        title: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: Theme.gutterSM) {
            Text(title)
                .themeText(.titleMd)
                .foregroundStyle(Theme.onSurface)
                .padding(.horizontal, 4)
                .accessibilityAddTraits(.isHeader)
            profileCard(content: content)
        }
    }

    private func profileCard<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        VStack(spacing: 0) {
            content()
        }
        .background(Theme.surfaceContainerLowest)
        .clipShape(RoundedRectangle(cornerRadius: Theme.radiusXl, style: .continuous))
    }

    private func profileDestination<Destination: View>(
        title: String,
        subtitle: String,
        systemImage: String,
        identifier: String? = nil,
        hint: String? = nil,
        @ViewBuilder destination: () -> Destination
    ) -> some View {
        NavigationLink {
            destination()
        } label: {
            HStack(spacing: 12) {
                Image(systemName: systemImage)
                    .font(.system(.body, weight: .semibold))
                    .foregroundStyle(Theme.primary)
                    .frame(width: 36, height: 36)
                    .background(Theme.primaryContainer, in: RoundedRectangle(cornerRadius: Theme.radiusSm, style: .continuous))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .themeText(.titleMd)
                        .foregroundStyle(Theme.onSurface)
                    Text(subtitle)
                        .themeText(.bodySm)
                        .foregroundStyle(Theme.onSurfaceVariant)
                        .lineLimit(2)
                }
                Spacer(minLength: 8)
                Image(systemName: "chevron.right")
                    .font(.system(.footnote, weight: .semibold))
                    .foregroundStyle(Theme.onSurfaceVariant)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, Theme.pageMargin)
            .padding(.vertical, 14)
            .overlay(alignment: .bottom) {
                Rectangle()
                    .fill(Theme.outlineVariant.opacity(0.55))
                    .frame(height: 1)
                    .padding(.leading, 64)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(identifier ?? title)
        .accessibilityHint(hint ?? subtitle)
    }

    private var memoryPage: some View {
        MealMemoryView()
            .mrLeadingTitle("Yemek Hafızam")
            .mealCanvas()
    }

    private var preferencesPage: some View {
        @Bindable var viewModel = self.viewModel
        return ScrollView {
            VStack(alignment: .leading, spacing: Theme.gutterMD) {
            if household.isHouseholdMode {
                MRSettingsSection("Ev halkı") {
                    Text("Ortak hafta, Ev Halkı > Ev tercihleri'ndeki herkesin tercihleriyle kurulur. Bu sayfadaki ayarlar kişisel planın içindir; ortak haftayı değiştirmez.")
                        .themeText(.bodySm)
                        .foregroundStyle(Theme.onSurfaceVariant)
                    if let userId = household.account?.id {
                        NavigationLink {
                            HouseholdMemberPreferenceEditor(memberId: userId)
                        } label: {
                            settingsLink(title: "Ev tercihlerimi düzenle", systemImage: "person.2")
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("profile.householdPreferences")
                    }
                }
            }
            MRSettingsSection("Sevmediğin malzemeler") {
                IngredientChipPicker(
                    selectedIds: dislikedBinding,
                    searchPrompt: "Malzeme ara",
                    searchIdentifier: "profile.disliked.search",
                    titleForID: { id in
                        DislikeChipMerge.group(containing: id)?.name
                            ?? HouseholdPreferenceChoices.ingredientTitle(id)
                    }
                )
                Text("Sevmediğin malzemeler sonraki hafta planlarına ve yemek değişimlerine girmez. Bu kesin bir filtredir. Kurulum yeniden açılmaz.")
                    .font(MealFont.text(.footnote))
                    .foregroundStyle(Theme.onSurfaceVariant)
            }
            MRSettingsSection("Ev") {
                Stepper(value: $viewModel.householdSize, in: HouseholdSizeLimits.range) {
                    HStack {
                        Text("Kişi sayısı")
                        Spacer()
                        Text("\(viewModel.householdSize)")
                            .foregroundStyle(Theme.secondaryText)
                    }
                }
                .accessibilityLabel("Kişi sayısı, \(viewModel.householdSize)")
                Picker("Akşam sayısı", selection: $viewModel.evenings) {
                    ForEach(EveningCountOptions.values, id: \.self) { count in
                        Text(EveningCountOptions.label(count)).tag(count)
                    }
                }
                Picker("En fazla pişirme", selection: $viewModel.maxCookMinutes) {
                    ForEach(CookTimeOptions.minutes, id: \.self) { minutes in
                        Text(CookTimeOptions.label(minutes)).tag(minutes)
                    }
                }
                Button("Porsiyonu kaydet") {
                    viewModel.savePortions(in: modelContext)
                }
                .buttonStyle(.mr(.secondary, expands: true))
                if household.isHouseholdMode {
                    Text("Ortak haftanın porsiyonu ev halkındaki kişi sayısından gelir. Buradaki sayı kişisel planın için saklanır.")
                        .themeText(.bodySm)
                        .foregroundStyle(Theme.onSurfaceVariant)
                } else {
                    Text("Kişi sayısını kaydetmek bu haftanın her akşamını aynı porsiyona çeker. Tarif detayı ve market aynı sayıyı kullanır. Miktarı değişen satırın işareti kalkar; aynı miktar işaretli kalır.")
                        .themeText(.bodySm)
                        .foregroundStyle(Theme.onSurfaceVariant)
                    Button("Bu haftayı yeniden kur", role: .destructive) {
                        confirmsWeekRebuild = true
                    }
                    .buttonStyle(.mr(.secondary, expands: true))
                    Text("Yeniden kurmak bu haftanın yemeklerini ve market listesini baştan yazar. Az önce planlanan tarifler bir sonraki kurulumda geride kalır.")
                        .themeText(.bodySm)
                        .foregroundStyle(Theme.onSurfaceVariant)
                }
            }
            MRSettingsSection("Sonraki plan") {
                Picker("Keşif", selection: $viewModel.discovery) {
                    ForEach(DiscoveryLevel.allCases) { level in
                        Text(level.title).tag(level)
                    }
                }
                Text(viewModel.discovery.detail)
                    .themeText(.bodySm)
                    .foregroundStyle(Theme.onSurfaceVariant)
                Picker("Tekrar", selection: $viewModel.repetition) {
                    ForEach(RepeatPreference.allCases) { level in
                        Text(level.title).tag(level)
                    }
                }
                Text(viewModel.repetition.detail)
                    .themeText(.bodySm)
                    .foregroundStyle(Theme.onSurfaceVariant)
                Picker("Zorluk", selection: $viewModel.difficultyPreference) {
                    ForEach(DifficultyPreference.allCases) { level in
                        Text(level.title).tag(level)
                    }
                }
                Text(viewModel.difficultyPreference.detail)
                    .themeText(.bodySm)
                    .foregroundStyle(Theme.onSurfaceVariant)
                Picker("Hafta içi", selection: $viewModel.weekdayStyle) {
                    ForEach(WeekdayStyle.allCases) { level in
                        Text(level.title).tag(level)
                    }
                }
                Text(viewModel.weekdayStyle.detail)
                    .themeText(.bodySm)
                    .foregroundStyle(Theme.onSurfaceVariant)
                Text("Bu ayarlar bir sonraki plan kurulumunda kullanılır. Bu haftanın yemekleri kendiliğinden silinmez.")
                    .themeText(.bodySm)
                    .foregroundStyle(Theme.onSurfaceVariant)
            }
            }
            .padding(Theme.pageMargin)
            .onChange(of: viewModel.discovery) { _, _ in
                viewModel.savePlanning(in: modelContext)
            }
            .onChange(of: viewModel.repetition) { _, _ in
                viewModel.savePlanning(in: modelContext)
            }
            .onChange(of: viewModel.difficultyPreference) { _, _ in
                viewModel.savePlanning(in: modelContext)
            }
            .onChange(of: viewModel.weekdayStyle) { _, _ in
                viewModel.savePlanning(in: modelContext)
            }
        }
        .mrLeadingTitle("Tercihlerim")
        .mealCanvas()
        .mealDismissKeyboardOnScroll()
        .profileAlerts(
            viewModel: viewModel,
            confirmsWeekRebuild: $confirmsWeekRebuild,
            weekRebuildPulse: $weekRebuildPulse,
            showsServerAddress: $showsServerAddress
        )
    }

    private var appSettingsPage: some View {
        @Bindable var viewModel = self.viewModel
        return ScrollView {
            VStack(alignment: .leading, spacing: Theme.gutterMD) {
            MRSettingsSection("Görünüm") {
                Picker("Görünüm", selection: $appearance) {
                    ForEach(AppAppearance.allCases) { item in
                        Text(item.title).tag(item)
                    }
                }
                .pickerStyle(.segmented)
                .accessibilityHint("Açık, koyu veya sistem görünümünü seçer")
                Text("Sistem, telefonun açık veya koyu ayarını kullanır.")
                    .themeText(.bodySm)
                    .foregroundStyle(Theme.onSurfaceVariant)
            }
            MRSettingsSection(PantryCopy.screenTitle) {
                NavigationLink {
                    PantryView()
                } label: {
                    settingsLink(title: PantryCopy.screenTitle, systemImage: "shippingbox")
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("pantry.open")
                Text("Evde bulunan malzemeleri, miktarlarını ve son kullanma tarihlerini takip et. Hatırlatmalar Bildirimler ve SKT'de.")
                    .themeText(.bodySm)
                    .foregroundStyle(Theme.onSurfaceVariant)
            }
            MRSettingsSection("Katalog") {
                Text("\(recipes.count) akşam tarifi yerelde yüklü.")
                    .themeText(.bodyMd)
                Text("Öneri motoru süreye, sevmediğin malzemeye, yemek hafızana ve haftanın çeşitliliğine bakar. Ev halkı isteğe bağlıdır. Giriş Apple veya Google ile yapılır.")
                    .themeText(.bodySm)
                    .foregroundStyle(Theme.onSurfaceVariant)
            }
            MRSettingsSection("İstatistik", padding: 0) {
                Toggle("Ürün istatistikleri", isOn: analyticsEnabled)
                    .padding(.leading, Theme.gutterLG)
                    .padding(.vertical, Theme.gutterSM)
                    .accessibilityIdentifier("analytics.optOut")
                Text("Açıkken kurulum, plan, pişirme, hızlı kayıt, ev ve aktarım sayıları kendi sunucumuza gider. Tarif adı ve kişisel bilgi gitmez. Kapatınca bekleyen kayıtlar silinir.")
                    .themeText(.bodySm)
                    .foregroundStyle(Theme.onSurfaceVariant)
                    .padding(.horizontal, Theme.gutterLG)
                Toggle("Çökme raporları", isOn: crashReportsEnabled)
                    .padding(.leading, Theme.gutterLG)
                    .padding(.vertical, Theme.gutterSM)
                    .accessibilityIdentifier("diagnostics.optIn")
                Text("Kapalıyken çökme raporu gönderilmez. Açıkken yalnızca sayı ve hata türü gider. Yığın izi ve tarif metni gitmez.")
                    .themeText(.bodySm)
                    .foregroundStyle(Theme.onSurfaceVariant)
                    .padding(.horizontal, Theme.gutterLG)
                    .padding(.bottom, Theme.gutterMD)
            }
            MRSettingsSection {
                Button("Yerel veriyi sıfırla", role: .destructive) {
                    viewModel.isConfirmingReset = true
                }
                .buttonStyle(.mr(.destructive, expands: true))
                Text("Tercihler, haftalık plan, market listesi, yemek hafızası ve puanlar silinir. Tarif kataloğu kalır.")
                    .themeText(.bodySm)
                    .foregroundStyle(Theme.onSurfaceVariant)
            }
            MRSettingsSection("Hakkında ve Gizlilik") {
                NavigationLink {
                    PrivacyView()
                } label: {
                    settingsLink(title: "Hakkında ve Gizlilik", systemImage: "hand.raised")
                }
                .buttonStyle(.plain)
                .accessibilityHint("Tarif kaynaklarını, fotoğraf kredilerini ve gizliliği açıklar")
                Text("Sürüm \(appVersion)")
                    .themeText(.bodySm)
                    .foregroundStyle(Theme.onSurfaceVariant)
                    .onTapGesture(perform: registerVersionTap)
                    .accessibilityIdentifier("profile.version")
                    #if DEBUG
                    .accessibilityHint("Sunucu adresini açmak için yedi kez dokun")
                    #endif
            }
            }
            .padding(Theme.pageMargin)
        }
        .mrLeadingTitle("Uygulama Ayarları")
        .mealCanvas()
        .profileAlerts(
            viewModel: viewModel,
            confirmsWeekRebuild: $confirmsWeekRebuild,
            weekRebuildPulse: $weekRebuildPulse,
            showsServerAddress: $showsServerAddress
        )
    }

    private func settingsLink(title: String, systemImage: String) -> some View {
        HStack(spacing: Theme.gutterSM) {
            Image(systemName: systemImage)
                .font(.system(.body, weight: .semibold))
                .foregroundStyle(Theme.onSurface)
            Text(title)
                .themeText(.bodyMd)
                .foregroundStyle(Theme.onSurface)
            Spacer(minLength: Theme.gutterSM)
            Image(systemName: "chevron.right")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Theme.onSurfaceVariant)
        }
    }

    private var profileAccountId: String? {
        auth.account?.id ?? household.account?.id
    }

    private var ownAvatarVersion: Int? {
        guard let id = profileAccountId else { return nil }
        return household.snapshot.member(id)?.avatarVersion
    }

    private var profileName: String {
        if let account = auth.account {
            let title = AccountDisplayName.title(displayName: account.displayName, identities: auth.identities)
            if !title.isEmpty, title != "İsimsiz hesap" { return title }
        }
        let householdName = household.account?.displayName.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !householdName.isEmpty { return householdName }
        return "Misafir"
    }

    private var profileSubtitle: String {
        guard let house = household.snapshot.household else { return "Kişisel kullanım" }
        let role = household.snapshot.role(of: household.account?.id ?? "")
        let roleTitle = role == .owner ? "Ev sahibi" : "Üye"
        let name = house.name.trimmingCharacters(in: .whitespacesAndNewlines)
        if name.isEmpty { return roleTitle }
        return "\(name) · \(roleTitle)"
    }

    private var accountSubtitle: String {
        guard auth.account != nil else { return "Giriş yok" }
        let names = auth.identities.map { AuthProviderLabel.title($0.provider) }
        if names.isEmpty { return "Bağlı hesap" }
        return names.joined(separator: ", ")
    }

    private var cookedThisMonth: Int {
        let calendar = Calendar.current
        let now = Date()
        return feedback.filter { item in
            item.cooked && calendar.isDate(item.createdAt, equalTo: now, toGranularity: .month)
        }.count
    }

    private var lovedCount: Int {
        FeedbackIndex.latestRatings(in: feedback).values.filter { $0 == .loved }.count
    }

    private var appVersion: String {
        let short = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "2.0"
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "2"
        return "\(short) (\(build))"
    }

    private func registerVersionTap() {
        let now = Date()
        if now.timeIntervalSince(lastVersionTap) > 2 {
            versionTaps = 0
        }
        lastVersionTap = now
        versionTaps += 1
        if versionTaps >= 7 {
            versionTaps = 0
            showsServerAddress = true
        }
    }

    private var dislikedBinding: Binding<Set<String>> {
        Binding(
            get: { Set(viewModel.dislikedIDs) },
            set: { viewModel.saveDislikes(Array($0), in: modelContext) }
        )
    }
}

private struct ProfileAlertModifier: ViewModifier {
    @Bindable var viewModel: ProfileViewModel
    @Binding var confirmsWeekRebuild: Bool
    @Binding var weekRebuildPulse: Int
    @Binding var showsServerAddress: Bool
    @Environment(\.modelContext) private var modelContext

    func body(content: Content) -> some View {
        content
            .sensoryFeedback(.success, trigger: weekRebuildPulse)
            .alert("Bu haftayı yeniden kur?", isPresented: $confirmsWeekRebuild) {
                Button("Yeniden kur", role: .destructive) {
                    weekRebuildPulse += 1
                    viewModel.rebuildWeek(in: modelContext)
                }
                Button("Vazgeç", role: .cancel) {}
            } message: {
                Text("Bu haftanın yemekleri ve market listesi baştan yazılır. Az önce planlanan tarifler bir sonraki kurulumda geride kalır.")
            }
            .alert("Güncellendi", isPresented: statusIsPresented) {
                Button("Tamam", role: .cancel) {}
            } message: {
                Text(viewModel.statusMessage ?? "")
            }
            .alert("Kaydedilemedi", isPresented: errorIsPresented) {
                Button("Tamam", role: .cancel) {}
            } message: {
                Text(viewModel.errorMessage ?? "")
            }
            .alert("Yerel veriyi sıfırla?", isPresented: $viewModel.isConfirmingReset) {
                Button("Sıfırla", role: .destructive) {
                    viewModel.resetLocalData(in: modelContext)
                }
                Button("Vazgeç", role: .cancel) {}
            } message: {
                Text("Bu işlem geri alınamaz. Kurulum yeniden açılır.")
            }
            .sheet(isPresented: $showsServerAddress) {
                ServerAddressSheet()
            }
    }

    private var statusIsPresented: Binding<Bool> {
        Binding(
            get: { viewModel.statusMessage != nil },
            set: { isPresented in
                if !isPresented { viewModel.statusMessage = nil }
            }
        )
    }

    private var errorIsPresented: Binding<Bool> {
        Binding(
            get: { viewModel.errorMessage != nil },
            set: { isPresented in
                if !isPresented { viewModel.errorMessage = nil }
            }
        )
    }
}

private extension View {
    func profileAlerts(
        viewModel: ProfileViewModel,
        confirmsWeekRebuild: Binding<Bool>,
        weekRebuildPulse: Binding<Int>,
        showsServerAddress: Binding<Bool>
    ) -> some View {
        modifier(
            ProfileAlertModifier(
                viewModel: viewModel,
                confirmsWeekRebuild: confirmsWeekRebuild,
                weekRebuildPulse: weekRebuildPulse,
                showsServerAddress: showsServerAddress
            )
        )
    }
}

private enum RecipeLibraryKind {
    case loved
    case neverAgain

    var rating: MealRating {
        switch self {
        case .loved: .loved
        case .neverAgain: .never
        }
    }

    var title: String {
        switch self {
        case .loved: "Sevdiklerim"
        case .neverAgain: "Bir daha asla"
        }
    }

    var emptyTitle: String {
        switch self {
        case .loved: "Sevdiğin tarif yok"
        case .neverAgain: "Bir daha asla listen boş"
        }
    }

    var emptyDetail: String {
        switch self {
        case .loved: "Bir tarife Sevdim dersen burada durur."
        case .neverAgain: "Bir tarife Bir daha asla dersen sonraki planlarda çıkmaz ve burada durur."
        }
    }

    var systemImage: String {
        rating.systemImage
    }
}

struct CookingHistoryView: View {
    var thisMonthOnly = false
    @Query private var feedback: [RecipeFeedback]
    @Query private var recipes: [Recipe]

    private var rows: [RecipeFeedback] {
        let calendar = Calendar.current
        let now = Date()
        return feedback
            .filter(\.cooked)
            .filter { item in
                !thisMonthOnly || calendar.isDate(item.createdAt, equalTo: now, toGranularity: .month)
            }
            .sorted { $0.createdAt > $1.createdAt }
    }

    var body: some View {
        Group {
            if rows.isEmpty {
                ContentUnavailableView {
                    Label("Henüz pişirme yok", systemImage: "fork.knife")
                } description: {
                    Text("Bir tarifi pişirdiğinde tarih ve puan burada durur.")
                }
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: Theme.gutterMD) {
                        ForEach(rows, id: \.uuid) { item in
                            NavigationLink {
                                RecipeDetailView(route: RecipeRoute(slug: item.recipeSlug), allowsCookBar: false)
                            } label: {
                                MRCard {
                                    HStack(spacing: Theme.gutterSM) {
                                        VStack(alignment: .leading, spacing: 4) {
                                            Text(recipeName(item.recipeSlug))
                                                .themeText(.titleMd)
                                                .foregroundStyle(Theme.onSurface)
                                            Text("\(cookedDate(item.createdAt)) · \(item.rating.title)")
                                                .themeText(.bodySm)
                                                .foregroundStyle(Theme.onSurfaceVariant)
                                        }
                                        Spacer(minLength: Theme.gutterSM)
                                        Image(systemName: "chevron.right")
                                            .font(.system(size: 13, weight: .semibold))
                                            .foregroundStyle(Theme.onSurfaceVariant)
                                    }
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(Theme.pageMargin)
                }
            }
        }
        .background(Theme.background)
        .mrLeadingTitle(thisMonthOnly ? "Bu ay pişirilenler" : "Pişirme geçmişi")
    }

    private func recipeName(_ slug: String) -> String {
        recipes.first { $0.slug == slug }?.displayName ?? slug
    }

    private func cookedDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "tr_TR")
        formatter.dateStyle = .medium
        formatter.timeStyle = .none
        return formatter.string(from: date)
    }
}

private struct RatedRecipesView: View {
    var kind: RecipeLibraryKind
    @Query private var feedback: [RecipeFeedback]
    @Query private var recipes: [Recipe]

    private var slugs: [String] {
        let latest = FeedbackIndex.latestRatings(in: feedback)
        return latest.compactMap { slug, rating in
            rating == kind.rating ? slug : nil
        }
        .sorted { lhs, rhs in
            recipeName(lhs).localizedStandardCompare(recipeName(rhs)) == .orderedAscending
        }
    }

    var body: some View {
        Group {
            if slugs.isEmpty {
                ContentUnavailableView {
                    Label(kind.emptyTitle, systemImage: kind.systemImage)
                } description: {
                    Text(kind.emptyDetail)
                }
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: Theme.gutterMD) {
                        ForEach(slugs, id: \.self) { slug in
                            NavigationLink {
                                RecipeDetailView(route: RecipeRoute(slug: slug), allowsCookBar: false)
                            } label: {
                                MRCard {
                                    HStack(spacing: Theme.gutterSM) {
                                        Image(systemName: kind.systemImage)
                                            .font(.system(.body, weight: .semibold))
                                            .foregroundStyle(Theme.onSurface)
                                        Text(recipeName(slug))
                                            .themeText(.bodyMd)
                                            .foregroundStyle(Theme.onSurface)
                                        Spacer(minLength: Theme.gutterSM)
                                        Image(systemName: "chevron.right")
                                            .font(.system(size: 13, weight: .semibold))
                                            .foregroundStyle(Theme.onSurfaceVariant)
                                    }
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(Theme.pageMargin)
                }
            }
        }
        .background(Theme.background)
        .mrLeadingTitle(kind.title)
    }

    private func recipeName(_ slug: String) -> String {
        recipes.first { $0.slug == slug }?.displayName ?? slug
    }
}
