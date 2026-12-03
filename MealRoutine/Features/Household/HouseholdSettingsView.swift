import SwiftData
import SwiftUI
import UIKit

struct HouseholdSettingsView: View {
    @Environment(\.modelContext) private var modelContext
    @State private var session = HouseholdSession.shared
    @State private var testMode = HouseholdTestMode.shared
    @State private var householdName = ""
    @State private var inviteCode = ""
    @State private var cookingDays: Set<Int> = []
    @State private var maxMinutes = 60
    @State private var selectedCategories: Set<String> = []
    @State private var selectedProteins: Set<String> = []
    @State private var avoidedIds: Set<String> = []
    @State private var avoidedQuery = ""
    @State private var renameName = ""
    @State private var pendingAction: HouseholdDestructiveAction?
    @State private var migration = LocalMigrationCenter.shared
    @State private var nameSaveNotice: InlineSaveNotice?
    @State private var preferenceSaveNotice: InlineSaveNotice?
    @State private var showsPreferenceSaveError = false
    @State private var showsPreferenceRebuildPrompt = false
    @State private var preferenceRebuildChoiceMade = false
    @State private var showsAllActivities = false
    @State private var planPulse = 0

    var body: some View {
        Form {
            if HouseholdTestLaunch.showsTestModeControls {
                HouseholdTestModeSection(session: session, testMode: testMode)
            }
            if migrationHoldsHousehold {
                migrationHoldSection
            } else {
                statusSection
                if session.account == nil {
                    signInSection
                } else if !session.hasHousehold {
                    createSection
                    joinSection
                } else {
                    householdInfoSection
                    membersSection
                    inviteSection
                    planSection
                    preferenceSection
                    activitySection
                    dangerSection
                }
            }
        }
        .mealDismissKeyboardOnScroll()
        .sensoryFeedback(.success, trigger: planPulse)
        .sheet(isPresented: Binding(get: { session.offersPantryTransfer }, set: { if !$0 { session.offersPantryTransfer = false } })) {
            PantryTransferSheet { choice in
                if let householdID = session.snapshot.household?.id, choice != .keepSeparate {
                    PantryTransferApply.apply(choice, householdID: householdID, in: modelContext)
                    Task { await PantryOutbox.flush(in: modelContext) }
                }
                session.resolvePantryTransfer()
            }
        }
        .navigationTitle("Ev Halkı")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if HouseholdTestLaunch.showsTestModeControls, testMode.isEnabled {
                ToolbarItem(placement: .topBarTrailing) {
                    HouseholdTestBadge()
                }
            }
        }
        .onAppear {
            loadPreference()
            migration.refresh(accountId: session.account?.id, in: modelContext)
        }
        .onChange(of: session.snapshot.household?.name) { _, name in
            renameName = name ?? ""
        }
        .onChange(of: session.snapshot.preference?.revision) { _, _ in
            loadPreference()
        }
        // Centered system alert. confirmationDialog anchors under the nav bar on iOS 18+.
        .alert(
            pendingAction?.title ?? "",
            isPresented: Binding(
                get: { pendingAction != nil },
                set: { if !$0 { pendingAction = nil } }
            )
        ) {
            Button(pendingAction?.confirmTitle ?? "Onayla", role: .destructive) {
                let action = pendingAction
                pendingAction = nil
                guard let action else { return }
                perform(action)
            }
            Button("Vazgeç", role: .cancel) {
                pendingAction = nil
            }
        } message: {
            Text(pendingAction?.message ?? "")
        }
        .alert("Kaydedilemedi", isPresented: $showsPreferenceSaveError) {
            Button("Tamam", role: .cancel) {}
        } message: {
            if case .failure(let message) = preferenceSaveNotice {
                Text(message)
            }
        }
        .alert(
            "Tercihler kaydedildi. Bu haftanın ortak planını yeni tercihlere göre yeniden kuralım mı?",
            isPresented: Binding(
                get: { showsPreferenceRebuildPrompt },
                set: { presented in
                    let wasPresented = showsPreferenceRebuildPrompt
                    showsPreferenceRebuildPrompt = presented
                    if wasPresented, !presented, !preferenceRebuildChoiceMade {
                        preferenceSaveNotice = .success("Ev tercihleri kaydedildi. Bu haftanın planı duruyor. Yeni tercihler sonraki haftada uygulanır.")
                    }
                    if !presented { preferenceRebuildChoiceMade = false }
                }
            )
        ) {
            Button("Yeniden kur") {
                preferenceRebuildChoiceMade = true
                rebuildSharedWeekFromPreferences()
            }
            Button("Sonraki haftada uygula") {
                preferenceRebuildChoiceMade = true
                preferenceSaveNotice = .success("Ev tercihleri kaydedildi. Bu haftanın planı duruyor. Yeni tercihler sonraki haftada uygulanır.")
            }
        }
    }

    private func perform(_ action: HouseholdDestructiveAction) {
        switch action {
        case .remove(let userId, _):
            session.remove(memberId: userId, in: modelContext)
        case .cancelInvite(let inviteId):
            session.revoke(inviteId: inviteId, in: modelContext)
        case .reject(let code):
            session.rejectInvite(code: code, in: modelContext)
        case .leave:
            session.leave(in: modelContext)
        case .delete:
            session.deleteHousehold(in: modelContext)
        case .transfer(let userId, _):
            session.transferOwnership(to: userId, in: modelContext)
        }
    }

    private var migrationHoldsHousehold: Bool {
        LocalMigrationGate.blocksHousehold(
            testMode: testMode.isEnabled,
            apiConfigured: MealRoutineConfig.apiBaseURL != nil,
            signedIn: session.account != nil,
            phase: migration.record.phase,
            hasEligibleData: migration.hasEligibleData
        )
    }

    private var migrationHoldSection: some View {
        Section {
            Text("Ev halkı, kişisel veriler hesaba aktarıldıktan sonra açılır.")
            Text(migration.record.headline)
                .font(.footnote)
                .foregroundStyle(Theme.secondaryText)
            NavigationLink("Aktarımı sürdür") {
                LocalMigrationView()
            }
            .accessibilityIdentifier("migration.open")
        } header: {
            Text("Aktarım")
        }
    }

    @ViewBuilder
    private var statusSection: some View {
        if session.hasHousehold {
            Section {
                HouseholdSyncStatusLine(
                    state: session.syncState,
                    lastSyncedAt: session.lastSyncedAt,
                    pendingCount: session.pendingOutboxCount,
                    onRetry: {
                        Task { await session.refresh(in: modelContext) }
                    }
                )
            }
        } else if session.syncState == .offline {
            Section {
                Label("Çevrimdışı. Değişiklik bu telefonda duruyor ve bağlantı gelince gider.", systemImage: "icloud.slash")
                    .font(.footnote)
                    .accessibilityLabel("Çevrimdışı. Ev halkı bu telefonda duruyor.")
            }
        } else if session.syncState == .syncing {
            Section {
                HStack {
                    ProgressView()
                    Text("Güncelleniyor")
                }
                .accessibilityLabel("Ev halkı güncelleniyor")
            }
        }
        if let message = session.statusMessage, !message.isEmpty {
            Section {
                Text(message)
                    .font(.footnote)
                    .foregroundStyle(Theme.secondaryText)
            }
        }
    }

    private var signInSection: some View {
        Section {
            if session.isTestMode {
                Text("Test modunda Apple kimliği yok. Bu oturum yalnızca bu telefonda durur.")
                    .font(.footnote)
                    .foregroundStyle(Theme.secondaryText)
                Button("Test olarak gir") {
                    session.signInForTest()
                }
                .accessibilityIdentifier("household.testSignIn")
                .accessibilityLabel("Test olarak gir")
            } else {
                Text("Apple veya Google ile giriş. Ev halkı en fazla iki kişidir.")
                    .font(.footnote)
                    .foregroundStyle(Theme.secondaryText)
                AccountSignInButtons()
            }
        } header: {
            Text("Hesap")
        }
    }

    private var createSection: some View {
        Section {
            LabeledTextField(
                title: "Ev halkının adı",
                prompt: "Örneğin Akşam ekibi",
                text: $householdName,
                identifier: "household.name"
            )
            Button("Ev halkı kur") {
                session.createHousehold(name: householdName, in: modelContext)
            }
            .disabled(householdName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            .accessibilityIdentifier("household.create")
        } header: {
            Text("Ev halkı kur")
        } footer: {
            Text("En fazla iki kişi. Amaç birlikte akşam yemeğini seçmek.")
        }
    }

    private var joinSection: some View {
        Section {
            LabeledTextField(
                title: "Davet kodu",
                prompt: "6 haneli kod",
                text: $inviteCode,
                identifier: "household.inviteCode",
                capitalization: .characters,
                autocorrection: false
            )
            Button("Kodla katıl") {
                Task { await session.acceptInvite(code: inviteCode, in: modelContext) }
            }
            .disabled(HouseholdInviteCode.normalize(inviteCode).count != HouseholdInviteCode.length)
            Button("Daveti reddet", role: .destructive) {
                pendingAction = .reject(inviteCode)
            }
            .disabled(HouseholdInviteCode.normalize(inviteCode).count != HouseholdInviteCode.length)
            .accessibilityIdentifier("household.reject")
        } header: {
            Text("Davetlisin")
        }
    }

    private var householdInfoSection: some View {
        let selfId = session.account?.id ?? ""
        return Section {
            VStack(alignment: .leading, spacing: 8) {
                if session.snapshot.role(of: selfId) == .owner {
                    LabeledTextField(
                        title: "Ev adı",
                        prompt: "Ev halkının yeni adı",
                        text: $renameName,
                        identifier: "household.rename.field"
                    )
                    ProminentSaveButton(
                        title: "Ev adını kaydet",
                        isDirty: householdNameIsDirty,
                        identifier: "household.rename"
                    ) {
                        Task { await saveHouseholdName() }
                    }
                    InlineSaveFeedback(notice: nameSaveNotice)
                } else if let name = session.snapshot.household?.name.trimmingCharacters(in: .whitespacesAndNewlines), !name.isEmpty {
                    Text(name)
                        .font(.body)
                }
            }
        } header: {
            Text("Ev bilgisi")
        }
    }

    private var membersSection: some View {
        let selfId = session.account?.id ?? ""
        return Section {
            ForEach(session.snapshot.members) { member in
                let title = memberTitle(member)
                VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .center, spacing: 8) {
                        HStack {
                            Text(title)
                                .font(.body.weight(.semibold))
                            Spacer()
                            Text(member.role == .owner ? "Ev sahibi" : "Üye")
                                .font(.caption.weight(.semibold))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(Theme.accent.opacity(0.15), in: Capsule())
                                .foregroundStyle(Theme.accentText)
                        }
                        .accessibilityElement(children: .combine)
                        .accessibilityLabel("\(title), \(member.role == .owner ? "Ev sahibi" : "Üye")")
                        if session.snapshot.role(of: selfId) == .owner, member.role == .member {
                            Menu {
                                Button("Ev sahipliğini devret") {
                                    pendingAction = .transfer(member.userId, title)
                                }
                                .accessibilityIdentifier("household.transfer")
                                Button("Çıkar", role: .destructive) {
                                    pendingAction = .remove(member.userId, title)
                                }
                                .accessibilityIdentifier("household.remove")
                                .accessibilityHint("\(title) ev halkından çıkar")
                            } label: {
                                Image(systemName: "ellipsis.circle")
                                    .font(.title3)
                                    .foregroundStyle(Theme.accentText)
                                    .frame(width: 44, height: 44)
                            }
                            .buttonStyle(.borderless)
                            .accessibilityLabel("\(title) için işlemler")
                        }
                    }
                }
                .padding(.vertical, 2)
            }
        } header: {
            Text("Üyeler")
        }
    }

    private func memberTitle(_ member: HouseholdMember) -> String {
        let trimmed = member.displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty { return trimmed }
        if member.userId.caseInsensitiveCompare(session.account?.id ?? "") == .orderedSame { return "Sen" }
        return "Üye"
    }

    @ViewBuilder
    private var inviteSection: some View {
        if session.snapshot.role(of: session.account?.id ?? "") == .owner,
           session.snapshot.members.count < HouseholdLimits.maxMembers {
            Section {
                if HouseholdTestLaunch.showsTestModeControls, testMode.isEnabled, !session.showsPartnerControls {
                    Button("Test Partner katılsın") {
                        Task { await session.simulatePartnerJoin(in: modelContext) }
                    }
                    .accessibilityIdentifier("household.partnerJoin")
                    .accessibilityHint("Davet kodunu ikinci üye olarak kabul eder")
                }
                if let invite = pendingInvite {
                    Text(invite.inviteCode)
                        .font(.system(.title2, design: .monospaced).weight(.semibold))
                        .accessibilityLabel("Davet kodu \(invite.inviteCode)")
                    Text(HouseholdInviteLink.url(for: invite.inviteCode).absoluteString)
                        .font(.footnote)
                        .foregroundStyle(Theme.secondaryText)
                        .textSelection(.enabled)
                    Button("Kodu kopyala") {
                        UIPasteboard.general.string = invite.inviteCode
                        session.statusMessage = "Kod kopyalandı."
                    }
                    .accessibilityHint("Davet kodunu panoya alır")
                    ShareLink(item: HouseholdInviteLink.url(for: invite.inviteCode)) {
                        Text("Davet bağlantısını paylaş")
                    }
                    .accessibilityHint("Partnerin açacağı bağlantıyı paylaşır")
                    Button("Daveti yeniden gönder") {
                        session.resendInvite(inviteId: invite.id, in: modelContext)
                    }
                    .accessibilityIdentifier("household.inviteResend")
                    Button("Daveti geri al", role: .destructive) {
                        pendingAction = .cancelInvite(invite.id)
                    }
                    .accessibilityIdentifier("household.inviteCancel")
                } else {
                    Button("Partnerini davet et") {
                        session.createInvite(in: modelContext)
                    }
                    .accessibilityIdentifier("household.invite")
                    .accessibilityHint("Altı haneli kod ve bağlantı oluşturur")
                }
            } header: {
                Text("Davet")
            } footer: {
                Text("Partner kodu ya da bağlantıyı kendi Apple hesabıyla açar. İkinci kişiden sonra davet kapanır.")
            }
        }
    }

    private var planSection: some View {
        Section {
            if let plan = session.snapshot.plan {
                Text(plan.status.title)
                    .accessibilityIdentifier("household.planStatus")
                if plan.status == .needsDecisions {
                    Text("Bir akşam veto edildi. Başka yemek seçmeden plan kapanmaz.")
                        .font(.footnote)
                        .foregroundStyle(Theme.secondaryText)
                }
            } else {
                Text("Henüz ortak plan yok. Bu Hafta kişisel planınla durur, ta ki birlikte bir hafta kurana kadar.")
                    .font(.footnote)
                    .foregroundStyle(Theme.secondaryText)
            }
            Button("Ortak haftayı kur") {
                planPulse += 1
                session.generateSharedWeek(in: modelContext)
            }
            .accessibilityIdentifier("household.generateWeek")
            .accessibilityHint("İki kişinin hafızasına ve bu haftanın vetolarına göre plan kurar")
            if HouseholdTestLaunch.showsTestModeControls, testMode.isEnabled, session.showsPartnerControls {
                Text("Test Partner evde. Tepkiler ortak haftanın yemeklerinde ve Bu Hafta kartında. Market işareti Market’te.")
                    .font(.footnote)
                    .foregroundStyle(Theme.secondaryText)
                if session.snapshot.plan?.meals.isEmpty == false {
                    Button("Test Partner marketi işaretlesin") {
                        Task { await session.partnerCheckNextGrocery(in: modelContext) }
                    }
                    .accessibilityIdentifier("household.partner.grocery")
                }
            }
            if let plan = session.snapshot.plan {
                ForEach(plan.meals.sorted { $0.dayOffset < $1.dayOffset }) { meal in
                    sharedMealRow(meal)
                }
            }
        } header: {
            Text("Bu hafta")
        }
    }

    private func sharedMealRow(_ meal: SharedMeal) -> some View {
        let label = HouseholdConflict.label(
            reactions: meal.reactions,
            memberIds: session.snapshot.members.map(\.userId)
        )
        return VStack(alignment: .leading, spacing: 6) {
            Text(WeekCalendar.dayTitle(offset: meal.dayOffset))
                .font(.caption.weight(.semibold))
                .foregroundStyle(Theme.secondaryText)
            Text(meal.title)
                .font(.subheadline.weight(.semibold))
            Text(label.title)
                .font(.footnote)
                .foregroundStyle(label == .needsDecision ? Theme.accent : Theme.secondaryText)
            if session.showsPartnerControls {
                HouseholdPartnerMealControls(mealID: meal.id, session: session)
            }
        }
        .accessibilityElement(children: .contain)
    }

    private var preferenceSection: some View {
        Section {
            weekdayPicker
            Picker("Hafta içi süre", selection: $maxMinutes) {
                ForEach(CookTimeOptions.minutes, id: \.self) { minutes in
                    Text(CookTimeOptions.label(minutes)).tag(minutes)
                }
            }
            categoryPicker
            proteinPicker
            avoidedPicker
            Button("Ev tercihlerini kaydet") {
                saveHouseholdPreferences()
            }
            InlineSaveFeedback(notice: preferenceSaveNotice)
        } header: {
            Text("Ev tercihleri")
        } footer: {
            Text("Bunlar evin ortak ayarı. Kişisel yemek hafızan burada durmaz.")
        }
    }

    private var weekdayPicker: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Pişirme günleri")
                .font(.subheadline)
            HorizontalChipRow {
                ForEach(0..<7, id: \.self) { offset in
                    FilterChip(
                        title: WeekCalendar.dayTitle(offset: offset),
                        isSelected: cookingDays.contains(offset),
                        hint: "Bu günü ortak plana alır"
                    ) {
                        if cookingDays.contains(offset) {
                            cookingDays.remove(offset)
                        } else {
                            cookingDays.insert(offset)
                        }
                    }
                }
            }
        }
        .accessibilityElement(children: .contain)
    }

    private var categoryPicker: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Tercih edilen türler")
                .font(.subheadline)
            HorizontalChipRow {
                ForEach(HouseholdPreferenceChoices.categories) { category in
                    FilterChip(
                        title: category.title,
                        isSelected: selectedCategories.contains(category.rawValue),
                        hint: "Bu türü ev tercihlerine ekler"
                    ) {
                        toggle(category.rawValue, in: &selectedCategories)
                    }
                }
            }
        }
        .accessibilityElement(children: .contain)
    }

    private var proteinPicker: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Tercih edilen protein")
                .font(.subheadline)
            HorizontalChipRow {
                ForEach(HouseholdPreferenceChoices.proteinKeys, id: \.self) { key in
                    FilterChip(
                        title: HouseholdPreferenceChoices.proteinTitle(key),
                        isSelected: selectedProteins.contains(key),
                        hint: "Bu proteini ev tercihlerine ekler"
                    ) {
                        toggle(key, in: &selectedProteins)
                    }
                }
            }
        }
        .accessibilityElement(children: .contain)
    }

    private var avoidedPicker: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Evde kaçınılan malzeme")
                .font(.subheadline)
            IngredientChipPicker(
                selectedIds: $avoidedIds,
                searchPrompt: "Malzeme ara",
                searchIdentifier: "household.avoided.search",
                titleForID: { HouseholdPreferenceChoices.ingredientTitle($0) }
            )
        }
        .accessibilityElement(children: .contain)
    }

    private func toggle(_ key: String, in selection: inout Set<String>) {
        if selection.contains(key) {
            selection.remove(key)
        } else {
            selection.insert(key)
        }
    }

    private var activitySection: some View {
        Section {
            if session.snapshot.activities.isEmpty {
                Text("Henüz ortak bir karar yok.")
                    .foregroundStyle(Theme.secondaryText)
            } else {
                let visible = showsAllActivities
                    ? session.snapshot.activities
                    : Array(session.snapshot.activities.prefix(5))
                ForEach(visible) { activity in
                    let summary = HouseholdActivityCopy.summary(
                        kind: activity.kind,
                        mealTitle: activity.mealTitle,
                        detail: activity.detail
                    )
                    let when = HouseholdSyncStatusLine.relativeText(activity.createdAt)
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(alignment: .firstTextBaseline) {
                            Text(activity.actorName)
                                .font(.subheadline.weight(.semibold))
                            Spacer(minLength: 8)
                            Text(when)
                                .font(.caption)
                                .foregroundStyle(Theme.secondaryText)
                        }
                        Text(summary)
                            .font(.footnote)
                            .foregroundStyle(Theme.secondaryText)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel("\(activity.actorName), \(summary), \(when)")
                }
                if session.snapshot.activities.count > 5 {
                    Button(showsAllActivities
                           ? "Daha az göster"
                           : "Fazlasını göster (\(session.snapshot.activities.count - 5))") {
                        showsAllActivities.toggle()
                    }
                    .accessibilityIdentifier("household.activities.toggle")
                }
            }
        } header: {
            Text("Kararlar")
        } footer: {
            Text("Bu bir akış değil. Planın nasıl bu hale geldiğini gösterir.")
        }
    }

    @ViewBuilder
    private var dangerSection: some View {
        Section {
            if session.snapshot.role(of: session.account?.id ?? "") == .owner {
                if session.snapshot.members.count > 1 {
                    Button("Ayrıl ve ev sahipliğini devret", role: .destructive) {
                        pendingAction = .leave
                    }
                    .accessibilityIdentifier("household.leave")
                }
                Button("Ev halkını sil", role: .destructive) {
                    pendingAction = .delete
                }
                .accessibilityIdentifier("household.delete")
                .accessibilityHint("Evi kapatır. Kişisel hafıza ve tarifler kalır. Ortak plan evle kalır.")
            } else {
                Button("Ev halkından ayrıl", role: .destructive) {
                    pendingAction = .leave
                }
                .accessibilityIdentifier("household.leave")
            }
            Button(session.isTestMode ? "Test oturumunu kapat" : "Oturumu kapat") {
                session.signOut(in: modelContext)
            }
        }
    }

    private var pendingInvite: HouseholdInvite? {
        session.snapshot.invites.last { $0.status == .pending && $0.expiresAt > .now }
    }

    private var householdNameIsDirty: Bool {
        let draft = renameName.trimmingCharacters(in: .whitespacesAndNewlines)
        let saved = session.snapshot.household?.name.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return !draft.isEmpty && draft != saved
    }

    private func saveHouseholdName() async {
        await session.saveHouseholdName(renameName, in: modelContext)
        if session.statusMessage == "Ev halkının adı güncellendi." {
            nameSaveNotice = .success("Ev halkının adı güncellendi.")
        } else if let message = session.statusMessage, !message.isEmpty {
            nameSaveNotice = .failure(message)
        }
    }

    private func saveHouseholdPreferences() {
        let changed = householdPreferenceDraftChanged
        let hasActiveWeek = hasActiveSharedWeek
        let succeeded = session.updatePreference(
            cookingDays: cookingDays.sorted(),
            maxWeekdayMinutes: maxMinutes,
            preferredCategories: selectedCategories.sorted(),
            preferredProteins: selectedProteins.sorted(),
            avoidedIngredients: avoidedIds.sorted(),
            in: modelContext
        )
        if succeeded {
            showsPreferenceSaveError = false
            if HouseholdPreferencePrompt.offersRebuild(changed: changed, hasActiveSharedWeek: hasActiveWeek) {
                preferenceSaveNotice = nil
                showsPreferenceRebuildPrompt = true
            } else {
                preferenceSaveNotice = .success("Ev tercihleri kaydedildi.")
            }
        } else {
            let message = session.statusMessage?.isEmpty == false
                ? (session.statusMessage ?? "Kaydedilemedi.")
                : "Kaydedilemedi."
            preferenceSaveNotice = .failure(message)
            showsPreferenceSaveError = true
        }
    }

    private func rebuildSharedWeekFromPreferences() {
        let before = session.snapshot.plan?.updatedAt
        session.generateSharedWeek(in: modelContext)
        if session.snapshot.plan?.updatedAt != before {
            planPulse += 1
            preferenceSaveNotice = .success("Ortak plan yeni tercihlerle yeniden kuruldu.")
        } else if let message = session.statusMessage, !message.isEmpty {
            preferenceSaveNotice = .failure(message)
        }
    }

    private var hasActiveSharedWeek: Bool {
        guard let plan = session.snapshot.plan else { return false }
        return WeekCalendar.isSameDay(plan.weekStart, WeekCalendar.weekStart(containing: .now))
    }

    private var householdPreferenceDraftChanged: Bool {
        let saved = session.snapshot.preference
        let categories = HouseholdPreferenceChoices.categories(from: selectedCategories.sorted())
        let proteins = HouseholdPreferenceChoices.proteins(from: selectedProteins.sorted())
        let avoided = HouseholdPreferenceChoices.avoidedIds(from: avoidedIds.sorted())
        return cookingDays.sorted() != (saved?.cookingDays ?? [])
            || maxMinutes != (saved?.maxWeekdayMinutes ?? 60)
            || categories != (saved?.preferredCategories ?? [])
            || proteins != (saved?.preferredProteins ?? [])
            || avoided != (saved?.avoidedIngredients ?? [])
    }

    private func loadPreference() {
        renameName = session.snapshot.household?.name ?? ""
        guard let preference = session.snapshot.preference else {
            selectedCategories = []
            selectedProteins = []
            avoidedIds = []
            return
        }
        cookingDays = Set(preference.cookingDays)
        maxMinutes = preference.maxWeekdayMinutes
        selectedCategories = Set(HouseholdPreferenceChoices.categories(from: preference.preferredCategories))
        selectedProteins = Set(HouseholdPreferenceChoices.proteins(from: preference.preferredProteins))
        avoidedIds = Set(HouseholdPreferenceChoices.avoidedIds(from: preference.avoidedIngredients))
    }
}

private enum HouseholdDestructiveAction {
    case remove(String, String)
    case cancelInvite(UUID)
    case reject(String)
    case leave
    case delete
    case transfer(String, String)

    var title: String {
        switch self {
        case .remove(_, let name):
            "\(name) çıkarılsın mı?"
        case .cancelInvite:
            "Davet geri alınsın mı?"
        case .reject:
            "Davet reddedilsin mi?"
        case .leave:
            "Ev halkından ayrıl?"
        case .delete:
            "Ev halkı silinsin mi?"
        case .transfer(_, let name):
            "Ev sahipliği \(name) kişisine geçsin mi?"
        }
    }

    var confirmTitle: String {
        switch self {
        case .remove: "Çıkar"
        case .cancelInvite: "Geri al"
        case .reject: "Reddet"
        case .leave: "Ayrıl"
        case .delete: "Sil"
        case .transfer: "Devret"
        }
    }

    var message: String {
        switch self {
        case .remove:
            "Kişisel tarifleri ve hafızası silinmez. Ortak plan evde kalır."
        case .cancelInvite:
            "Kod artık kullanılamaz. İstersen yeni bir davet açabilirsin."
        case .reject:
            "Bu kodla katılmazsın. Kişisel verin durur."
        case .leave:
            "Kişisel verin durur. Ortak plan evde kalır. Ev sahibiysen sahiplik diğer üyeye geçer."
        case .delete:
            "Ev kapanır. Kişisel tariflerin ve hafızan silinmez. Ortak plan evle kalır."
        case .transfer:
            "Sen üye olursun. Ortak plan evde kalır. Kişisel verin durur."
        }
    }
}

struct HouseholdReactionBar: View {
    var chrome: HouseholdMealChrome
    var isWorking: Bool
    var onReact: (MealReactionKind) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(chrome.rows) { row in
                HStack(spacing: 6) {
                    Text(initials(row.name))
                        .themeText(.labelSm)
                        .foregroundStyle(Theme.onPrimaryContainer)
                        .frame(width: 24, height: 24)
                        .background(Theme.primaryContainer, in: Circle())
                        .accessibilityHidden(true)
                    Text(row.name)
                        .themeText(.bodySm)
                        .foregroundStyle(Theme.onSurface)
                    Text(row.spoken)
                        .themeText(.bodySm)
                        .foregroundStyle(voteColor(row.spoken))
                }
                .accessibilityElement(children: .combine)
                .accessibilityLabel("\(row.name), \(row.spoken)")
            }
            HouseholdReactionStatusLine(chrome: chrome)
            HStack(spacing: Theme.gutterSM) {
                ForEach(MealReactionKind.allCases) { kind in
                    Button {
                        onReact(kind)
                    } label: {
                        Label(kind.title, systemImage: symbol(kind))
                            .themeText(.labelSm)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                            .frame(maxWidth: .infinity, minHeight: Theme.touchRegular)
                            .foregroundStyle(chrome.myReaction == kind ? Theme.onPrimaryContainer : Theme.onSurface)
                            .background(chrome.myReaction == kind ? Theme.primaryContainer : Theme.surfaceContainerLowest)
                            .clipShape(RoundedRectangle(cornerRadius: Theme.radiusLg, style: .continuous))
                            .overlay {
                                RoundedRectangle(cornerRadius: Theme.radiusLg, style: .continuous)
                                    .strokeBorder(chrome.myReaction == kind ? Theme.primary : Theme.outlineVariant, lineWidth: 1)
                            }
                    }
                    .buttonStyle(.plain)
                    .disabled(isWorking)
                    .accessibilityLabel(kind.title)
                    .accessibilityAddTraits(chrome.myReaction == kind ? .isSelected : [])
                }
            }
        }
        .accessibilityElement(children: .contain)
    }

    private func initials(_ name: String) -> String {
        let parts = name.split(whereSeparator: { $0.isWhitespace })
        let letters = parts.prefix(2).compactMap { $0.first }
        if letters.isEmpty { return "?" }
        return String(letters).uppercased(with: Locale(identifier: "tr_TR"))
    }

    private func voteColor(_ spoken: String) -> Color {
        switch spoken {
        case MealReactionKind.want.title, MealReactionKind.okay.title:
            Theme.success
        case MealReactionKind.veto.title:
            Theme.error
        case "Bekliyor":
            Theme.primary
        default:
            Theme.onSurfaceVariant
        }
    }

    private func symbol(_ kind: MealReactionKind) -> String {
        switch kind {
        case .want: "heart"
        case .okay: "hand.thumbsup"
        case .veto: "xmark"
        }
    }
}

struct HouseholdReactionStatusLine: View {
    var chrome: HouseholdMealChrome

    var body: some View {
        let waiting = chrome.rows.filter { $0.spoken == "Bekliyor" }.map(\.name)
        let status = Self.presentation(label: chrome.label, waitingNames: waiting)
        HStack(spacing: 6) {
            Image(systemName: status.symbol)
                .foregroundStyle(status.tone)
            Text(status.title)
                .foregroundStyle(status.tone)
        }
        .font(.footnote.weight(.semibold))
        .accessibilityElement(children: .combine)
        .accessibilityLabel(status.title)
    }

    private static func presentation(
        label: HouseholdCompatibilityLabel,
        waitingNames: [String]
    ) -> (title: String, symbol: String, tone: Color) {
        switch label {
        case .needsDecision:
            return (label.title, "exclamationmark.triangle", Theme.accentText)
        case .unsure:
            let title: String
            if waitingNames.count == 1, let name = waitingNames.first, !name.isEmpty {
                title = "\(name) henüz emin değil"
            } else {
                title = label.title
            }
            return (title, "questionmark.circle", Theme.caution)
        case .greatMatch, .goodMatch:
            return (label.title, "checkmark.circle", Theme.positiveText)
        }
    }
}

struct HouseholdSyncStatusLine: View {
    var state: HouseholdSyncState
    var lastSyncedAt: Date?
    var pendingCount: Int
    var onRetry: () -> Void

    var body: some View {
        HStack(alignment: .center, spacing: 8) {
            HStack(alignment: .center, spacing: 8) {
                if state == .syncing {
                    ProgressView()
                }
                Text(statusText)
                    .font(.footnote)
                    .foregroundStyle(Theme.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel(statusText)
            Spacer(minLength: 8)
            if state == .failed {
                Button("Yeniden dene", action: onRetry)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Theme.accentText)
                    .buttonStyle(.borderless)
                    .accessibilityIdentifier("household.sync.retry")
                    .accessibilityLabel("Yeniden dene")
            }
        }
    }

    private var statusText: String {
        switch state {
        case .syncing:
            return "Güncelleniyor"
        case .offline:
            if pendingCount > 0 {
                return "Çevrimdışı · \(pendingCount) değişiklik bekliyor"
            }
            return "Çevrimdışı"
        case .failed:
            return "Güncellenemedi"
        case .idle:
            if pendingCount > 0 {
                return "Kaydedildi · \(pendingCount) değişiklik gönderilecek"
            }
            if let lastSyncedAt {
                return "Güncellendi · \(Self.relativeText(lastSyncedAt))"
            }
            return "Bu telefonda"
        }
    }

    static func relativeText(_ date: Date, now: Date = .now) -> String {
        let formatter = RelativeDateTimeFormatter()
        formatter.locale = Locale(identifier: "tr_TR")
        formatter.unitsStyle = .full
        return formatter.localizedString(for: date, relativeTo: now)
    }
}
