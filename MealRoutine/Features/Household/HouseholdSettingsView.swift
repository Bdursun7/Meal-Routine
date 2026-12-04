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
    @FocusState private var focusedField: HouseholdFocus?

    private enum HouseholdFocus: Hashable {
        case createName
        case rename
        case inviteCode
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.gutterXL) {
                if HouseholdTestLaunch.showsTestModeControls {
                    MRCard {
                        HouseholdTestModeSection(session: session, testMode: testMode)
                    }
                }
                if migrationHoldsHousehold {
                    migrationHoldCard
                } else if session.account == nil {
                    statusCopy
                    signInCard
                } else if !session.hasHousehold {
                    statusCopy
                    joinCard
                } else {
                    statusCopy
                    if session.syncState == .sessionExpired {
                        reauthCard
                    }
                    summaryCard
                    householdInfoCard
                    membersCard
                    inviteCard
                    planCard
                    preferenceCard
                    avoidedCard
                    activityCard
                    dangerCard
                }
            }
            .padding(Theme.pageMargin)
            .padding(.bottom, Theme.sectionSpacing)
        }
        .refreshable {
            await session.syncNow(in: modelContext)
        }
        .task {
            guard session.account != nil, !session.isTestMode else { return }
            await session.refresh(in: modelContext)
            await session.drainPending(in: modelContext)
        }
        .background(Theme.background.ignoresSafeArea())
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if session.hasHousehold, !migrationHoldsHousehold {
                syncCard
                    .padding(.horizontal, Theme.pageMargin)
                    .padding(.vertical, Theme.gutterSM)
                    .background(Theme.background)
            }
        }
        .mealDismissKeyboardOnScroll()
        .mealKeyboardDoneButton()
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
        .toolbarBackground(Theme.background, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .principal) {
                Text("Ev Halkı")
                    .themeText(.headlineLg)
                    .foregroundStyle(Theme.onSurface)
                    .accessibilityAddTraits(.isHeader)
            }
            if canInvite {
                ToolbarItem(placement: .topBarTrailing) {
                    inviteToolbarButton
                }
            }
            if HouseholdTestLaunch.showsTestModeControls, testMode.isEnabled {
                ToolbarItem(placement: .topBarTrailing) {
                    HouseholdTestBadge()
                }
            }
        }
        .onAppear {
            loadPreference()
            if inviteCode.isEmpty, let pending = session.pendingInviteCode, !pending.isEmpty {
                inviteCode = pending
            }
            migration.refresh(accountId: session.account?.id, in: modelContext)
        }
        .onChange(of: session.snapshot.household?.name) { _, name in
            renameName = name ?? ""
        }
        .onChange(of: session.snapshot.preference?.revision) { _, _ in
            loadPreference()
        }
        .onChange(of: session.pendingInviteCode) { _, code in
            let current = HouseholdInviteCode.normalize(inviteCode)
            if current.isEmpty, let code, !code.isEmpty {
                inviteCode = code
            }
        }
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

    private var canInvite: Bool {
        session.hasHousehold
            && session.snapshot.role(of: session.account?.id ?? "") == .owner
            && session.snapshot.members.count < HouseholdLimits.maxMembers
    }

    @ViewBuilder
    private var inviteToolbarButton: some View {
        if let invite = pendingInvite {
            ShareLink(item: HouseholdInviteLink.url(for: invite.inviteCode)) {
                Label("Davet et", systemImage: "person.badge.plus")
                    .themeText(.labelSm)
            }
            .accessibilityLabel("Davet bağlantısını paylaş")
        } else {
            Button {
                session.createInvite(in: modelContext)
            } label: {
                Label("Davet et", systemImage: "person.badge.plus")
                    .themeText(.labelSm)
            }
            .accessibilityLabel("Partnerini davet et")
        }
    }

    private var migrationHoldCard: some View {
        MRCard {
            VStack(alignment: .leading, spacing: Theme.gutterMD) {
                sectionTitle("Aktarım", subtitle: "Ev halkı, kişisel veriler hesaba aktarıldıktan sonra açılır.")
                Text(migration.record.headline)
                    .themeText(.bodySm)
                    .foregroundStyle(Theme.onSurfaceVariant)
                NavigationLink("Aktarımı sürdür") {
                    LocalMigrationView()
                }
                .accessibilityIdentifier("migration.open")
            }
        }
    }

    private var syncCard: some View {
        MRCard {
            HouseholdSyncStatusLine(
                status: session.syncStatus,
                onRetry: {
                    Task { await session.syncNow(in: modelContext) }
                }
            )
        }
        .accessibilityIdentifier("household.sync")
    }

    private var reauthCard: some View {
        MRCard {
            VStack(alignment: .leading, spacing: Theme.gutterMD) {
                sectionTitle("Oturum sona erdi", subtitle: "Ortak hafta bu telefonda duruyor. Değişikliklerin, tekrar giriş yapınca gönderilir.")
                AccountSignInButtons()
            }
        }
        .accessibilityIdentifier("household.reauth")
    }

    @ViewBuilder
    private var statusCopy: some View {
        if let message = session.statusMessage, !message.isEmpty {
            Text(message)
                .themeText(.bodySm)
                .foregroundStyle(session.syncStatus.isHealthy || session.syncState == .offline ? Theme.onSurfaceVariant : Theme.error)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        } else if !session.hasHousehold, session.syncState == .syncing {
            HStack(spacing: Theme.gutterSM) {
                ProgressView()
                Text("Güncelleniyor")
                    .themeText(.bodySm)
                    .foregroundStyle(Theme.onSurfaceVariant)
            }
            .accessibilityLabel("Ev halkı güncelleniyor")
        }
    }

    private var signInCard: some View {
        MRCard {
            VStack(alignment: .leading, spacing: Theme.gutterMD) {
                sectionTitle("Hesap", subtitle: session.isTestMode
                    ? "Test modunda Apple kimliği yok. Bu oturum yalnızca bu telefonda durur."
                    : "Apple veya Google ile giriş. Ev halkı en fazla iki kişidir.")
                if session.isTestMode {
                    Button("Test olarak gir") {
                        session.signInForTest()
                    }
                    .buttonStyle(.mr(.primary, expands: true))
                    .accessibilityIdentifier("household.testSignIn")
                    .accessibilityLabel("Test olarak gir")
                } else {
                    AccountSignInButtons()
                }
            }
        }
    }

    private var joinCard: some View {
        VStack(alignment: .leading, spacing: Theme.gutterXL) {
            MRCard {
                VStack(alignment: .leading, spacing: Theme.gutterMD) {
                    sectionTitle("Yeni ev", subtitle: "En fazla iki kişi. Amaç birlikte akşam yemeğini seçmek.")
                    MRTextField(
                        title: "Ev halkının adı",
                        prompt: "Örneğin Akşam ekibi",
                        text: $householdName,
                        identifier: "household.name",
                        capitalization: .words,
                        focus: $focusedField,
                        tag: .createName
                    )
                    Button("Ev halkı kur") {
                        session.createHousehold(name: householdName, in: modelContext)
                    }
                    .buttonStyle(.mr(.primary, expands: true))
                    .disabled(householdName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    .accessibilityIdentifier("household.create")
                }
            }

            VStack(spacing: Theme.gutterMD) {
                Image(systemName: "fork.knife")
                    .font(.system(size: 28, weight: .semibold))
                    .foregroundStyle(Theme.onPrimary)
                    .frame(width: 56, height: 56)
                    .background(Theme.primary, in: RoundedRectangle(cornerRadius: Theme.radiusXl, style: .continuous))
                    .accessibilityHidden(true)
                Text("Ev daveti")
                    .themeText(.labelSm)
                    .foregroundStyle(Theme.onPrimaryContainer)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 4)
                    .background(Theme.primaryContainer, in: Capsule())
                Text(joinHeadline)
                    .themeText(.headlineMd)
                    .foregroundStyle(Theme.onSurface)
                    .multilineTextAlignment(.center)
                Text("Haftalık planı birlikte seçersiniz. Kiler ve market bu evde paylaşılır.")
                    .themeText(.bodyMd)
                    .foregroundStyle(Theme.onSurfaceVariant)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)

            if inviteCodeIsComplete {
                MRCard {
                    HStack(spacing: Theme.gutterMD) {
                        Text(String(normalizedInviteCode.prefix(1)))
                            .themeText(.labelLg)
                            .foregroundStyle(Theme.onSecondaryContainer)
                            .frame(width: 44, height: 44)
                            .background(Theme.secondaryContainer, in: Circle())
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Davet kodu")
                                .themeText(.titleMd)
                                .foregroundStyle(Theme.onSurface)
                            Text("Ev adı, katılım kabul edilince görünür.")
                                .themeText(.bodySm)
                                .foregroundStyle(Theme.onSurfaceVariant)
                        }
                        Spacer(minLength: 8)
                        Text(normalizedInviteCode)
                            .themeText(.monoSm)
                            .foregroundStyle(Theme.onSuccessContainer)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(Theme.successContainer, in: Capsule())
                            .accessibilityLabel("Davet kodu \(normalizedInviteCode)")
                    }
                }
            }

            MRCard {
                VStack(alignment: .leading, spacing: Theme.gutterMD) {
                    MRTextField(
                        title: "Davet kodu",
                        prompt: "6 haneli kod",
                        text: $inviteCode,
                        identifier: "household.inviteCode",
                        capitalization: .characters,
                        autocorrection: false,
                        focus: $focusedField,
                        tag: .inviteCode
                    )
                    Button {
                        Task { await session.acceptInvite(code: inviteCode, in: modelContext) }
                    } label: {
                        Label("Eve katıl", systemImage: "person.badge.plus")
                    }
                    .buttonStyle(.mr(.primary, expands: true))
                    .disabled(!inviteCodeIsComplete || session.syncState == .syncing)
                    .accessibilityIdentifier("household.join")
                    Button("Daveti reddet", role: .destructive) {
                        pendingAction = .reject(inviteCode)
                    }
                    .disabled(!inviteCodeIsComplete)
                    .accessibilityIdentifier("household.reject")
                }
            }
        }
    }

    private var joinHeadline: String {
        inviteCodeIsComplete ? "Bu kodla eve katılabilirsin" : "Bir eve katıl ya da kendi evini kur"
    }

    private var normalizedInviteCode: String {
        HouseholdInviteCode.normalize(inviteCode)
    }

    private var inviteCodeIsComplete: Bool {
        normalizedInviteCode.count == HouseholdInviteCode.length
    }

    private var summaryCard: some View {
        let count = session.snapshot.members.count
        let name = savedHouseholdName.isEmpty ? "Ev halkı" : savedHouseholdName
        return MRCard {
            HStack(spacing: Theme.gutterMD) {
                Image(systemName: "house.fill")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(Theme.primary)
                    .frame(width: 48, height: 48)
                    .background(Theme.primaryContainer, in: RoundedRectangle(cornerRadius: Theme.radiusLg, style: .continuous))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(name)
                        .themeText(.headlineMd)
                        .foregroundStyle(Theme.onSurface)
                        .lineLimit(1)
                    Text(memberCountLine(count))
                        .themeText(.bodySm)
                        .foregroundStyle(Theme.onSurfaceVariant)
                }
                Spacer(minLength: 8)
                Text("\(count) kişilik")
                    .themeText(.monoSm)
                    .foregroundStyle(Theme.onSuccessContainer)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(Theme.successContainer, in: Capsule())
            }
        }
    }

    private func memberCountLine(_ count: Int) -> String {
        let people = count == 1 ? "1 üye" : "\(count) üye"
        return "\(people) · en fazla \(HouseholdLimits.maxMembers)"
    }

    private var householdInfoCard: some View {
        let selfId = session.account?.id ?? ""
        return VStack(alignment: .leading, spacing: Theme.gutterSM) {
            sectionTitle("Ev bilgisi")
            MRCard {
                VStack(alignment: .leading, spacing: Theme.gutterMD) {
                    if session.snapshot.role(of: selfId) == .owner {
                        MRTextField(
                            title: "Ev adı",
                            prompt: "Ev halkının yeni adı",
                            text: $renameName,
                            identifier: "household.rename.field",
                            capitalization: .words,
                            focus: $focusedField,
                            tag: .rename
                        )
                        Button("Kaydet") {
                            Task { await saveHouseholdName() }
                        }
                        .buttonStyle(.mr(.primary, expands: true))
                        .disabled(!householdNameIsDirty)
                        .accessibilityIdentifier("household.rename")
                        InlineSaveFeedback(notice: nameSaveNotice)
                    } else if !savedHouseholdName.isEmpty {
                        Text(savedHouseholdName)
                            .themeText(.titleMd)
                            .foregroundStyle(Theme.onSurface)
                        Text("Ev adını ev sahibi değiştirir.")
                            .themeText(.bodySm)
                            .foregroundStyle(Theme.onSurfaceVariant)
                    }
                }
            }
        }
    }

    private var membersCard: some View {
        let selfId = session.account?.id ?? ""
        let isOwner = session.snapshot.role(of: selfId) == .owner
        return VStack(alignment: .leading, spacing: Theme.gutterSM) {
            sectionTitle("Üyeler", subtitle: "Ev en fazla \(HouseholdLimits.maxMembers) kişidir.")
            MRCard(padding: 0) {
                VStack(spacing: 0) {
                    ForEach(Array(session.snapshot.members.enumerated()), id: \.element.id) { index, member in
                        if index > 0 {
                            Divider().overlay(Theme.outlineVariant.opacity(0.5))
                        }
                        memberRow(member, isOwner: isOwner)
                    }
                }
            }
        }
    }

    private func memberRow(_ member: HouseholdMember, isOwner: Bool) -> some View {
        let title = memberTitle(member)
        let role = member.role == .owner ? "Ev sahibi" : "Üye"
        return HStack(spacing: Theme.gutterMD) {
            Text(initials(title))
                .themeText(.labelLg)
                .foregroundStyle(member.role == .owner ? Theme.onSecondaryContainer : Theme.onPrimaryContainer)
                .frame(width: 40, height: 40)
                .background(
                    member.role == .owner ? Theme.secondaryContainer : Theme.primaryContainer,
                    in: Circle()
                )
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .themeText(.titleMd)
                    .foregroundStyle(Theme.onSurface)
                    .lineLimit(1)
                MRBadge(title: role, tone: .neutral)
            }
            Spacer(minLength: 8)
            if isOwner, member.role == .member {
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
                    Image(systemName: "ellipsis")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(Theme.onSurfaceVariant)
                        .frame(width: 44, height: 44)
                }
                .accessibilityLabel("\(title) için işlemler")
            }
        }
        .padding(.horizontal, Theme.gutterLG)
        .padding(.vertical, Theme.gutterSM)
        .accessibilityElement(children: .contain)
    }

    private func memberTitle(_ member: HouseholdMember) -> String {
        let trimmed = member.displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty { return trimmed }
        if member.userId.caseInsensitiveCompare(session.account?.id ?? "") == .orderedSame { return "Sen" }
        return "Üye"
    }

    @ViewBuilder
    private var inviteCard: some View {
        if canInvite {
            VStack(alignment: .leading, spacing: Theme.gutterSM) {
                sectionTitle("Davet", subtitle: "Partner kodu ya da bağlantıyı kendi hesabıyla açar. İkinci kişiden sonra davet kapanır.")
                MRCard {
                    VStack(alignment: .leading, spacing: Theme.gutterMD) {
                        if HouseholdTestLaunch.showsTestModeControls, testMode.isEnabled, !session.showsPartnerControls {
                            Button("Test Partner katılsın") {
                                Task { await session.simulatePartnerJoin(in: modelContext) }
                            }
                            .buttonStyle(.mr(.secondary, expands: true))
                            .accessibilityIdentifier("household.partnerJoin")
                            .accessibilityHint("Davet kodunu ikinci üye olarak kabul eder")
                        }
                        if let invite = pendingInvite {
                            Text(invite.inviteCode)
                                .themeText(.headlineMd)
                                .foregroundStyle(Theme.onSurface)
                                .accessibilityLabel("Davet kodu \(invite.inviteCode)")
                            Text(HouseholdInviteLink.url(for: invite.inviteCode).absoluteString)
                                .themeText(.bodySm)
                                .foregroundStyle(Theme.onSurfaceVariant)
                                .textSelection(.enabled)
                            Button("Kodu kopyala") {
                                UIPasteboard.general.string = invite.inviteCode
                                session.statusMessage = "Kod kopyalandı."
                            }
                            .buttonStyle(.mr(.outline, expands: true))
                            .accessibilityHint("Davet kodunu panoya alır")
                            ShareLink(item: HouseholdInviteLink.url(for: invite.inviteCode)) {
                                Label("Davet bağlantısını paylaş", systemImage: "square.and.arrow.up")
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.mr(.primary, expands: true))
                            .accessibilityHint("Partnerin açacağı bağlantıyı paylaşır")
                            Button("Daveti yeniden gönder") {
                                session.resendInvite(inviteId: invite.id, in: modelContext)
                            }
                            .buttonStyle(.mr(.outline, expands: true))
                            .accessibilityIdentifier("household.inviteResend")
                            Button("Daveti geri al", role: .destructive) {
                                pendingAction = .cancelInvite(invite.id)
                            }
                            .accessibilityIdentifier("household.inviteCancel")
                        } else {
                            Button("Partnerini davet et") {
                                session.createInvite(in: modelContext)
                            }
                            .buttonStyle(.mr(.primary, expands: true))
                            .accessibilityIdentifier("household.invite")
                            .accessibilityHint("Altı haneli kod ve bağlantı oluşturur")
                        }
                    }
                }
            }
        }
    }

    private var planCard: some View {
        VStack(alignment: .leading, spacing: Theme.gutterSM) {
            sectionTitle("Bu hafta")
            MRCard {
                VStack(alignment: .leading, spacing: Theme.gutterMD) {
                    if let plan = session.snapshot.plan {
                        Text(plan.status.title)
                            .themeText(.titleMd)
                            .foregroundStyle(Theme.onSurface)
                            .accessibilityIdentifier("household.planStatus")
                        if plan.status == .needsDecisions {
                            Text("Bir akşam bu hafta olmaz dendi. Başka yemek seçmeden plan kapanmaz.")
                                .themeText(.bodySm)
                                .foregroundStyle(Theme.onSurfaceVariant)
                        }
                    } else {
                        Text("Henüz ortak plan yok. Bu Hafta kişisel planınla durur, ta ki birlikte bir hafta kurana kadar.")
                            .themeText(.bodySm)
                            .foregroundStyle(Theme.onSurfaceVariant)
                    }
                    Button("Ortak haftayı kur") {
                        planPulse += 1
                        session.generateSharedWeek(in: modelContext)
                    }
                    .buttonStyle(.mr(.primary, expands: true))
                    .accessibilityIdentifier("household.generateWeek")
                    .accessibilityHint("İki kişinin hafızasına ve bu haftanın kararlarına göre plan kurar")
                    if HouseholdTestLaunch.showsTestModeControls, testMode.isEnabled, session.showsPartnerControls {
                        Text("Test Partner evde. Tepkiler ortak haftanın yemeklerinde ve Bu Hafta kartında. Market işareti Market’te.")
                            .themeText(.bodySm)
                            .foregroundStyle(Theme.onSurfaceVariant)
                        if session.snapshot.plan?.meals.isEmpty == false {
                            Button("Test Partner marketi işaretlesin") {
                                Task { await session.partnerCheckNextGrocery(in: modelContext) }
                            }
                            .buttonStyle(.mr(.outline, expands: true))
                            .accessibilityIdentifier("household.partner.grocery")
                        }
                    }
                    if let plan = session.snapshot.plan {
                        ForEach(plan.meals.sorted { $0.dayOffset < $1.dayOffset }) { meal in
                            sharedMealRow(meal)
                        }
                    }
                }
            }
        }
    }

    private func sharedMealRow(_ meal: SharedMeal) -> some View {
        let label = HouseholdConflict.label(
            reactions: meal.reactions,
            memberIds: session.snapshot.members.map(\.userId)
        )
        return VStack(alignment: .leading, spacing: 6) {
            Text(WeekCalendar.dayTitle(offset: meal.dayOffset))
                .themeText(.labelSm)
                .foregroundStyle(Theme.onSurfaceVariant)
            Text(meal.title)
                .themeText(.titleMd)
                .foregroundStyle(Theme.onSurface)
            Text(label.title)
                .themeText(.bodySm)
                .foregroundStyle(label == .needsDecision ? Theme.primary : Theme.onSurfaceVariant)
            if session.showsPartnerControls {
                HouseholdPartnerMealControls(mealID: meal.id, session: session)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .contain)
    }

    private var preferenceCard: some View {
        VStack(alignment: .leading, spacing: Theme.gutterSM) {
            sectionTitle("Ev tercihleri", subtitle: "Bunlar evin ortak ayarı. Kişisel yemek hafızan burada durmaz.")
            MRCard {
                VStack(alignment: .leading, spacing: Theme.gutterLG) {
                    chipGroup(title: "Pişirme günleri") {
                        ForEach(0..<7, id: \.self) { offset in
                            MRChip(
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
                    chipGroup(title: "Hafta içi süre") {
                        ForEach(CookTimeOptions.minutes, id: \.self) { minutes in
                            MRChip(
                                title: CookTimeOptions.label(minutes),
                                isSelected: maxMinutes == minutes,
                                hint: "Hafta içi süreyi seçer"
                            ) {
                                maxMinutes = minutes
                            }
                        }
                    }
                    chipGroup(title: "Tercih edilen türler") {
                        ForEach(HouseholdPreferenceChoices.categories) { category in
                            MRChip(
                                title: category.title,
                                isSelected: selectedCategories.contains(category.rawValue),
                                hint: "Bu türü ev tercihlerine ekler"
                            ) {
                                toggle(category.rawValue, in: &selectedCategories)
                            }
                        }
                    }
                    chipGroup(title: "Tercih edilen protein") {
                        ForEach(HouseholdPreferenceChoices.proteinKeys, id: \.self) { key in
                            MRChip(
                                title: HouseholdPreferenceChoices.proteinTitle(key),
                                isSelected: selectedProteins.contains(key),
                                hint: "Bu proteini ev tercihlerine ekler"
                            ) {
                                toggle(key, in: &selectedProteins)
                            }
                        }
                    }
                }
            }
        }
    }

    private var avoidedCard: some View {
        VStack(alignment: .leading, spacing: Theme.gutterSM) {
            sectionTitle("Evde kaçınılan malzemeler", subtitle: "Ortak planda bu malzemeler elenir.")
            MRCard {
                VStack(alignment: .leading, spacing: Theme.gutterMD) {
                    MRSearchField(
                        prompt: "Malzeme ara",
                        text: $avoidedQuery,
                        identifier: "household.avoided.search"
                    )
                    if !avoidedChipIDs.isEmpty {
                        FlowLayout(spacing: Theme.gutterSM) {
                            ForEach(avoidedChipIDs, id: \.self) { id in
                                MRChip(
                                    title: HouseholdPreferenceChoices.ingredientTitle(id),
                                    isRemovable: true,
                                    hint: "Listeden çıkarır"
                                ) {
                                    avoidedIds.remove(id)
                                }
                            }
                        }
                        .accessibilityIdentifier("ingredient.selected")
                    }
                    avoidedSearchResults
                    Button("Ev tercihlerini kaydet") {
                        saveHouseholdPreferences()
                    }
                    .buttonStyle(.mr(.primary, expands: true))
                    .disabled(!householdPreferenceDraftChanged)
                    .accessibilityIdentifier("household.preferences.save")
                    InlineSaveFeedback(notice: preferenceSaveNotice)
                }
            }
        }
    }

    @ViewBuilder
    private var avoidedSearchResults: some View {
        let trimmed = avoidedQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty {
            let matches = IngredientDictionary.shared.search(trimmed, limit: 8)
            if matches.isEmpty {
                Text("Eşleşen malzeme yok.")
                    .themeText(.bodySm)
                    .foregroundStyle(Theme.onSurfaceVariant)
            } else {
                ForEach(matches) { entry in
                    Button {
                        if avoidedIds.contains(entry.id) {
                            avoidedIds.remove(entry.id)
                        } else {
                            avoidedIds.insert(entry.id)
                        }
                        avoidedQuery = ""
                    } label: {
                        HStack {
                            Text(entry.name)
                                .themeText(.bodyMd)
                                .foregroundStyle(Theme.onSurface)
                            Spacer()
                            if avoidedIds.contains(entry.id) {
                                Image(systemName: "checkmark")
                                    .foregroundStyle(Theme.primary)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("ingredient.match.\(entry.id)")
                }
            }
        }
    }

    private var avoidedChipIDs: [String] {
        avoidedIds.sorted()
    }

    private var activityCard: some View {
        VStack(alignment: .leading, spacing: Theme.gutterSM) {
            sectionTitle("Kararlar", subtitle: "Planın nasıl bu hale geldiğini gösterir.")
            MRCard {
                VStack(alignment: .leading, spacing: Theme.gutterMD) {
                    if session.snapshot.activities.isEmpty {
                        Text("Henüz ortak bir karar yok.")
                            .themeText(.bodySm)
                            .foregroundStyle(Theme.onSurfaceVariant)
                    } else {
                        let visible = showsAllActivities
                            ? session.snapshot.activities
                            : Array(session.snapshot.activities.prefix(5))
                        ForEach(visible) { activity in
                            activityRow(activity)
                        }
                        if session.snapshot.activities.count > 5 {
                            Button(showsAllActivities
                                   ? "Daha az göster"
                                   : "Fazlasını göster (\(session.snapshot.activities.count - 5))") {
                                showsAllActivities.toggle()
                            }
                            .buttonStyle(.mr(.outline, expands: true))
                            .accessibilityIdentifier("household.activities.toggle")
                        }
                    }
                }
            }
        }
    }

    private func activityRow(_ activity: HouseholdActivity) -> some View {
        let summary = HouseholdActivityCopy.summary(
            kind: activity.kind,
            mealTitle: activity.mealTitle,
            detail: activity.detail
        )
        let when = HouseholdSyncStatusLine.relativeText(activity.createdAt)
        return VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline) {
                Text(activity.actorName)
                    .themeText(.titleMd)
                    .foregroundStyle(Theme.onSurface)
                Spacer(minLength: 8)
                Text(when)
                    .themeText(.labelSm)
                    .foregroundStyle(Theme.onSurfaceVariant)
            }
            Text(summary)
                .themeText(.bodySm)
                .foregroundStyle(Theme.onSurfaceVariant)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(activity.actorName), \(summary), \(when)")
    }

    private var dangerCard: some View {
        VStack(alignment: .leading, spacing: Theme.gutterSM) {
            if session.snapshot.role(of: session.account?.id ?? "") == .owner {
                if session.snapshot.members.count > 1 {
                    Button("Ayrıl ve ev sahipliğini devret", role: .destructive) {
                        pendingAction = .leave
                    }
                    .buttonStyle(.mr(.destructive, expands: true))
                    .accessibilityIdentifier("household.leave")
                }
                Button("Ev halkını sil", role: .destructive) {
                    pendingAction = .delete
                }
                .buttonStyle(.mr(.destructive, expands: true))
                .accessibilityIdentifier("household.delete")
                .accessibilityHint("Evi kapatır. Kişisel hafıza ve tarifler kalır. Ortak plan evle kalır.")
            } else {
                Button("Ev halkından ayrıl", role: .destructive) {
                    pendingAction = .leave
                }
                .buttonStyle(.mr(.destructive, expands: true))
                .accessibilityIdentifier("household.leave")
            }
            Button(session.isTestMode ? "Test oturumunu kapat" : "Oturumu kapat") {
                session.signOut(in: modelContext)
            }
            .buttonStyle(.mr(.outline, expands: true))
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

    private func chipGroup<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: Theme.gutterSM) {
            Text(title)
                .themeText(.labelLg)
                .foregroundStyle(Theme.onSurface)
            FlowLayout(spacing: Theme.gutterSM) {
                content()
            }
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

    private func initials(_ name: String) -> String {
        let parts = name.split(whereSeparator: { $0.isWhitespace })
        let letters = parts.prefix(2).compactMap { $0.first }
        if letters.isEmpty { return "?" }
        return String(letters).uppercased(with: Locale(identifier: "tr_TR"))
    }

    private var pendingInvite: HouseholdInvite? {
        session.snapshot.invites.last { $0.status == .pending && $0.expiresAt > .now }
    }

    private var savedHouseholdName: String {
        session.snapshot.household?.name.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    }

    private var householdNameIsDirty: Bool {
        let draft = renameName.trimmingCharacters(in: .whitespacesAndNewlines)
        return !draft.isEmpty && draft != savedHouseholdName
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
    var status: HouseholdSyncStatus
    var onRetry: () -> Void

    var body: some View {
        HStack(alignment: .center, spacing: 8) {
            HStack(alignment: .center, spacing: 8) {
                if status.phase == .syncing {
                    ProgressView()
                } else {
                    Circle()
                        .fill(dotTone)
                        .frame(width: 8, height: 8)
                        .accessibilityHidden(true)
                }
                Text(statusText)
                    .themeText(.bodySm)
                    .foregroundStyle(statusTone)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel(statusText)
            .accessibilityIdentifier("household.sync.status")
            Spacer(minLength: 8)
            if status.offersRetry {
                Button("Yeniden dene", action: onRetry)
                    .themeText(.labelSm)
                    .foregroundStyle(Theme.primary)
                    .buttonStyle(.borderless)
                    .accessibilityIdentifier("household.sync.retry")
                    .accessibilityLabel("Yeniden dene")
            }
        }
    }

    private var statusTone: Color {
        switch status.phase {
        case .error, .unreachable, .sessionExpired: Theme.error
        case .syncing: Theme.primary
        case .offline, .connected: Theme.onSurfaceVariant
        }
    }

    private var dotTone: Color {
        status.isHealthy ? Theme.positiveText : Theme.error
    }

    private var statusText: String {
        status.title { Self.relativeText($0) }
    }

    static func relativeText(_ date: Date, now: Date = .now) -> String {
        let formatter = RelativeDateTimeFormatter()
        formatter.locale = Locale(identifier: "tr_TR")
        formatter.unitsStyle = .full
        return formatter.localizedString(for: date, relativeTo: now)
    }
}
