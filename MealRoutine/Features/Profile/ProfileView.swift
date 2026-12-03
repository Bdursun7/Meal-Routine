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
    @State private var showsProfile = false
    @State private var testMode = HouseholdTestMode.shared
    @State private var migration = LocalMigrationCenter.shared
    @State private var versionTaps = 0
    @State private var lastVersionTap = Date.distantPast
    @State private var showsServerAddress = false
    @State private var confirmsWeekRebuild = false
    @State private var weekRebuildPulse = 0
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
            .navigationTitle("Profil")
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

    private var migrationHoldsHousehold: Bool {
        LocalMigrationGate.blocksHousehold(
            testMode: testMode.isEnabled,
            apiConfigured: MealRoutineConfig.apiBaseURL != nil,
            signedIn: AuthSession.shared.account != nil,
            phase: migration.record.phase,
            hasEligibleData: migration.hasEligibleData
        )
    }

    private var profileForm: some View {
        @Bindable var viewModel = self.viewModel
            return Form {
                Section("Hesap") {
                    NavigationLink {
                        AccountView()
                    } label: {
                        Text("Hesap")
                    }
                    .accessibilityIdentifier("account.open")
                    .accessibilityHint("Bağlı girişler, çıkış ve oturum")
                    NavigationLink {
                        NotificationsView()
                    } label: {
                        Text("Bildirimler")
                    }
                    .accessibilityIdentifier("notifications.open")
                }

                Section("Ev halkı") {
                    NavigationLink {
                        if migrationHoldsHousehold {
                            LocalMigrationView()
                        } else {
                            HouseholdSettingsView()
                        }
                    } label: {
                        HStack {
                            Text("Birlikte planla")
                            Spacer()
                            if HouseholdTestLaunch.showsTestModeControls, testMode.isEnabled {
                                HouseholdTestBadge()
                            }
                        }
                    }
                    .accessibilityIdentifier("household.open")
                    .accessibilityHint("Ev halkı, davet ve ortak hafta")
                    Text(migrationHoldsHousehold
                         ? "Ev halkı, kişisel veriler hesaba aktarıldıktan sonra açılır."
                         : "Apple ile girişten sonra en fazla iki kişi aynı haftayı seçer. Kişisel yemek hafızan ev halkına taşınmaz.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                Section("Ev") {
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
                    Text("Kişi sayısını kaydetmek bu haftanın her akşamını aynı porsiyona çeker. Tarif detayı ve market aynı sayıyı kullanır. Miktarı değişen satırın işareti kalkar; aynı miktar işaretli kalır.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    Button("Bu haftayı yeniden kur", role: .destructive) {
                        confirmsWeekRebuild = true
                    }
                    Text("Yeniden kurmak bu haftanın yemeklerini ve market listesini baştan yazar. Az önce planlanan tarifler bir sonraki kurulumda geride kalır.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                Section(PantryCopy.screenTitle) {
                    NavigationLink {
                        PantryView()
                    } label: {
                        Label(PantryCopy.screenTitle, systemImage: "shippingbox")
                    }
                    .accessibilityIdentifier("pantry.open")
                    Text("Evde bulunan malzemeleri, miktarlarını ve son kullanma tarihlerini takip et.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                Section("Sevmediğin malzemeler") {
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
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                Section("Yemek hafızan") {
                    NavigationLink {
                        MealMemoryView()
                    } label: {
                        Text("Yemek hafızan")
                    }
                    .accessibilityHint("Favorileri, alışkanlıkları ve kaçınılanları açar")
                    Text("Pişirdiklerin ve puanların bir sonraki planı etkiler. Açık hafta kendiliğinden silinmez.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                Section("Sonraki plan") {
                    Picker("Keşif", selection: $viewModel.discovery) {
                        ForEach(DiscoveryLevel.allCases) { level in
                            Text(level.title).tag(level)
                        }
                    }
                    Text(viewModel.discovery.detail)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    Picker("Tekrar", selection: $viewModel.repetition) {
                        ForEach(RepeatPreference.allCases) { level in
                            Text(level.title).tag(level)
                        }
                    }
                    Text(viewModel.repetition.detail)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    Picker("Zorluk", selection: $viewModel.difficultyPreference) {
                        ForEach(DifficultyPreference.allCases) { level in
                            Text(level.title).tag(level)
                        }
                    }
                    Text(viewModel.difficultyPreference.detail)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    Picker("Hafta içi", selection: $viewModel.weekdayStyle) {
                        ForEach(WeekdayStyle.allCases) { level in
                            Text(level.title).tag(level)
                        }
                    }
                    Text(viewModel.weekdayStyle.detail)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    Text("Bu ayarlar bir sonraki plan kurulumunda kullanılır. Bu haftanın yemekleri kendiliğinden silinmez.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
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

                Section("Pişirme ve puanlar") {
                    NavigationLink {
                        CookingHistoryView()
                    } label: {
                        profileLink("Pişirme geçmişi", detail: "\(cookedCount)")
                    }
                    NavigationLink {
                        RatedRecipesView(kind: .loved)
                    } label: {
                        profileLink("Sevdiklerim", detail: "\(lovedCount)")
                    }
                    NavigationLink {
                        RatedRecipesView(kind: .neverAgain)
                    } label: {
                        profileLink("Bir daha asla", detail: "\(neverCount)")
                    }
                }

                Section("Katalog") {
                    Text("\(recipes.count) akşam tarifi yerelde yüklü.")
                    Text("Öneri motoru süreye, sevmediğin malzemeye, yemek hafızana ve haftanın çeşitliliğine bakar. Ev halkı isteğe bağlıdır. Giriş Apple veya Google ile yapılır.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                Section("Uygulama") {
                    Picker("Görünüm", selection: $appearance) {
                        ForEach(AppAppearance.allCases) { item in
                            Text(item.title).tag(item)
                        }
                    }
                    .pickerStyle(.menu)
                    .accessibilityHint("Açık, koyu veya sistem görünümünü seçer")
                    Text("Sistem, telefonun açık veya koyu ayarını kullanır.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    Button("Yerel veriyi sıfırla", role: .destructive) {
                        viewModel.isConfirmingReset = true
                    }
                    Text("Tercihler, haftalık plan, market listesi, yemek hafızası ve puanlar silinir. Tarif kataloğu kalır.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                Section("İstatistik") {
                    Toggle("Ürün istatistikleri", isOn: analyticsEnabled)
                        .accessibilityIdentifier("analytics.optOut")
                    Text("Açıkken kurulum, plan, pişirme, hızlı kayıt, ev ve aktarım sayıları kendi sunucumuza gider. Tarif adı ve kişisel bilgi gitmez. Kapatınca bekleyen kayıtlar silinir.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    Toggle("Çökme raporları", isOn: crashReportsEnabled)
                        .accessibilityIdentifier("diagnostics.optIn")
                    Text("Kapalıyken çökme raporu gönderilmez. Açıkken yalnızca sayı ve hata türü gider. Yığın izi ve tarif metni gitmez.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                Section("Hakkında ve Gizlilik") {
                    NavigationLink {
                        PrivacyView()
                    } label: {
                        Text("Hakkında ve Gizlilik")
                    }
                    .accessibilityHint("Tarif kaynaklarını, fotoğraf kredilerini ve gizliliği açıklar")
                    Text("Sürüm \(appVersion)")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .onTapGesture(perform: registerVersionTap)
                        .accessibilityIdentifier("profile.version")
                        #if DEBUG
                        .accessibilityHint("Sunucu adresini açmak için yedi kez dokun")
                        #endif
                }
            }
            .navigationTitle("Profil")
            .mealCanvas()
            .mealDismissKeyboardOnScroll()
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
            // Centered system alert. confirmationDialog anchors under the nav bar on this tab.
            .alert(
                "Yerel veriyi sıfırla?",
                isPresented: $viewModel.isConfirmingReset
            ) {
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

    private var cookedCount: Int {
        feedback.filter(\.cooked).count
    }

    private var lovedCount: Int {
        FeedbackIndex.latestRatings(in: feedback).values.filter { $0 == .loved }.count
    }

    private var neverCount: Int {
        FeedbackIndex.latestRatings(in: feedback).values.filter { $0 == .never }.count
    }

    private func profileLink(_ title: String, detail: String) -> some View {
        HStack {
            Text(title)
            Spacer()
            Text(detail)
                .foregroundStyle(.secondary)
        }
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

private struct CookingHistoryView: View {
    @Query private var feedback: [RecipeFeedback]
    @Query private var recipes: [Recipe]

    private var rows: [RecipeFeedback] {
        feedback
            .filter(\.cooked)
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
                List(rows, id: \.uuid) { item in
                    NavigationLink {
                        RecipeDetailView(route: RecipeRoute(slug: item.recipeSlug), allowsCookBar: false)
                    } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(recipeName(item.recipeSlug))
                                .font(.headline)
                            Text("\(cookedDate(item.createdAt)) · \(item.rating.title)")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
        .navigationTitle("Pişirme geçmişi")
        .navigationBarTitleDisplayMode(.inline)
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
                List(slugs, id: \.self) { slug in
                    NavigationLink {
                        RecipeDetailView(route: RecipeRoute(slug: slug), allowsCookBar: false)
                    } label: {
                        Label(recipeName(slug), systemImage: kind.systemImage)
                    }
                }
            }
        }
        .navigationTitle(kind.title)
        .navigationBarTitleDisplayMode(.inline)
    }

    private func recipeName(_ slug: String) -> String {
        recipes.first { $0.slug == slug }?.displayName ?? slug
    }
}
