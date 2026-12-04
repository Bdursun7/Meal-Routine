import Foundation
import Observation
import SwiftData
#if canImport(UIKit)
import UIKit
#endif
#if canImport(UserNotifications)
import UserNotifications
#endif

/// In-memory household board plus the local cache.
/// CloudKit is the store when test mode is off and this build can sign iCloud.
/// Test mode uses FakeHouseholdBackend and never calls CloudKit, Apple sign-in, or push.
@MainActor
@Observable
final class HouseholdSession {
    static let shared = HouseholdSession()

    var account: HouseholdUser?
    var snapshot: HouseholdSnapshot = .empty()
    var syncState: HouseholdSyncState = .idle
    var lastSyncedAt: Date?
    var pendingOutboxCount = 0
    var statusMessage: String?
    var pendingInviteCode: String?
    var offersPantryTransfer = false
    private var deliveredPushIDs: Set<UUID> = []
    private var isStarted = false
    /// Keeps test-mode pushes in order so a later invite is not overwritten by an earlier save.
    private var testSyncChain: Task<Void, Never>?
    /// One drain at a time. A drain stores the whole outbox, so two at once would drop each other's edits.
    private var drainTask: Task<Void, Never>?
    private var drainRequested = false
    /// One household pull at a time. Pull-to-refresh and `.task` share it, and the work
    /// runs on an unstructured task so a cancelled SwiftUI task does not abort the request.
    private var refreshTask: Task<Void, Never>?
    private var boardGate = HouseholdSyncGate()
    private var redrainTask: Task<Void, Never>?
    private var pollTask: Task<Void, Never>?
    private var lastAddressRecovery: Date?
    /// Auth found the session gone before the cached household was loaded.
    private var expiredBeforeStart = false
    /// The main context from `start`, used to resume after a sign-in that happens outside a view's context.
    private var startedContext: ModelContext?

    var hasHousehold: Bool { snapshot.hasHousehold }

    var syncStatus: HouseholdSyncStatus {
        HouseholdSyncStatus(state: syncState, lastSyncedAt: lastSyncedAt, pendingCount: pendingOutboxCount)
    }

    var isTestMode: Bool { HouseholdTestMode.shared.isEnabled }

    /// Shared week replaces the personal week only while this account is in a household.
    var isHouseholdMode: Bool { account != nil && snapshot.hasHousehold }

    var showsPartnerControls: Bool {
        HouseholdTestLaunch.showsTestModeControls
            && isTestMode
            && snapshot.member(HouseholdTestPartner.userID) != nil
    }

    func start(in context: ModelContext) async {
        if UITestLaunch.isEnabled {
            isStarted = true
            return
        }
        if HouseholdTestLaunch.isRequestedByLaunch {
            HouseholdTestMode.shared.setEnabled(true)
        }
        if !isStarted {
            if isTestMode, HouseholdTestLaunch.isResetRequested {
                resetTestData(in: context)
                statusMessage = nil
            } else {
                account = HouseholdAccountStore.load(testMode: isTestMode)
                snapshot = HouseholdCacheStore.load(in: context, key: clientCacheKey)
                if isTestMode {
                    restoreTestServer(in: context)
                }
            }
            isStarted = true
            if expiredBeforeStart {
                expiredBeforeStart = false
                if !noteSessionExpired() {
                    dropAccount(message: HouseholdError.sessionExpired.errorDescription ?? "")
                }
            }
        }
        startedContext = context
        resetFailedEdits(in: context)
        await refresh(in: context)
        await consumePendingInvite(in: context)
        await drainPending(in: context)
        refreshPendingOutboxCount(in: context)
    }

    /// Manual retry and pull-to-refresh: resend failed edits now, then pull everything.
    func syncNow(in context: ModelContext) async {
        resetFailedEdits(in: context)
        boardGate.reset()
        await refresh(in: context)
        await drainPending(in: context)
    }

    /// Polls the board while the app is on screen. Members and invites come with a full refresh every few ticks.
    func setForegroundActive(_ active: Bool, in context: ModelContext) {
        pollTask?.cancel()
        pollTask = nil
        guard active, !UITestLaunch.isEnabled else { return }
        pollTask = Task { @MainActor [weak self] in
            var tick = 0
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(HouseholdSyncPoll.interval))
                guard let self, !Task.isCancelled else { return }
                guard HouseholdSyncPoll.shouldPoll(
                    householdMode: self.isHouseholdMode,
                    remoteAPI: self.usesHouseholdAPI,
                    online: SyncEngine.shared.online,
                    state: self.syncState
                ) else { continue }
                tick += 1
                if tick % HouseholdSyncPoll.fullRefreshEvery == 0 {
                    await self.refresh(in: context)
                }
                await self.drainPending(in: context)
            }
        }
    }

    func adoptAccount(id: String, displayName: String?) {
        adoptAppleUser(id: id, displayName: displayName)
    }

    func adoptAppleUser(id: String, displayName: String?) {
        let trimmed = displayName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let existing = account?.displayName ?? ""
        let name = trimmed.isEmpty ? existing : trimmed
        let user = HouseholdUser(
            id: id,
            displayName: name,
            createdAt: account?.createdAt ?? .now
        )
        let resumes = syncState == .sessionExpired
        account = user
        HouseholdAccountStore.save(user, testMode: isTestMode)
        statusMessage = nil
        guard resumes else { return }
        syncState = .idle
        if let context = startedContext {
            Task { await self.syncNow(in: context) }
        }
    }

    /// The refresh token is gone. A household member keeps the shared week on screen and queues edits until sign-in.
    /// Returns false when there is no household to keep, so the caller signs the account out as before.
    @discardableResult
    func noteSessionExpired() -> Bool {
        guard !isTestMode else { return false }
        if !isStarted {
            guard HouseholdAccountStore.load(testMode: false) != nil else { return false }
            expiredBeforeStart = true
            return true
        }
        guard account != nil, snapshot.hasHousehold else { return false }
        syncState = .sessionExpired
        statusMessage = HouseholdError.sessionExpired.errorDescription
        redrainTask?.cancel()
        redrainTask = nil
        return true
    }

    func signInForTest() {
        guard isTestMode else { return }
        adoptAppleUser(
            id: HouseholdTestPartner.localUserID,
            displayName: HouseholdTestPartner.localDisplayName
        )
        statusMessage = "Test oturumu açıldı. Apple kimliği yok."
    }

    func signOut(in context: ModelContext) {
        account = nil
        HouseholdAccountStore.clear(testMode: isTestMode)
        if syncState == .sessionExpired { syncState = .idle }
        if !isTestMode {
            Task { await AuthSession.shared.signOutTokensOnly() }
        }
        statusMessage = isTestMode
            ? "Test oturumu kapatıldı. Ev verisi bu telefonda duruyor."
            : "Bu telefonda oturum kapatıldı."
    }

    func dropAccount(message: String) {
        account = nil
        HouseholdAccountStore.clear(testMode: isTestMode)
        statusMessage = message
        if syncState == .sessionExpired { syncState = .idle }
    }

    func setTestMode(_ enabled: Bool, in context: ModelContext) async {
        guard isTestMode != enabled else { return }
        HouseholdCacheStore.save(snapshot, in: context, key: clientCacheKey)
        if isTestMode, let data = try? FakeHouseholdBackend.shared.exportData() {
            HouseholdCacheStore.saveData(data, in: context, key: HouseholdCacheBox.testServerKey)
        }
        HouseholdTestMode.shared.setEnabled(enabled)
        deliveredPushIDs = []
        snapshot = HouseholdCacheStore.load(in: context, key: clientCacheKey)
        account = HouseholdAccountStore.load(testMode: enabled)
        PendingOperationStore.replace([], in: context)
        if enabled {
            restoreTestServer(in: context)
            statusMessage = "Test modu açık. Apple, iCloud ve bildirim yok."
            syncState = .idle
        } else {
            FakeHouseholdBackend.shared.setOffline(false)
            statusMessage = "Test modu kapalı."
            #if canImport(UIKit)
            if HouseholdTestLaunch.allowsAppleServices {
                UIApplication.shared.registerForRemoteNotifications()
            }
            #endif
            await refresh(in: context)
        }
    }

    func resetTestData(in context: ModelContext) {
        guard isTestMode else { return }
        FakeHouseholdBackend.shared.reset()
        HouseholdTestMode.shared.clearNotices()
        HouseholdTestMode.shared.clearSyncSimulation()
        HouseholdAccountStore.clear(testMode: true)
        HouseholdCacheStore.clear(in: context, key: HouseholdCacheBox.testClientKey)
        HouseholdCacheStore.clear(in: context, key: HouseholdCacheBox.testServerKey)
        account = nil
        snapshot = .empty()
        deliveredPushIDs = []
        PendingOperationStore.replace([], in: context)
        syncState = .idle
        statusMessage = "Test verisi silindi."
    }

    func queueInvite(_ code: String) {
        pendingInviteCode = HouseholdInviteCode.normalize(code)
    }

    func createHousehold(name: String, in context: ModelContext) {
        guard let account else {
            statusMessage = signedInRequired
            return
        }
        guard !snapshot.hasHousehold else {
            statusMessage = HouseholdError.alreadyInHousehold.errorDescription
            return
        }
        if usesHouseholdAPI {
            Task { await self.createRemote(name: name, in: context) }
            return
        }
        if refuseMissingServer() { return }
        do {
            snapshot = try HouseholdReducer.createHousehold(user: account, name: name, now: .now)
            statusMessage = HouseholdWeekCopy.householdCreated
            Analytics.track(.householdCreated)
            persist(in: context)
            offerPantryTransferIfNeeded(in: context)
            enqueueTestSync { await self.push(in: context) }
        } catch {
            statusMessage = error.localizedDescription
        }
    }

    func createInvite(in context: ModelContext) {
        guard let account else {
            statusMessage = signedInRequired
            return
        }
        if usesHouseholdAPI {
            Task { await self.inviteRemote(in: context) }
            return
        }
        if refuseMissingServer() { return }
        do {
            let invite = try HouseholdReducer.createInvite(
                snapshot: &snapshot,
                user: account,
                now: .now,
                seed: UInt64.random(in: 1...9_999_999_999)
            )
            statusMessage = "Davet kodu \(invite.inviteCode)"
            Analytics.track(.inviteSent)
            persist(in: context)
            enqueueTestSync { await self.publish(invite: invite, in: context) }
        } catch {
            statusMessage = error.localizedDescription
        }
    }

    func acceptInvite(code: String, in context: ModelContext) async {
        guard let account else {
            queueInvite(code)
            statusMessage = signedInRequired
            return
        }
        if snapshot.hasHousehold, snapshot.member(account.id) == nil {
            statusMessage = HouseholdError.alreadyInHousehold.errorDescription
            return
        }
        if usesHouseholdAPI {
            await performRemote(in: context, success: "Ev halkına katıldın.", event: .householdJoined) {
                try await self.lifecycleAPI().accept(code: code)
            }
            pendingInviteCode = nil
            if snapshot.hasHousehold { offerPantryTransferIfNeeded(in: context) }
            return
        }
        if refuseMissingServer() { return }
        syncState = .syncing
        do {
            let transport = activeTransport()
            let lookup = try await transport.lookup(code: code)
            if lookup.status == HouseholdInviteStatus.revoked.rawValue { throw HouseholdError.inviteRevoked }
            if lookup.expiresAt <= .now { throw HouseholdError.inviteExpired }
            if let url = lookup.shareURL {
                try await transport.acceptShare(url: url)
                if let remote = try await transport.pullShared(url: url) {
                    snapshot = HouseholdConflictResolver.merge(local: snapshot.hasHousehold ? snapshot : remote, server: remote)
                }
            }
            try HouseholdReducer.acceptInvite(snapshot: &snapshot, user: account, code: code, now: .now)
            persist(in: context)
            try HouseholdPlanBridge.apply(snapshot: snapshot, in: context)
            await push(in: context)
            statusMessage = "Ev halkına katıldın."
            Analytics.track(.householdJoined)
            Analytics.track(.inviteAccepted)
            offerPantryTransferIfNeeded(in: context)
            pendingInviteCode = nil
            syncState = .idle
        } catch let error as HouseholdError where error == .offline {
            syncState = .offline
            statusMessage = error.errorDescription
        } catch {
            syncState = .failed
            statusMessage = error.localizedDescription
        }
    }

    func revoke(inviteId: UUID, in context: ModelContext) {
        guard let account else { return }
        if usesHouseholdAPI {
            Task { await self.cancelRemote(inviteId: inviteId, in: context) }
            return
        }
        if refuseMissingServer() { return }
        do {
            try HouseholdReducer.revokeInvite(snapshot: &snapshot, userId: account.id, inviteId: inviteId, now: .now)
            persist(in: context)
            enqueueTestSync { await self.push(in: context) }
        } catch {
            statusMessage = error.localizedDescription
        }
    }

    func remove(memberId: String, in context: ModelContext) {
        guard let account else { return }
        if usesHouseholdAPI {
            Task { await self.removeRemote(memberId: memberId, in: context) }
            return
        }
        if refuseMissingServer() { return }
        do {
            try HouseholdReducer.removeMember(snapshot: &snapshot, actorId: account.id, memberUserId: memberId, now: .now)
            persist(in: context)
            enqueueTestSync { await self.push(in: context) }
        } catch {
            statusMessage = error.localizedDescription
        }
    }

    func leave(in context: ModelContext) {
        guard let account else { return }
        if usesHouseholdAPI {
            let transferring = snapshot.role(of: account.id) == .owner && snapshot.members.count > 1
            let message = transferring
                ? "Ev sahipliği devredildi. Ortak plan evde kaldı. Kişisel verin duruyor."
                : "Ev halkından ayrıldın. Kişisel verin duruyor."
            Task { await self.leaveRemote(message: message, in: context) }
            return
        }
        if refuseMissingServer() { return }
        let householdId = snapshot.household?.id
        let ownerAlone = snapshot.role(of: account.id) == .owner && snapshot.members.count <= 1
        do {
            try HouseholdReducer.leave(snapshot: &snapshot, userId: account.id, now: .now)
            persist(in: context)
            if ownerAlone, let householdId {
                let transport = activeTransport()
                Task { try? await transport.deleteBoard(householdId: householdId) }
            } else {
                enqueueTestSync { await self.push(in: context) }
            }
            statusMessage = ownerAlone
                ? "Ev halkı kapandı. Kişisel verin duruyor."
                : "Ev halkından ayrıldın. Ortak plan evde kaldı."
        } catch {
            statusMessage = error.localizedDescription
        }
    }

    func renameHousehold(name: String, in context: ModelContext) {
        Task { await saveHouseholdName(name, in: context) }
    }

    func saveHouseholdName(_ name: String, in context: ModelContext) async {
        guard account != nil else { return }
        if usesHouseholdAPI {
            await renameRemote(name: name, in: context)
            return
        }
        if refuseMissingServer() { return }
        guard let account else { return }
        do {
            try HouseholdReducer.rename(snapshot: &snapshot, userId: account.id, name: name, now: .now)
            persist(in: context)
            enqueueTestSync { await self.push(in: context) }
            statusMessage = "Ev halkının adı güncellendi."
        } catch {
            statusMessage = error.localizedDescription
        }
    }

    func resendInvite(inviteId: UUID, in context: ModelContext) {
        guard let account else { return }
        if usesHouseholdAPI {
            Task { await self.resendRemote(inviteId: inviteId, in: context) }
            return
        }
        if refuseMissingServer() { return }
        do {
            let invite = try HouseholdReducer.resendInvite(snapshot: &snapshot, userId: account.id, inviteId: inviteId, now: .now)
            persist(in: context)
            enqueueTestSync { await self.publish(invite: invite, in: context) }
            statusMessage = "Davet yeniden gönderildi. Kod \(invite.inviteCode)"
        } catch {
            statusMessage = error.localizedDescription
        }
    }

    func rejectInvite(code: String, in context: ModelContext) {
        if usesHouseholdAPI {
            Task { await self.rejectRemote(code: code, in: context) }
            return
        }
        if refuseMissingServer() { return }
        Task { await self.rejectOnFake(code: code, in: context) }
    }

    func transferOwnership(to memberId: String, in context: ModelContext) {
        guard let account else { return }
        if usesHouseholdAPI {
            Task { await self.transferRemote(memberId: memberId, in: context) }
            return
        }
        if refuseMissingServer() { return }
        do {
            try HouseholdReducer.transferOwnership(snapshot: &snapshot, actorId: account.id, memberUserId: memberId, now: .now)
            persist(in: context)
            enqueueTestSync { await self.push(in: context) }
            statusMessage = "Ev sahipliği devredildi. Ortak plan evde kaldı."
        } catch {
            statusMessage = error.localizedDescription
        }
    }

    func deleteHousehold(in context: ModelContext) {
        guard let account, let householdId = snapshot.household?.id else { return }
        if usesHouseholdAPI {
            Task { await self.deleteRemote(in: context) }
            return
        }
        if refuseMissingServer() { return }
        do {
            snapshot = try HouseholdReducer.deleteHousehold(snapshot: &snapshot, userId: account.id)
            persist(in: context)
            statusMessage = "Ev halkı silindi. Kişisel planın duruyor."
            let transport = activeTransport()
            Task {
                try? await transport.deleteBoard(householdId: householdId)
            }
        } catch {
            statusMessage = error.localizedDescription
        }
    }

    @discardableResult
    func updatePreference(
        cookingDays: [Int],
        maxWeekdayMinutes: Int,
        preferredCategories: [String],
        preferredProteins: [String],
        avoidedIngredients: [String],
        in context: ModelContext
    ) -> Bool {
        guard let account else { return false }
        let categories = HouseholdPreferenceChoices.categories(from: preferredCategories)
        let proteins = HouseholdPreferenceChoices.proteins(from: preferredProteins)
        let avoided = HouseholdPreferenceChoices.avoidedIds(from: avoidedIngredients)
        let preferenceBefore = snapshot.preference
        if Set(preferenceBefore?.cookingDays ?? []) != Set(cookingDays),
           !HouseholdPermissions.canEditCookingDays(snapshot, userId: account.id) {
            statusMessage = HouseholdPermissions.ownerOnlyDays
            return false
        }
        let preferenceBase = preferenceBefore.map { preference in
            preference.baseRevision == 0 ? preference.revision : preference.baseRevision
        } ?? 1
        do {
            try HouseholdReducer.updatePreference(
                snapshot: &snapshot,
                userId: account.id,
                cookingDays: cookingDays,
                maxWeekdayMinutes: maxWeekdayMinutes,
                preferredCategories: categories,
                preferredProteins: proteins,
                avoidedIngredients: avoided,
                now: .now
            )
            persist(in: context)
            finishSharedEdit(
                entityType: "preference",
                entityId: snapshot.household?.id.uuidString ?? account.id,
                operationType: "update",
                body: BoardMutationEncoder.preference(
                    householdId: snapshot.household?.id ?? UUID(),
                    baseRevision: preferenceBase,
                    cookingDays: cookingDays,
                    maxWeekdayMinutes: maxWeekdayMinutes,
                    preferredCategories: categories,
                    preferredProteins: proteins,
                    avoidedIngredients: avoided
                ),
                in: context
            )
            statusMessage = "Ev tercihleri kaydedildi."
            return true
        } catch {
            statusMessage = error.localizedDescription
            return false
        }
    }

    /// Updates the signed-in member row after the account name changes, before the next refresh.
    func applyOwnDisplayName(_ name: String, in context: ModelContext) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let id = account?.id else { return }
        adoptAppleUser(id: id, displayName: trimmed)
        if let index = snapshot.members.firstIndex(where: { $0.userId.caseInsensitiveCompare(id) == .orderedSame }) {
            snapshot.members[index].displayName = trimmed
        }
        persist(in: context)
    }

    func generateSharedWeek(
        in context: ModelContext,
        wizard: WeekWizardOptions? = nil,
        draft: WeekDraft? = nil,
        now: Date = .now
    ) {
        guard let account else {
            statusMessage = signedInRequired
            return
        }
        guard snapshot.hasHousehold else { return }
        guard HouseholdPermissions.canBuildSharedWeek(snapshot, userId: account.id) else {
            statusMessage = HouseholdPermissions.ownerOnlyBuild
            return
        }
        do {
            let recipes = try context.fetch(FetchDescriptor<Recipe>())
            let feedback = try context.fetch(FetchDescriptor<RecipeFeedback>())
            let prefs = try UserPrefsStore.existing(in: context)
            publishPersonalRecipes(recipes, ownerId: account.id)
            let ratings = FeedbackIndex.latestRatings(in: feedback)
            let memories = (try? MealMemoryService.snapshots(in: context)) ?? [:]
            let disliked = Set(prefs?.dislikedIngredientIds ?? [])
            let selfTaste = MemberTaste(
                userId: account.id,
                displayName: HouseholdReducer.displayName(account),
                memories: memories,
                dislikedIngredientIds: disliked
            )
            HouseholdReducer.publishTaste(
                snapshot: &snapshot,
                projection: MemberTasteProjectionBuilder.make(
                    userId: account.id,
                    displayName: selfTaste.displayName,
                    memories: memories,
                    dislikedIngredientIds: disliked,
                    now: now
                )
            )
            let tastes = sharedTastes(selfTaste)
            let rule = SharedWeekRules.planningRule(snapshot: snapshot, evenings: wizard?.clampedEvenings)
            let weekStart = WeekCalendar.weekStart(containing: now)
            let sameWeek = snapshot.plan.map { WeekCalendar.isSameDay($0.weekStart, weekStart) } ?? false
            let locked = sameWeek ? (snapshot.plan?.meals.filter { $0.cookedAt != nil } ?? []) : []
            var vetoes = Set((snapshot.plan?.meals ?? []).filter { HouseholdConflict.needsDecision($0.reactions) }.map(\.recipeSlug))
            vetoes.formUnion(locked.map(\.recipeSlug))
            let requestedOffsets = rule.dayOffsets
            let evenings = requestedOffsets.count
            let lockedOffsets = Set(locked.map(\.dayOffset))
            let openOffsets = requestedOffsets.filter { !lockedOffsets.contains($0) }
            let pantry = wizard?.prioritizePantry == true ? sharedPantryStock(in: context) : []
            let slugs: [String]
            if let draft {
                slugs = draft.slots.filter { !$0.isLocked }.sorted { $0.dayOffset < $1.dayOffset }.map(\.slug)
            } else if openOffsets.isEmpty {
                slugs = []
            } else {
                slugs = HouseholdPlanner.slugs(
                    candidates: HouseholdPlanBridge.candidates(
                        recipes: recipes,
                        ratings: ratings,
                        projections: snapshot.recipeProjections
                    ),
                    evenings: evenings,
                    dayOffsets: openOffsets,
                    maxCookMinutes: rule.maxCookMinutes,
                    weekdayCap: nil,
                    tastes: tastes,
                    memory: snapshot.memory,
                    vetoSlugs: vetoes,
                    householdAvoided: rule.avoided,
                    preferredCategories: rule.preferredCategories,
                    preferredProteins: rule.preferredProteins,
                    allowsHard: rule.difficulty == .openToHard,
                    difficulty: rule.difficulty,
                    wizard: wizard,
                    pantryStock: pantry,
                    now: now
                )
            }
            if slugs.isEmpty, locked.isEmpty {
                statusMessage = PlanExplanationBuilder.emptyPool
                return
            }
            let names = Dictionary(recipes.map { ($0.slug, $0.displayName) }, uniquingKeysWith: { first, _ in first })
            let owners = Dictionary(snapshot.recipeProjections.map { ($0.slug, $0.ownerUserId) }, uniquingKeysWith: { first, _ in first })
            var placeOffsets = draft?.slots.map(\.dayOffset) ?? requestedOffsets
            for meal in locked where !placeOffsets.contains(meal.dayOffset) {
                placeOffsets.append(meal.dayOffset)
            }
            if draft != nil {
                placeOffsets.sort()
            }
            var slugIndex = 0
            var drafts: [HouseholdMealDraft] = []
            for offset in placeOffsets {
                if let kept = locked.first(where: { $0.dayOffset == offset }) {
                    drafts.append(
                        HouseholdMealDraft(
                            dayOffset: offset,
                            recipeSlug: kept.recipeSlug,
                            title: kept.title,
                            recipeOwnerUserId: kept.recipeOwnerUserId,
                            cookedAt: kept.cookedAt,
                            preservedID: kept.id
                        )
                    )
                } else if slugIndex < slugs.count {
                    let slug = slugs[slugIndex]
                    slugIndex += 1
                    drafts.append(
                        HouseholdMealDraft(
                            dayOffset: offset,
                            recipeSlug: slug,
                            title: names[slug] ?? snapshot.recipeProjections.first { $0.slug == slug }?.title ?? slug,
                            recipeOwnerUserId: owners[slug]
                        )
                    )
                }
            }
            guard !drafts.isEmpty else {
                statusMessage = PlanExplanationBuilder.emptyPool
                return
            }
            let preservedPlanId = sameWeek ? snapshot.plan?.id : nil
            let serverBase = sameWeek ? (snapshot.plan?.baseRevision ?? 0) : 0
            let nextRevision = sameWeek ? (snapshot.plan?.revision ?? 0) + 1 : 1
            try HouseholdReducer.installPlan(
                snapshot: &snapshot,
                drafts: drafts,
                weekStart: weekStart,
                actor: account,
                now: now,
                planId: preservedPlanId ?? UUID(),
                planRevision: nextRevision,
                planBaseRevision: serverBase
            )
            try HouseholdPlanBridge.apply(snapshot: snapshot, in: context, now: now)
            if openOffsets.isEmpty {
                statusMessage = PlanExplanationBuilder.lockedMeals
            } else if slugs.count < openOffsets.count {
                statusMessage = PlanExplanationBuilder.shortPool(filled: drafts.count, requested: requestedOffsets.count)
            } else {
                statusMessage = HouseholdWeekCopy.planReady
            }
            if let message = statusMessage,
               message != HouseholdWeekCopy.planReady,
               let week = try WeekPlanService.currentWeek(in: context, now: now) {
                week.explanation = message
                try context.save()
            }
            persist(in: context)
            notifyPartners()
            if let plan = snapshot.plan {
                finishSharedEdit(
                    entityType: "plan",
                    entityId: plan.id.uuidString,
                    operationType: "upsert",
                    body: BoardMutationEncoder.plan(plan, baseRevision: serverBase, replacing: serverBase > 0 ? serverBase : nil),
                    in: context
                )
            }
        } catch {
            statusMessage = error.localizedDescription
        }
    }

    /// Member taste keeps memories and vetoes. Dislikes come only from the merged household preferences,
    /// so the shared week does not depend on which phone built it.
    private func sharedTastes(_ selfTaste: MemberTaste) -> [MemberTaste] {
        var tastes = [selfTaste]
        tastes.append(contentsOf: snapshot.tasteProjections.filter { $0.userId != selfTaste.userId }.map(MemberTasteProjectionBuilder.taste(from:)))
        return tastes.map { taste in
            var copy = taste
            copy.dislikedIngredientIds = []
            return copy
        }
    }

    var isHouseholdOwner: Bool {
        HouseholdPermissions.isOwner(snapshot, userId: account?.id)
    }

    /// Owner check, then the server board and member rows, so a build starts from the canonical week.
    /// A local plan the server does not hold is replaced by the server plan here (server wins).
    func prepareSharedBuild(in context: ModelContext) async -> Bool {
        guard let account else {
            statusMessage = signedInRequired
            return false
        }
        guard HouseholdPermissions.canBuildSharedWeek(snapshot, userId: account.id) else {
            statusMessage = HouseholdPermissions.ownerOnlyBuild
            return false
        }
        if usesHouseholdAPI, let householdId = snapshot.household?.id {
            do {
                try await reloadBoard(householdId: householdId, in: context)
            } catch {
                statusMessage = Self.boardNeededBeforeBuild
                return false
            }
            await refreshMemberPreferences(householdId: householdId, in: context)
        } else if isTestMode {
            await refresh(in: context)
        }
        guard HouseholdPermissions.canBuildSharedWeek(snapshot, userId: account.id) else {
            statusMessage = HouseholdPermissions.ownerOnlyBuild
            return false
        }
        return true
    }

    static let boardNeededBeforeBuild = "Sunucudaki ortak hafta alınamadı. Bağlantını kontrol edip yeniden dene."

    func memberPreference(for userId: String) -> HouseholdMemberPreference? {
        snapshot.memberPreferences?.first { $0.userId.caseInsensitiveCompare(userId) == .orderedSame }
    }

    var mergedMemberPreferences: HouseholdMergedPreferences {
        HouseholdMemberPreferenceMerge.merge(snapshot.memberPreferences ?? [], memberIds: snapshot.members.map(\.userId))
    }

    /// Saves the signed-in member's own row. Other members' rows are read-only.
    @discardableResult
    func saveOwnMemberPreference(_ edited: HouseholdMemberPreference, in context: ModelContext) async -> Bool {
        guard let account, snapshot.hasHousehold else {
            statusMessage = signedInRequired
            return false
        }
        guard HouseholdPermissions.canEditPreferences(of: edited.userId, userId: account.id) else {
            statusMessage = "Yalnızca kendi tercihlerini değiştirebilirsin."
            return false
        }
        let current = memberPreference(for: account.id)
        var row = edited
        row.userId = account.id.lowercased()
        row.avoidedIngredients = Array(Set(row.avoidedIngredients)).sorted()
        row.baseRevision = current?.baseRevision ?? 0
        row.revision = row.baseRevision + 1
        row.updatedAt = .now
        var rows = snapshot.memberPreferences ?? []
        rows.removeAll { $0.userId.caseInsensitiveCompare(account.id) == .orderedSame }
        rows.append(row)
        snapshot.memberPreferences = rows
        persist(in: context)
        guard usesHouseholdAPI, let householdId = snapshot.household?.id else {
            if isTestMode {
                finishSharedEdit(entityType: "memberPreference", entityId: row.userId, operationType: "update", body: Data(), in: context)
            }
            statusMessage = Self.savedPreferenceCopy(isOwner: isHouseholdOwner)
            return true
        }
        return await pushOwnMemberPreference(householdId: householdId, in: context)
    }

    private static func savedPreferenceCopy(isOwner: Bool) -> String {
        isOwner
            ? "Tercihlerin kaydedildi. Haftayı yeniden kurduğunda uygulanır."
            : "Tercihlerin kaydedildi. Yönetici haftayı yeniden kurduğunda uygulanır."
    }

    @discardableResult
    private func pushOwnMemberPreference(householdId: UUID, in context: ModelContext) async -> Bool {
        guard let account, let row = memberPreference(for: account.id), row.hasPendingUpload else { return true }
        let api = BoardSyncClient(client: lifecycleAPI().client)
        do {
            let saved = try await api.saveMemberPreference(householdId: householdId, row: row)
            replaceMemberPreference(saved.preference)
            persist(in: context)
            statusMessage = Self.savedPreferenceCopy(isOwner: isHouseholdOwner)
            return true
        } catch let conflict as MemberPreferenceConflict {
            if let server = conflict.server {
                replaceMemberPreference(server.preference)
            } else {
                await refreshMemberPreferences(householdId: householdId, in: context, pushPending: false)
            }
            persist(in: context)
            statusMessage = "Tercihlerin başka bir cihazda değişmiş. Sunucudaki hali gösteriliyor."
            return false
        } catch BoardSyncFailure.rejected(let code) {
            await refreshMemberPreferences(householdId: householdId, in: context, pushPending: false)
            statusMessage = code == "not_found"
                ? "Sunucu ev tercihlerini henüz desteklemiyor."
                : "Tercihlerin sunucuda kabul edilmedi."
            return false
        } catch {
            statusMessage = "Tercihlerin bu telefonda duruyor. Bağlantı gelince gönderilecek."
            return false
        }
    }

    private func replaceMemberPreference(_ row: HouseholdMemberPreference) {
        var rows = snapshot.memberPreferences ?? []
        rows.removeAll { $0.userId.caseInsensitiveCompare(row.userId) == .orderedSame }
        rows.append(row)
        snapshot.memberPreferences = rows
    }

    /// Server rows replace the cache. An unsent own edit on the same base is kept and sent again.
    private func refreshMemberPreferences(householdId: UUID, in context: ModelContext, pushPending: Bool = true) async {
        let api = BoardSyncClient(client: lifecycleAPI().client)
        guard let page = try? await api.memberPreferences(householdId: householdId) else { return }
        snapshot.memberPreferences = MemberPreferenceSync.adopt(server: page.members, local: snapshot.memberPreferences, selfId: account?.id)
        persist(in: context)
        if pushPending, let id = account?.id, memberPreference(for: id)?.hasPendingUpload == true {
            await pushOwnMemberPreference(householdId: householdId, in: context)
        }
    }

    /// Ranks a shared week without publishing it or writing the local plan.
    func previewSharedWeek(wizard: WeekWizardOptions, in context: ModelContext, now: Date = .now) -> WeekDraft? {
        guard let account else {
            statusMessage = signedInRequired
            return nil
        }
        guard snapshot.hasHousehold else { return nil }
        guard HouseholdPermissions.canBuildSharedWeek(snapshot, userId: account.id) else {
            statusMessage = HouseholdPermissions.ownerOnlyBuild
            return nil
        }
        do {
            guard let bundle = try sharedPlanningBundle(in: context, wizard: wizard, now: now) else { return nil }
            let slots = sharedSlots(bundle: bundle, wizard: wizard, now: now)
            let explanation: String
            if slots.isEmpty {
                explanation = PlanExplanationBuilder.emptyPool
            } else if slots.filter({ !$0.isLocked }).count < bundle.openOffsets.count {
                explanation = PlanExplanationBuilder.shortPool(filled: slots.count, requested: bundle.requestedOffsets.count)
            } else {
                explanation = ""
            }
            return WeekDraft(slots: slots, explanation: explanation)
        } catch {
            statusMessage = error.localizedDescription
            return nil
        }
    }

    /// Next shared recipe for one open evening. Other preview slugs stay blocked.
    func swappedSharedPreview(
        _ draft: WeekDraft,
        dayOffset: Int,
        wizard: WeekWizardOptions,
        in context: ModelContext,
        now: Date = .now
    ) -> WeekDraft {
        guard draft.slots.contains(where: { $0.dayOffset == dayOffset && !$0.isLocked }) else { return draft }
        do {
            guard let bundle = try sharedPlanningBundle(in: context, wizard: wizard, now: now) else { return draft }
            var blocked = Set(draft.slots.map(\.slug))
            blocked.formUnion(bundle.vetoes)
            let slugs = HouseholdPlanner.slugs(
                candidates: bundle.candidates,
                evenings: 1,
                dayOffsets: [dayOffset],
                maxCookMinutes: bundle.maxCookMinutes,
                weekdayCap: nil,
                tastes: bundle.tastes,
                memory: bundle.memory,
                vetoSlugs: blocked,
                householdAvoided: bundle.avoided,
                preferredCategories: bundle.preferredCategories,
                preferredProteins: bundle.preferredProteins,
                allowsHard: bundle.difficulty == .openToHard,
                difficulty: bundle.difficulty,
                wizard: wizard,
                pantryStock: wizard.prioritizePantry ? bundle.pantry : [],
                now: now
            )
            guard let slug = slugs.first else { return draft }
            var copy = draft
            copy.slots = WeekWizardDraft.replacing(slots: draft.slots, dayOffset: dayOffset, with: slug)
            return copy
        } catch {
            statusMessage = error.localizedDescription
            return draft
        }
    }

    private struct SharedPlanningBundle {
        var candidates: [PickerCandidate]
        var tastes: [MemberTaste]
        var memory: [HouseholdMemorySignal]
        var vetoes: Set<String>
        var avoided: Set<String>
        var preferredCategories: Set<String>
        var preferredProteins: Set<String>
        var difficulty: DifficultyPreference
        var maxCookMinutes: Int
        var requestedOffsets: [Int]
        var openOffsets: [Int]
        var locked: [SharedMeal]
        var pantry: [PantryPlanningStock]
    }

    private func sharedPlanningBundle(
        in context: ModelContext,
        wizard: WeekWizardOptions,
        now: Date
    ) throws -> SharedPlanningBundle? {
        guard let account else { return nil }
        let recipes = try context.fetch(FetchDescriptor<Recipe>())
        let feedback = try context.fetch(FetchDescriptor<RecipeFeedback>())
        let ratings = FeedbackIndex.latestRatings(in: feedback)
        let memories = (try? MealMemoryService.snapshots(in: context)) ?? [:]
        let tastes = sharedTastes(
            MemberTaste(
                userId: account.id,
                displayName: HouseholdReducer.displayName(account),
                memories: memories,
                dislikedIngredientIds: []
            )
        )
        let rule = SharedWeekRules.planningRule(snapshot: snapshot, evenings: wizard.clampedEvenings)
        let weekStart = WeekCalendar.weekStart(containing: now)
        let sameWeek = snapshot.plan.map { WeekCalendar.isSameDay($0.weekStart, weekStart) } ?? false
        let locked = sameWeek ? (snapshot.plan?.meals.filter { $0.cookedAt != nil } ?? []) : []
        var vetoes = Set((snapshot.plan?.meals ?? []).filter { HouseholdConflict.needsDecision($0.reactions) }.map(\.recipeSlug))
        vetoes.formUnion(locked.map(\.recipeSlug))
        let requestedOffsets = rule.dayOffsets
        let lockedOffsets = Set(locked.map(\.dayOffset))
        return SharedPlanningBundle(
            candidates: HouseholdPlanBridge.candidates(
                recipes: recipes,
                ratings: ratings,
                projections: snapshot.recipeProjections
            ),
            tastes: tastes,
            memory: snapshot.memory,
            vetoes: vetoes,
            avoided: rule.avoided,
            preferredCategories: rule.preferredCategories,
            preferredProteins: rule.preferredProteins,
            difficulty: rule.difficulty,
            maxCookMinutes: rule.maxCookMinutes,
            requestedOffsets: requestedOffsets,
            openOffsets: requestedOffsets.filter { !lockedOffsets.contains($0) },
            locked: locked,
            pantry: sharedPantryStock(in: context)
        )
    }

    private func sharedSlots(bundle: SharedPlanningBundle, wizard: WeekWizardOptions, now: Date) -> [WeekDraftSlot] {
        let slugs = bundle.openOffsets.isEmpty
            ? []
            : HouseholdPlanner.slugs(
                candidates: bundle.candidates,
                evenings: bundle.requestedOffsets.count,
                dayOffsets: bundle.openOffsets,
                maxCookMinutes: bundle.maxCookMinutes,
                weekdayCap: nil,
                tastes: bundle.tastes,
                memory: bundle.memory,
                vetoSlugs: bundle.vetoes,
                householdAvoided: bundle.avoided,
                preferredCategories: bundle.preferredCategories,
                preferredProteins: bundle.preferredProteins,
                allowsHard: bundle.difficulty == .openToHard,
                difficulty: bundle.difficulty,
                wizard: wizard,
                pantryStock: wizard.prioritizePantry ? bundle.pantry : [],
                now: now
            )
        var placeOffsets = bundle.requestedOffsets
        for meal in bundle.locked where !placeOffsets.contains(meal.dayOffset) {
            placeOffsets.append(meal.dayOffset)
        }
        var slugIndex = 0
        var slots: [WeekDraftSlot] = []
        for offset in placeOffsets.sorted() {
            if let kept = bundle.locked.first(where: { $0.dayOffset == offset }) {
                slots.append(WeekDraftSlot(dayOffset: offset, slug: kept.recipeSlug, isLocked: true))
            } else if slugIndex < slugs.count {
                slots.append(WeekDraftSlot(dayOffset: offset, slug: slugs[slugIndex], isLocked: false))
                slugIndex += 1
            }
        }
        return slots
    }

    private func sharedPantryStock(in context: ModelContext) -> [PantryPlanningStock] {
        let householdID = snapshot.household?.id
        let items = (try? context.fetch(FetchDescriptor<PantryItem>())) ?? []
        return items.filter { $0.householdID == householdID && $0.quantity > 0 }.map(\.planningStock)
    }

    func setReaction(_ reaction: MealReactionKind, mealID: UUID, in context: ModelContext) {
        guard let account else { return }
        if isTestMode, HouseholdTestMode.shared.simulatePartnerEdit {
            recordPartnerMealConflict(mealID: mealID, in: context)
            return
        }
        let meal = snapshot.plan?.meals.first { $0.id == mealID }
        let mealRevision = meal?.revision ?? 0
        let reactionBase = meal?.reactions.first { $0.userId == account.id }?.revision ?? 0
        do {
            try HouseholdReducer.setReaction(snapshot: &snapshot, mealId: mealID, user: account, reaction: reaction, now: .now)
            if reaction == .veto {
                Analytics.track(.mealVetoed)
            }
            persist(in: context)
            GroceryListService.discardRebuildCache()
            try? GroceryListService.rebuild(in: context)
            notifyPartners()
            finishSharedEdit(
                entityType: "reaction",
                entityId: mealID.uuidString,
                operationType: "set",
                body: BoardMutationEncoder.reaction(
                    mealId: mealID,
                    reactionBase: reactionBase,
                    mealRevision: mealRevision,
                    reaction: reaction.rawValue
                ),
                in: context
            )
        } catch {
            statusMessage = error.localizedDescription
        }
    }

    func noteReplacement(mealID: UUID, slug: String, in context: ModelContext) {
        guard let account, snapshot.plan?.meals.contains(where: { $0.id == mealID }) == true else { return }
        let recipes = (try? context.fetch(FetchDescriptor<Recipe>())) ?? []
        let title = recipes.first { $0.slug == slug }?.displayName
            ?? snapshot.recipeProjections.first { $0.slug == slug }?.title
            ?? slug
        let owner = snapshot.recipeProjections.first { $0.slug == slug }?.ownerUserId
        if isTestMode, HouseholdTestMode.shared.simulatePartnerEdit {
            recordPartnerMealConflict(mealID: mealID, in: context)
            return
        }
        let mealRevision = snapshot.plan?.meals.first { $0.id == mealID }?.revision ?? 0
        do {
            try HouseholdReducer.replaceMeal(
                snapshot: &snapshot,
                mealId: mealID,
                slug: slug,
                title: title,
                recipeOwnerUserId: owner,
                actor: account,
                now: .now
            )
            persist(in: context)
            notifyPartners()
            finishSharedEdit(
                entityType: "meal",
                entityId: mealID.uuidString,
                operationType: "replace",
                body: BoardMutationEncoder.replace(mealId: mealID, baseRevision: mealRevision, slug: slug, title: title),
                in: context
            )
        } catch {
            statusMessage = error.localizedDescription
        }
    }

    func noteCooked(mealID: UUID, in context: ModelContext) {
        guard let account else { return }
        do {
            let mealRevision = snapshot.plan?.meals.first { $0.id == mealID }?.revision ?? 0
            try HouseholdReducer.markCooked(snapshot: &snapshot, mealId: mealID, actor: account, now: .now, cooked: true)
            if usesHouseholdAPI {
                PantryCookClaimStore.mark(mealID.uuidString, .pending)
            }
            persist(in: context)
            finishSharedEdit(
                entityType: "meal",
                entityId: mealID.uuidString,
                operationType: "cook",
                body: BoardMutationEncoder.cook(mealId: mealID, baseRevision: mealRevision),
                in: context
            )
        } catch {
            statusMessage = nil
        }
    }

    func noteSkipped(mealID: UUID, in context: ModelContext) {
        guard let account, snapshot.plan?.meals.contains(where: { $0.id == mealID }) == true else { return }
        do {
            let mealRevision = snapshot.plan?.meals.first { $0.id == mealID }?.revision ?? 0
            try HouseholdReducer.markSkipped(snapshot: &snapshot, mealId: mealID, actor: account, now: .now)
            persist(in: context)
            finishSharedEdit(
                entityType: "meal",
                entityId: mealID.uuidString,
                operationType: "skip",
                body: BoardMutationEncoder.skip(mealId: mealID, baseRevision: mealRevision),
                in: context
            )
        } catch {
            statusMessage = nil
        }
    }

    func finalize(in context: ModelContext) {
        guard let account else { return }
        do {
            try HouseholdReducer.finalize(snapshot: &snapshot, actor: account, now: .now)
            persist(in: context)
            notifyPartners()
            Analytics.track(.planFinalized)
            statusMessage = "Plan netleşti."
            if let plan = snapshot.plan {
                finishSharedEdit(
                    entityType: "plan",
                    entityId: plan.id.uuidString,
                    operationType: "upsert",
                    body: BoardMutationEncoder.plan(plan, baseRevision: max(0, plan.revision - 1)),
                    in: context
                )
            }
        } catch {
            statusMessage = error.localizedDescription
        }
    }

    /// After a legacy shortfall collapse. Sets the one board row for this bucket and
    /// retires the other pantry-auto keys plus the `manual:<uuid>` checks of deleted rows.
    func noteShortfallCollapse(
        canonicalKey: String,
        quantity: Double,
        unit: String,
        lineSource: String,
        deletedIDs: [UUID],
        in context: ModelContext
    ) {
        guard let account, snapshot.hasHousehold else { return }
        let sync = GroceryShortfallCollapse.boardSync(
            canonicalKey: canonicalKey,
            existingKeys: snapshot.groceryCompletions.map(\.itemKey),
            deletedIDs: deletedIDs
        )
        let previous = snapshot.groceryCompletions.first { $0.itemKey == sync.wireKey }
        let setID = PantryStableUUID.make("grocery-set:shortfall-reconcile:\(canonicalKey)")
        let body = BoardMutationEncoder.grocerySet(
            id: setID,
            itemKey: sync.wireKey,
            quantity: quantity,
            unit: unit,
            lineSource: lineSource,
            baseRevision: previous?.revision ?? 0
        )
        finishSharedEdit(
            entityType: "grocery",
            entityId: setID.uuidString,
            operationType: "add",
            body: body,
            workID: setID,
            in: context
        )
        for key in sync.removeKeys {
            let removeID = PantryStableUUID.make("grocery-remove:\(key)")
            let removal = BoardMutationEncoder.groceryRemove(id: removeID, itemKey: key)
            finishSharedEdit(
                entityType: "grocery",
                entityId: removeID.uuidString,
                operationType: "remove",
                body: removal,
                workID: removeID,
                in: context
            )
        }
        if !sync.removeKeys.isEmpty {
            snapshot.groceryCompletions.removeAll { sync.removeKeys.contains($0.itemKey) }
            persist(in: context)
        }
        _ = account
    }

    /// Sets one replenishment row to an absolute quantity. A second phone that sends
    /// the same amount does not add it again (`mode: set` on the server).
    func notePantryGrocerySet(
        itemKey: String,
        quantity: Double,
        unit: String,
        lineSource: String,
        crossingKey: String,
        in context: ModelContext
    ) {
        guard let account, snapshot.hasHousehold else { return }
        let previous = snapshot.groceryCompletions.first { $0.itemKey == itemKey }
            ?? snapshot.groceryCompletions.first { PantryAutoGrocery.sameStoredRow($0.itemKey, itemKey) }
        let wireKey = previous?.itemKey ?? itemKey
        let id = PantryStableUUID.make("grocery-set:\(crossingKey)")
        let body = BoardMutationEncoder.grocerySet(
            id: id,
            itemKey: wireKey,
            quantity: quantity,
            unit: unit,
            lineSource: lineSource,
            baseRevision: previous?.revision ?? 0
        )
        finishSharedEdit(
            entityType: "grocery",
            entityId: id.uuidString,
            operationType: "add",
            body: body,
            workID: id,
            in: context
        )
        _ = account
    }

    func noteGrocery(id: UUID, in context: ModelContext) {
        guard let account, snapshot.hasHousehold else { return }
        guard let item = try? context.fetch(FetchDescriptor<GroceryItem>()).first(where: { $0.uuid == id }) else { return }
        let canonical = HouseholdGroceryKey.make(
            ingredientId: item.ingredientId,
            unit: item.unit,
            isManual: item.isManual,
            uuid: item.uuid
        )
        let previous = snapshot.groceryCompletions.first { $0.itemKey == canonical }
            ?? snapshot.groceryCompletions.first { HouseholdGroceryKey.samePlanIdentity($0.itemKey, canonical) }
        let key = previous?.itemKey ?? canonical
        do {
            try HouseholdReducer.setGrocery(
                snapshot: &snapshot,
                itemKey: key,
                isChecked: item.isChecked,
                user: account,
                now: .now
            )
            persist(in: context)
            let body: Data
            let operationType: String
            if let previous {
                body = BoardMutationEncoder.groceryCheck(
                    id: item.uuid,
                    itemKey: key,
                    baseRevision: previous.revision,
                    isChecked: item.isChecked
                )
                operationType = "check"
            } else if HouseholdGroceryKey.isServerExtra(key) {
                body = BoardMutationEncoder.grocerySet(
                    id: item.uuid,
                    itemKey: key,
                    quantity: item.quantity ?? 0,
                    unit: item.unit,
                    lineSource: item.sourceRaw,
                    baseRevision: 0
                )
                operationType = "add"
            } else {
                body = BoardMutationEncoder.groceryAdd(
                    id: item.uuid,
                    itemKey: key,
                    quantity: GrocerySyncQuantity.whole(item.quantity),
                    baseRevision: 0
                )
                operationType = "add"
            }
            finishSharedEdit(
                entityType: "grocery",
                entityId: item.uuid.uuidString,
                operationType: operationType,
                body: body,
                in: context
            )
        } catch {
            statusMessage = error.localizedDescription
        }
    }

    func refresh(in context: ModelContext) async {
        guard account != nil else { return }
        if let running = refreshTask {
            await running.value
            return
        }
        let task = Task { @MainActor in
            await self.refreshBody(in: context)
            self.refreshTask = nil
        }
        refreshTask = task
        await task.value
    }

    private func refreshBody(in context: ModelContext) async {
        publishRecipesIfNeeded(in: context)
        if usesHouseholdAPI {
            await refreshFromAPI(in: context)
            return
        }
        if refuseMissingServer() { return }
        syncState = .syncing
        do {
            let transport = activeTransport()
            await transport.registerChangeSubscription()
            if let householdId = snapshot.household?.id, snapshot.role(of: account?.id ?? "") == .owner {
                if let remote = try await transport.pull(householdId: householdId) {
                    snapshot = HouseholdConflictResolver.merge(local: snapshot, server: remote)
                }
            } else if let urlString = snapshot.invites.compactMap(\.shareURL).first, let url = URL(string: urlString) {
                if let remote = try await transport.pullShared(url: url) {
                    snapshot = HouseholdConflictResolver.merge(local: snapshot, server: remote)
                }
            }
            if HouseholdConflictResolver.hasPending(snapshot) {
                snapshot = try await pushThrowing()
            }
            try HouseholdPlanBridge.apply(snapshot: snapshot, in: context)
            persist(in: context)
            markSyncIdle(in: context, serverConfirmed: true)
            notifyPartners()
        } catch HouseholdError.offline {
            syncState = .offline
        } catch let error where SyncCancellation.isCancelled(error) {
            if syncState == .syncing { syncState = .idle }
        } catch {
            syncState = .failed
            statusMessage = error.localizedDescription
        }
    }

    private func consumePendingInvite(in context: ModelContext) async {
        guard let code = pendingInviteCode, account != nil else { return }
        await acceptInvite(code: code, in: context)
    }

    private func publish(invite: HouseholdInvite, in context: ModelContext) async {
        do {
            let transport = activeTransport()
            let url = try await transport.publishInvite(
                invite,
                householdName: snapshot.household?.name ?? "Ev",
                snapshot: snapshot
            )
            if isTestMode, let householdId = snapshot.household?.id, let remote = try await transport.pull(householdId: householdId) {
                snapshot = remote
            }
            if let url {
                HouseholdReducer.attachShareURL(snapshot: &snapshot, inviteId: invite.id, shareURL: url.absoluteString)
                persist(in: context)
            }
            syncState = .idle
        } catch HouseholdError.offline {
            syncState = .offline
            statusMessage = isTestMode
                ? "Davet kodu bu telefonda hazır."
                : "Davet kodu bu telefonda hazır. iCloud açılınca bağlantı da paylaşılır."
        } catch {
            syncState = .failed
            statusMessage = error.localizedDescription
        }
    }

    private func push(in context: ModelContext) async {
        if refuseMissingServer() { return }
        do {
            snapshot = try await pushThrowing()
            persist(in: context)
            markSyncIdle(in: context, serverConfirmed: true)
        } catch HouseholdError.offline {
            syncState = .offline
        } catch {
            syncState = .failed
        }
    }

    private func pushThrowing() async throws -> HouseholdSnapshot {
        let repository = HouseholdRepository(transport: activeTransport())
        do {
            return try await repository.push(snapshot)
        } catch let conflict as HouseholdServerConflict {
            snapshot = HouseholdConflictResolver.merge(local: snapshot, server: conflict.server)
            let pushed = try await repository.push(snapshot)
            if !isTestMode {
                statusMessage = "Sunucudaki plan uygulandı."
            }
            return pushed
        }
    }

    private func publishRecipesIfNeeded(in context: ModelContext) {
        guard let account, snapshot.hasHousehold else { return }
        let recipes = (try? context.fetch(FetchDescriptor<Recipe>())) ?? []
        publishPersonalRecipes(recipes, ownerId: account.id)
        let memories = (try? MealMemoryService.snapshots(in: context)) ?? [:]
        let prefs = try? UserPrefsStore.existing(in: context)
        HouseholdReducer.publishTaste(
            snapshot: &snapshot,
            projection: MemberTasteProjectionBuilder.make(
                userId: account.id,
                displayName: HouseholdReducer.displayName(account),
                memories: memories,
                dislikedIngredientIds: Set(prefs?.dislikedIngredientIds ?? []),
                now: .now
            )
        )
    }

    private func publishPersonalRecipes(_ recipes: [Recipe], ownerId: String) {
        HouseholdReducer.publishRecipes(
            snapshot: &snapshot,
            projections: HouseholdPlanBridge.projections(from: recipes, ownerId: ownerId),
            ownerId: ownerId
        )
    }

    func simulatePartnerJoin(in context: ModelContext) async {
        guard isTestMode, account != nil else {
            statusMessage = "Önce test olarak gir."
            return
        }
        guard snapshot.role(of: account?.id ?? "") == .owner else {
            statusMessage = HouseholdError.notOwner.errorDescription
            return
        }
        guard let invite = snapshot.invites.last(where: { $0.status == .pending && $0.expiresAt > .now }) else {
            statusMessage = "Önce bir davet kodu oluştur."
            return
        }
        let partner = HouseholdTestPartner.user()
        syncState = .syncing
        await testSyncChain?.value
        do {
            let transport = activeTransport()
            if HouseholdConflictResolver.hasPending(snapshot) {
                snapshot = try await transport.push(snapshot)
            }
            let lookup = try await ensureLookup(for: invite, transport: transport)
            if lookup.status == HouseholdInviteStatus.revoked.rawValue { throw HouseholdError.inviteRevoked }
            if lookup.expiresAt <= .now { throw HouseholdError.inviteExpired }
            guard let url = lookup.shareURL else { throw HouseholdError.inviteNotFound }
            try await transport.acceptShare(url: url)
            guard var remote = try await transport.pullShared(url: url) else { throw HouseholdError.inviteNotFound }
            try HouseholdReducer.acceptInvite(snapshot: &remote, user: partner, code: invite.inviteCode, now: .now)
            HouseholdReducer.publishTaste(snapshot: &remote, projection: HouseholdTestPartner.taste(now: .now))
            remote = try await transport.push(remote)
            snapshot = HouseholdConflictResolver.merge(local: snapshot, server: remote)
            persist(in: context)
            try? HouseholdPlanBridge.apply(snapshot: snapshot, in: context)
            statusMessage = "Test Partner katıldı."
            syncState = .idle
            notifyPartners()
        } catch {
            syncState = .failed
            statusMessage = error.localizedDescription
        }
    }

    func partnerSetReaction(_ reaction: MealReactionKind, mealID: UUID, in context: ModelContext) async {
        await performAsPartner(in: context) { remote, partner in
            try HouseholdReducer.setReaction(
                snapshot: &remote,
                mealId: mealID,
                user: partner,
                reaction: reaction,
                now: .now
            )
        }
    }

    func partnerSuggestReplacement(mealID: UUID, in context: ModelContext) async {
        guard let choice = replacementChoice(mealID: mealID, in: context) else {
            statusMessage = HouseholdError.noAlternative.errorDescription
            return
        }
        await performAsPartner(in: context) { remote, partner in
            try HouseholdReducer.replaceMeal(
                snapshot: &remote,
                mealId: mealID,
                slug: choice.slug,
                title: choice.title,
                recipeOwnerUserId: choice.owner,
                actor: partner,
                now: .now
            )
        }
    }

    func partnerCheckNextGrocery(in context: ModelContext) async {
        let items = (try? context.fetch(FetchDescriptor<GroceryItem>())) ?? []
        guard let item = items.first(where: { !$0.isChecked }) ?? items.first else {
            statusMessage = "Market listesinde satır yok."
            return
        }
        let key = HouseholdGroceryKey.make(
            ingredientId: item.ingredientId,
            unit: item.unit,
            isManual: item.isManual,
            uuid: item.uuid
        )
        let checked = !item.isChecked
        await performAsPartner(in: context) { remote, partner in
            try HouseholdReducer.setGrocery(
                snapshot: &remote,
                itemKey: key,
                isChecked: checked,
                user: partner,
                now: .now
            )
        }
        if statusMessage == nil || syncState == .idle {
            statusMessage = checked ? "Test Partner bir malzemeyi işaretledi." : "Test Partner işareti kaldırdı."
        }
    }

    private func performAsPartner(
        in context: ModelContext,
        mutate: (inout HouseholdSnapshot, HouseholdUser) throws -> Void
    ) async {
        guard isTestMode, snapshot.hasHousehold else { return }
        let partner = HouseholdTestPartner.user()
        guard snapshot.member(partner.id) != nil else {
            statusMessage = "Önce Test Partner katılsın."
            return
        }
        await testSyncChain?.value
        do {
            let transport = activeTransport()
            if HouseholdConflictResolver.hasPending(snapshot) {
                snapshot = try await transport.push(snapshot)
            }
            guard let householdId = snapshot.household?.id else { return }
            guard var remote = try await transport.pull(householdId: householdId) else {
                throw HouseholdError.offline
            }
            try mutate(&remote, partner)
            remote = try await transport.push(remote)
            snapshot = HouseholdConflictResolver.merge(local: snapshot, server: remote)
            persist(in: context)
            try? HouseholdPlanBridge.apply(snapshot: snapshot, in: context)
            try? HouseholdPlanBridge.applyGrocery(snapshot, in: context)
            notifyPartners()
            syncState = .idle
        } catch {
            syncState = .failed
            statusMessage = error.localizedDescription
        }
    }

    private func ensureLookup(
        for invite: HouseholdInvite,
        transport: any HouseholdSyncTransport
    ) async throws -> HouseholdInviteLookup {
        do {
            return try await transport.lookup(code: invite.inviteCode)
        } catch HouseholdError.inviteNotFound {
            if let url = try await transport.publishInvite(
                invite,
                householdName: snapshot.household?.name ?? "Ev",
                snapshot: snapshot
            ) {
                HouseholdReducer.attachShareURL(snapshot: &snapshot, inviteId: invite.id, shareURL: url.absoluteString)
            }
            return try await transport.lookup(code: invite.inviteCode)
        }
    }

    private struct PartnerReplacementChoice {
        var slug: String
        var title: String
        var owner: String?
    }

    private func replacementChoice(mealID: UUID, in context: ModelContext) -> PartnerReplacementChoice? {
        guard let meal = snapshot.plan?.meals.first(where: { $0.id == mealID }) else { return nil }
        let recipes = (try? context.fetch(FetchDescriptor<Recipe>())) ?? []
        let feedback = (try? context.fetch(FetchDescriptor<RecipeFeedback>())) ?? []
        let ratings = FeedbackIndex.latestRatings(in: feedback)
        let candidates = HouseholdPlanBridge.candidates(
            recipes: recipes,
            ratings: ratings,
            projections: snapshot.recipeProjections
        )
        guard let current = candidates.first(where: { $0.slug == meal.recipeSlug }) else {
            return fallbackReplacement(meal: meal, recipes: recipes)
        }
        let tastes = snapshot.tasteProjections.map(MemberTasteProjectionBuilder.taste(from:))
        let vetoes = Set((snapshot.plan?.meals ?? []).filter { HouseholdConflict.needsDecision($0.reactions) }.map(\.recipeSlug))
        let intents: [HouseholdReplacementIntent] = [.bothWillLike, .different, .surprise]
        var picked: HouseholdReplacementChoice?
        for intent in intents {
            let choices = HouseholdReplacement.choices(
                catalog: candidates,
                current: current,
                tastes: tastes,
                memory: snapshot.memory,
                vetoSlugs: vetoes,
                householdAvoided: Set(snapshot.preference?.avoidedIngredients ?? []),
                maxCookMinutes: 90,
                intent: intent,
                currentUserId: HouseholdTestPartner.userID
            )
            if let first = choices.first {
                picked = first
                break
            }
        }
        guard let picked else { return fallbackReplacement(meal: meal, recipes: recipes) }
        return titled(slug: picked.slug, recipes: recipes)
    }

    private func fallbackReplacement(meal: SharedMeal, recipes: [Recipe]) -> PartnerReplacementChoice? {
        let blocked = Set((snapshot.plan?.meals ?? []).map(\.recipeSlug))
        guard let recipe = recipes.first(where: { recipe in
            recipe.collectionState == .readyToCook && !blocked.contains(recipe.slug) && recipe.slug != meal.recipeSlug
        }) else { return nil }
        return PartnerReplacementChoice(slug: recipe.slug, title: recipe.displayName, owner: nil)
    }

    private func titled(slug: String, recipes: [Recipe]) -> PartnerReplacementChoice {
        let title = recipes.first { $0.slug == slug }?.displayName
            ?? snapshot.recipeProjections.first { $0.slug == slug }?.title
            ?? slug
        let owner = snapshot.recipeProjections.first { $0.slug == slug }?.ownerUserId
        return PartnerReplacementChoice(slug: slug, title: title, owner: owner)
    }

    func setSimulateOffline(_ offline: Bool, in context: ModelContext) {
        guard isTestMode else { return }
        HouseholdTestMode.shared.simulateOffline = offline
        FakeHouseholdBackend.shared.setOffline(offline)
        if offline {
            syncState = .offline
            return
        }
        Task { await self.drainPending(in: context) }
    }

    func drainPending(in context: ModelContext) async {
        if let running = drainTask {
            drainRequested = true
            await running.value
            return
        }
        let task = Task { @MainActor in
            repeat {
                self.drainRequested = false
                await self.drainOnce(in: context)
            } while self.drainRequested
            self.drainTask = nil
        }
        drainTask = task
        await task.value
    }

    private func drainOnce(in context: ModelContext) async {
        let simulatedOffline = isTestMode && HouseholdTestMode.shared.simulateOffline
        if simulatedOffline || (usesHouseholdAPI && !SyncEngine.shared.online) {
            syncState = .offline
            return
        }
        let now = Date()
        let queued = PendingOperationStore.items(in: context)
        if isTestMode {
            await drainTestBoard(queued, now: now, in: context)
            return
        }
        let personal = queued.filter { PersonalRecipeSync.isPersonal($0) }
        let board = queued.filter { !PersonalRecipeSync.isPersonal($0) && !PantrySync.isPantry($0) }
        let drainedPersonal = await PersonalRecipeSync.send(personal)
        var pantryConflicted = false
        if usesHouseholdAPI { pantryConflicted = await PantryOutbox.flush(in: context) }
        func storeBoard(_ items: [SyncWorkItem]) {
            storeDrained(items + drainedPersonal, snapshot: board + personal, in: context)
        }
        func notePantryConflict() {
            guard pantryConflicted else { return }
            if let current = statusMessage, !current.isEmpty, current != PantryCopy.conflict {
                statusMessage = "\(current) \(PantryCopy.conflict)"
            } else {
                statusMessage = PantryCopy.conflict
            }
            syncState = .failed
        }
        guard usesHouseholdAPI, let householdId = snapshot.household?.id, boardGate.allows(now: now) else {
            if drainedPersonal != personal {
                storeBoard(board)
            }
            notePantryConflict()
            return
        }
        var halt: Error?
        var discarded = 0
        var planRefused = false
        var updated = board
        if board.contains(where: { SyncQueueMachine.isReady($0, now: now) }) {
            syncState = .syncing
            let api = BoardSyncClient(client: lifecycleAPI().client)
            let jitter = Double.random(in: 0...1)
            updated = await SyncDrainer.drain(items: board, online: true, now: now, jitterUnit: jitter) { item in
                do {
                    let result = try await api.mutate(householdId: householdId, idempotencyKey: item.idempotencyKey, body: item.payload)
                    if let plan = result.plan {
                        HouseholdBoardMerge.acknowledge(plan, to: &self.snapshot)
                        self.persist(in: context)
                    }
                    if let meal = result.meal {
                        BoardReactionSync.apply(meal, to: &self.snapshot)
                        self.persist(in: context)
                    }
                    if item.operationType == "cook" {
                        PantryCookClaimStore.mark(item.entityId, .accepted)
                        if let mealUUID = UUID(uuidString: item.entityId) {
                            PantryStockSideEffects.flushHeldCook(mealId: mealUUID, in: context)
                        }
                    }
                    return .applied
                } catch BoardSyncFailure.conflict(let meal) {
                    if item.entityType == "plan" { planRefused = true }
                    if let meal {
                        BoardReactionSync.apply(meal, to: &self.snapshot)
                        self.persist(in: context)
                    }
                    if item.operationType == "cook" {
                        PantryCookClaimStore.mark(item.entityId, .rejected)
                        PantryCookClaimStore.dropHeld(item.entityId)
                    }
                    return .conflict
                } catch BoardSyncFailure.rejected(_) {
                    discarded += 1
                    if item.entityType == "plan" { planRefused = true }
                    if item.operationType == "cook" {
                        PantryCookClaimStore.mark(item.entityId, .rejected)
                        PantryCookClaimStore.dropHeld(item.entityId)
                    }
                    return .discard
                } catch let failure as BoardSyncFailure where failure.isTemporary {
                    halt = failure
                    return .deferred
                } catch BoardSyncFailure.cancelled {
                    return .deferred
                } catch HouseholdError.cancelled {
                    return .deferred
                } catch HouseholdError.sessionExpired {
                    halt = HouseholdError.sessionExpired
                    return .deferred
                } catch {
                    return .retry
                }
            }
            storeBoard(updated)
        } else if drainedPersonal != personal {
            storeBoard(board)
        }
        if let halt {
            settleSyncFailure(halt, in: context)
            notePantryConflict()
            return
        }
        let pull = await pullBoardChanges(householdId: householdId, in: context)
        if case .failed(let error) = pull {
            settleSyncFailure(error, in: context)
            notePantryConflict()
            return
        }
        if PendingOperationStore.items(in: context).contains(where: { SyncOutbox.isBoard($0) && $0.isSettledByServer }) {
            do {
                try await reloadBoard(householdId: householdId, in: context)
            } catch {
                settleSyncFailure(error, in: context)
                notePantryConflict()
                return
            }
        }
        boardGate.reset()
        let previous = Dictionary(queued.map { ($0.id, $0.status) }, uniquingKeysWith: { first, _ in first })
        var conflicted = updated.contains { item in
            item.status == .requiresResolution && previous[item.id] != .requiresResolution
        }
        if case .conflicted = pull { conflicted = true }
        let newlyFailed = updated.contains { item in
            item.status == .failed && previous[item.id] != .failed
        }
        if planRefused {
            statusMessage = BoardSyncCopy.planKeptOnServer
        } else if discarded > 0 {
            statusMessage = BoardSyncCopy.discarded(discarded)
        } else if conflicted {
            statusMessage = SharedConflictNotice.mealUpdated
        } else {
            clearTransientSyncMessage()
        }
        if newlyFailed {
            refreshPendingOutboxCount(in: context)
            syncState = .failed
            statusMessage = BoardSyncCopy.failed
        } else {
            markSyncIdle(in: context, serverConfirmed: true)
        }
        if let wait = SyncOutbox.nextRetryDelay(PendingOperationStore.items(in: context), now: Date()) {
            scheduleRedrain(after: wait, in: context)
        }
        notePantryConflict()
    }

    /// Test mode pushes the whole snapshot to the fake backend. Queued rows only mark what is waiting.
    private func drainTestBoard(_ queued: [SyncWorkItem], now: Date, in context: ModelContext) async {
        let rest = queued.filter { !PantrySync.isPantry($0) }
        let ready = rest.contains { SyncQueueMachine.isReady($0, now: now) }
        guard ready else { return }
        syncState = .syncing
        do {
            _ = try await pushThrowing()
            let updated = await SyncDrainer.drain(items: rest, online: true, now: now.addingTimeInterval(120)) { _ in
                .applied
            }
            storeDrained(updated, snapshot: rest, in: context)
            markSyncIdle(in: context, serverConfirmed: true)
        } catch HouseholdError.offline {
            syncState = .offline
        } catch is HouseholdServerConflict {
            let updated = rest.map { item -> SyncWorkItem in
                if item.status == .pending || item.status == .syncing {
                    return SyncQueueMachine.markConflict(item)
                }
                return item
            }
            storeDrained(updated, snapshot: rest, in: context)
            statusMessage = SharedConflictNotice.mealUpdated
            syncState = .failed
        } catch {
            syncState = .failed
            statusMessage = error.localizedDescription
        }
    }

    /// Stores what a drain produced without dropping rows queued while it waited on the network.
    private func storeDrained(_ items: [SyncWorkItem], snapshot drainedFrom: [SyncWorkItem], in context: ModelContext) {
        let stored = PendingOperationStore.items(in: context).filter { !PantrySync.isPantry($0) }
        let merged = SyncOutbox.merging(items, snapshot: drainedFrom, stored: stored)
        PendingOperationStore.replace(merged, keeping: PantrySync.entityType, in: context)
    }

    private enum BoardPullResult {
        case current
        case conflicted
        case failed(Error)
    }

    /// Pulls the household delta and keeps a pending meal edit when the server revision moved.
    private func pullBoardChanges(householdId: UUID, in context: ModelContext) async -> BoardPullResult {
        let api = BoardSyncClient(client: lifecycleAPI().client)
        let page: BoardChangePage
        do {
            page = try await api.changes(
                householdId: householdId,
                cursor: BoardSyncCursor.load(householdId: householdId)
            )
        } catch {
            return .failed(error)
        }
        let pending = PendingOperationStore.items(in: context).filter(SyncOutbox.isBoard)
        var revisions: [String: Int] = [:]
        let edits = pending.map {
            PendingBoardEdit(entityType: $0.entityType, entityId: $0.entityId, baseRevision: BoardDeltaMerge.mealRevision(in: $0.payload), status: $0.status.rawValue)
        }
        let planBefore = snapshot.plan
        var appliedMeal = false
        for change in page.changes {
            if change.entityType == "meal" || change.entityType == "reaction" {
                revisions[change.entityId.lowercased()] = change.revision
            }
            if let plan = change.plan {
                HouseholdBoardMerge.apply(plans: [plan], activity: [], to: &snapshot, pending: edits, now: .now)
                appliedMeal = true
            }
            if let meal = change.meal {
                BoardReactionSync.apply(meal, to: &snapshot, pending: edits)
                appliedMeal = true
            }
        }
        if page.changes.contains(where: { SyncOutbox.boardEntityTypes.contains($0.entityType) }) {
            let board: BoardPage
            do {
                board = try await api.board(householdId: householdId)
            } catch {
                if appliedMeal || snapshot.plan != planBefore {
                    if snapshot.plan != planBefore { try? HouseholdPlanBridge.apply(snapshot: snapshot, in: context) }
                    persist(in: context)
                }
                return .failed(error)
            }
            applyBoardPage(board, pending: edits, planBefore: planBefore, in: context)
            persist(in: context)
        } else if appliedMeal || snapshot.plan != planBefore {
            if snapshot.plan != planBefore { try? HouseholdPlanBridge.apply(snapshot: snapshot, in: context) }
            persist(in: context)
        }
        BoardSyncCursor.save(page.cursor, householdId: householdId)
        let overridden = Set(BoardDeltaMerge.overriddenMealIDs(pending: pending, remoteRevisions: revisions))
        guard !overridden.isEmpty else { return .current }
        let resolved = PendingOperationStore.items(in: context).map { item -> SyncWorkItem in
            guard SyncOutbox.isBoard(item), overridden.contains(item.entityId) else { return item }
            guard item.status == .pending || item.status == .syncing else { return item }
            return SyncQueueMachine.markConflict(item)
        }
        PendingOperationStore.replace(resolved, in: context)
        return .conflicted
    }

    /// Full board pull after a conflict or a refused edit. The server rows win, then the settled rows are dropped.
    private func reloadBoard(householdId: UUID, in context: ModelContext) async throws {
        let page = try await BoardSyncClient(client: lifecycleAPI().client).board(householdId: householdId)
        applyBoardPage(page, pending: boardEdits(in: context), planBefore: snapshot.plan, in: context)
        persist(in: context)
        resolveSettledEdits(in: context)
    }

    private func resolveSettledEdits(in context: ModelContext) {
        let stored = PendingOperationStore.items(in: context)
        let kept = SyncOutbox.resolvingSettled(stored)
        guard kept.count != stored.count else { return }
        PendingOperationStore.replace(kept, in: context)
        refreshPendingOutboxCount(in: context)
    }

    /// Failed edits are still the user's changes. Foreground, reconnect, and manual retry send them again.
    func resetFailedEdits(in context: ModelContext) {
        let stored = PendingOperationStore.items(in: context)
        let reset = stored.map { PantrySync.isPantry($0) ? $0 : SyncQueueMachine.resetFailed($0) }
        guard reset != stored else { return }
        PendingOperationStore.replace(reset, in: context)
        refreshPendingOutboxCount(in: context)
    }

    private func clearTransientSyncMessage() {
        guard let message = statusMessage, Self.isTransientSyncMessage(message) else { return }
        statusMessage = nil
    }

    private static func isTransientSyncMessage(_ message: String) -> Bool {
        message == BoardSyncCopy.failed
            || message == BoardSyncCopy.unreadable
            || message == HouseholdError.serverBusy.errorDescription
            || message == HouseholdError.serverUnreachable.errorDescription
            || message == HouseholdError.sessionExpired.errorDescription
            || message.hasPrefix("Sunucuya ulaşılamıyor")
    }

    /// Picks the state a failed server call leaves behind, and when to try again.
    private func settleSyncFailure(_ error: Error, in context: ModelContext) {
        if SyncCancellation.isCancelled(error) {
            if syncState == .syncing { syncState = .idle }
            return
        }
        refreshPendingOutboxCount(in: context)
        if let failure = error as? BoardSyncFailure {
            switch failure {
            case .cancelled:
                if syncState == .syncing { syncState = .idle }
                return
            case .offline:
                syncState = HouseholdSyncState.transportFailure(pathSatisfied: SyncEngine.shared.online, remoteAPI: usesHouseholdAPI)
                if syncState == .unreachable { noteUnreachable(in: context) }
            case .unreachable:
                syncState = .unreachable
                noteUnreachable(in: context)
            case .throttled(let wait):
                syncState = .failed
                statusMessage = HouseholdError.serverBusy.errorDescription
                postponeBoard(retryAfter: wait, in: context)
            case .conflict, .retry, .rejected:
                syncState = .failed
                statusMessage = BoardSyncCopy.unreadable
                postponeBoard(retryAfter: nil, in: context)
            }
            return
        }
        guard let household = error as? HouseholdError else {
            syncState = .failed
            statusMessage = BoardSyncCopy.unreadable
            postponeBoard(retryAfter: nil, in: context)
            return
        }
        switch household {
        case .cancelled:
            if syncState == .syncing { syncState = .idle }
            return
        case .sessionExpired:
            if !noteSessionExpired() {
                syncState = .failed
                statusMessage = household.errorDescription
            }
        case .offline:
            syncState = HouseholdSyncState.transportFailure(pathSatisfied: SyncEngine.shared.online, remoteAPI: usesHouseholdAPI)
            if syncState == .unreachable { noteUnreachable(in: context) }
        case .serverUnreachable:
            syncState = .unreachable
            noteUnreachable(in: context)
        case .serverBusy:
            syncState = .failed
            statusMessage = household.errorDescription
            postponeBoard(retryAfter: nil, in: context)
        default:
            syncState = .failed
            statusMessage = household.errorDescription
        }
    }

    private func noteUnreachable(in context: ModelContext) {
        statusMessage = unreachableMessage
        postponeBoard(retryAfter: nil, in: context)
        recoverServerAddress(in: context)
    }

    private func postponeBoard(retryAfter: TimeInterval?, in context: ModelContext) {
        let wait = boardGate.postpone(now: Date(), retryAfter: retryAfter, jitterUnit: Double.random(in: 0...1))
        scheduleRedrain(after: wait, in: context)
    }

    private func scheduleRedrain(after delay: TimeInterval, in context: ModelContext) {
        redrainTask?.cancel()
        redrainTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(max(1, delay)))
            guard let self, !Task.isCancelled else { return }
            self.redrainTask = nil
            await self.drainPending(in: context)
        }
    }

    /// A dead manual or cached address after a tunnel restart. Re-read the gist now and step off a manual
    /// address the gist no longer agrees with. At most once a minute.
    private func recoverServerAddress(in context: ModelContext) {
        let now = Date()
        if let last = lastAddressRecovery, now.timeIntervalSince(last) < APIBaseURLResolver.recoveryInterval { return }
        lastAddressRecovery = now
        let before = MealRoutineConfig.apiBaseURL
        Task { @MainActor in
            await RemoteAPIConfigRefresher.refresh(force: true)
            MealRoutineConfig.suspendStaleManualAddress()
            guard MealRoutineConfig.apiBaseURL != before else { return }
            await self.syncNow(in: context)
        }
    }

    private var queuesSharedEdits: Bool {
        usesHouseholdAPI || (isTestMode && HouseholdTestMode.shared.simulateOffline)
    }

    private func finishSharedEdit(
        entityType: String,
        entityId: String,
        operationType: String,
        body: Data,
        workID: UUID = UUID(),
        in context: ModelContext
    ) {
        guard queuesSharedEdits else {
            enqueueTestSync { await self.push(in: context) }
            return
        }
        let item = SyncWorkItem(
            id: workID,
            entityType: entityType,
            entityId: entityId,
            operationType: operationType,
            payload: body,
            createdAt: .now,
            retryCount: 0,
            status: .pending
        )
        PendingOperationStore.upsert(item, in: context)
        refreshPendingOutboxCount(in: context)
        if isTestMode && HouseholdTestMode.shared.simulateOffline {
            syncState = .offline
            return
        }
        Task { await self.drainPending(in: context) }
    }

    private func recordPartnerMealConflict(mealID: UUID, in context: ModelContext) {
        guard var plan = snapshot.plan, let index = plan.meals.firstIndex(where: { $0.id == mealID }) else { return }
        plan.meals[index].revision += 1
        plan.meals[index].baseRevision = plan.meals[index].revision
        snapshot.plan = plan
        let payload = BoardMutationEncoder.replace(
            mealId: mealID,
            baseRevision: plan.meals[index].revision - 1,
            slug: plan.meals[index].recipeSlug,
            title: plan.meals[index].title
        )
        let item = SyncWorkItem(
            id: UUID(),
            entityType: "meal",
            entityId: mealID.uuidString,
            operationType: "replace",
            payload: payload,
            createdAt: .now,
            retryCount: 0,
            status: .requiresResolution
        )
        PendingOperationStore.upsert(item, in: context)
        persist(in: context)
        statusMessage = SharedConflictNotice.mealUpdated
        syncState = .failed
    }

    private var usesHouseholdAPI: Bool {
        !isTestMode && MealRoutineConfig.apiBaseURL != nil
    }

    /// Test mode keeps the in-memory board. Everyone else needs an API address.
    private func refuseMissingServer() -> Bool {
        guard !isTestMode, MealRoutineConfig.apiBaseURL == nil else { return false }
        statusMessage = APIBaseURLResolver.missingServerMessage
        syncState = .offline
        return true
    }

    private func lifecycleAPI() -> HouseholdLifecycleAPI {
        let base = MealRoutineConfig.apiBaseURL ?? URL(string: "http://127.0.0.1:8080")!
        return HouseholdLifecycleAPI(
            client: APIClient(
                baseURL: base,
                tokens: AuthServices.sharedTokens,
                refreshGate: AuthServices.refreshGate,
                expiry: AuthServices.expiry
            )
        )
    }

    private func performRemote(
        in context: ModelContext,
        success: String,
        event: AnalyticsEvent? = nil,
        work: () async throws -> HouseholdRemoteState
    ) async {
        let previous = syncState
        syncState = .syncing
        do {
            let state = try await work()
            snapshot = HouseholdRemoteMerge.apply(state, to: snapshot, now: .now)
            let wires = try? await groceryWires(in: context)
            try? HouseholdPlanBridge.apply(snapshot: snapshot, wires: wires ?? [], in: context)
            persist(in: context)
            statusMessage = success
            markSyncIdle(in: context, serverConfirmed: wires != nil)
            if let event {
                Analytics.track(event)
                if event == .householdJoined {
                    Analytics.track(.inviteAccepted)
                }
            }
            if previous == .failed {
                Analytics.track(.syncRecovered)
            }
        } catch let error as HouseholdError {
            if error == .cancelled {
                if syncState == .syncing { syncState = .idle }
                return
            }
            syncState = lifecycleState(after: error)
            if error != .offline {
                Analytics.track(.syncFailed)
            }
            statusMessage = error == .offline && syncState == .unreachable
                ? unreachableMessage
                : error.errorDescription
        } catch {
            syncState = .failed
            Analytics.track(.syncFailed)
            statusMessage = error.localizedDescription
        }
    }

    /// A household action that failed. Connection problems keep their own state; anything else the server said is an error.
    private func lifecycleState(after error: HouseholdError) -> HouseholdSyncState {
        switch error {
        case .cancelled:
            return .idle
        case .offline:
            return HouseholdSyncState.transportFailure(pathSatisfied: SyncEngine.shared.online, remoteAPI: usesHouseholdAPI)
        case .serverUnreachable:
            return .unreachable
        case .sessionExpired:
            return snapshot.hasHousehold && account != nil ? .sessionExpired : .failed
        default:
            return .failed
        }
    }

    private var unreachableMessage: String {
        let host = MealRoutineConfig.apiBaseURL?.host() ?? APIBaseURLResolver.missingServerMessage
        return "Sunucuya ulaşılamıyor (\(host)). Değişiklik bu telefonda duruyor."
    }

    private func createRemote(name: String, in context: ModelContext) async {
        await performRemote(in: context, success: HouseholdWeekCopy.householdCreated, event: .householdCreated) {
            try await self.lifecycleAPI().create(name: name)
        }
        if snapshot.hasHousehold { offerPantryTransferIfNeeded(in: context) }
    }

    func offerPantryTransferIfNeeded(in context: ModelContext) {
        guard let householdId = snapshot.household?.id else {
            offersPantryTransfer = false
            return
        }
        let personal = ((try? context.fetch(FetchDescriptor<PantryItem>())) ?? []).filter { $0.householdID == nil }.count
        let resolved = UserDefaults.standard.string(forKey: PantryTransferPolicy.resolvedKey)
        offersPantryTransfer = PantryTransferPolicy.shouldOffer(
            personalCount: personal,
            householdId: householdId,
            resolvedHouseholdId: resolved,
            testMode: isTestMode
        )
    }

    func resolvePantryTransfer() {
        if let householdId = snapshot.household?.id {
            UserDefaults.standard.set(householdId.uuidString, forKey: PantryTransferPolicy.resolvedKey)
        }
        offersPantryTransfer = false
    }

    private func renameRemote(name: String, in context: ModelContext) async {
        guard let householdId = snapshot.household?.id else { return }
        await performRemote(in: context, success: "Ev halkının adı güncellendi.") {
            try await self.lifecycleAPI().rename(householdId: householdId, name: name)
        }
    }

    /// Returns false when the change was rejected locally. A server save returns true and reports failure on `syncState`.
    @discardableResult
    func setMemberLimit(_ limit: Int, in context: ModelContext) -> Bool {
        guard let account else {
            statusMessage = signedInRequired
            return false
        }
        if usesHouseholdAPI {
            Task { await self.setMemberLimitRemote(limit, in: context) }
            return true
        }
        if refuseMissingServer() { return false }
        do {
            try HouseholdReducer.setMemberLimit(snapshot: &snapshot, userId: account.id, limit: limit, now: .now)
            statusMessage = "Üye sınırı \(snapshot.effectiveMemberLimit) kişi."
            persist(in: context)
            return true
        } catch {
            statusMessage = error.localizedDescription
            return false
        }
    }

    private func setMemberLimitRemote(_ limit: Int, in context: ModelContext) async {
        guard let householdId = snapshot.household?.id else { return }
        await performRemote(in: context, success: "Üye sınırı \(limit) kişi.") {
            try await self.lifecycleAPI().setMemberLimit(householdId: householdId, memberLimit: limit)
        }
    }

    /// Shows a photo this phone just uploaded before the next household refresh.
    func applyOwnAvatarVersion(_ version: Int, in context: ModelContext) {
        guard let account else { return }
        guard let index = snapshot.members.firstIndex(where: { $0.userId.caseInsensitiveCompare(account.id) == .orderedSame }) else { return }
        snapshot.members[index].avatarVersion = version
        persist(in: context)
    }

    private func inviteRemote(in context: ModelContext) async {
        guard let householdId = snapshot.household?.id else { return }
        await performRemote(in: context, success: "Davet hazır.", event: .inviteSent) {
            try await self.lifecycleAPI().createInvite(householdId: householdId)
        }
        guard syncState == .idle,
              let code = snapshot.invites.last(where: { $0.status == .pending })?.inviteCode else { return }
        statusMessage = "Davet kodu \(code)"
    }

    private func resendRemote(inviteId: UUID, in context: ModelContext) async {
        guard let householdId = snapshot.household?.id else { return }
        await performRemote(in: context, success: "Davet yeniden gönderildi.") {
            try await self.lifecycleAPI().resendInvite(householdId: householdId, inviteId: inviteId)
        }
        guard syncState == .idle,
              let code = snapshot.invites.last(where: { $0.status == .pending })?.inviteCode else { return }
        statusMessage = "Davet yeniden gönderildi. Kod \(code)"
    }

    private func cancelRemote(inviteId: UUID, in context: ModelContext) async {
        guard let householdId = snapshot.household?.id else { return }
        await performRemote(in: context, success: "Davet geri alındı.") {
            try await self.lifecycleAPI().cancelInvite(householdId: householdId, inviteId: inviteId)
        }
    }

    private func removeRemote(memberId: String, in context: ModelContext) async {
        guard let householdId = snapshot.household?.id else { return }
        await performRemote(in: context, success: "Üye çıkarıldı. Kişisel verisi duruyor. Ortak plan evde kaldı.") {
            try await self.lifecycleAPI().removeMember(householdId: householdId, accountId: memberId)
        }
    }

    private func leaveRemote(message: String, in context: ModelContext) async {
        guard let householdId = snapshot.household?.id else { return }
        await performRemote(in: context, success: message) {
            try await self.lifecycleAPI().leave(householdId: householdId)
        }
        if snapshot.household?.id != householdId { PantryAccountPrivacy.dropHouseholdCache(householdID: householdId, in: context) }
    }

    private func transferRemote(memberId: String, in context: ModelContext) async {
        guard let householdId = snapshot.household?.id else { return }
        await performRemote(in: context, success: "Ev sahipliği devredildi. Ortak plan evde kaldı.") {
            try await self.lifecycleAPI().transfer(householdId: householdId, accountId: memberId)
        }
    }

    private func deleteRemote(in context: ModelContext) async {
        guard let householdId = snapshot.household?.id else { return }
        await performRemote(in: context, success: "Ev halkı silindi. Kişisel planın duruyor.") {
            try await self.lifecycleAPI().deleteHousehold(householdId: householdId)
        }
        if snapshot.household?.id != householdId { PantryAccountPrivacy.dropHouseholdCache(householdID: householdId, in: context) }
    }

    private func rejectRemote(code: String, in context: ModelContext) async {
        syncState = .syncing
        do {
            try await lifecycleAPI().reject(code: code)
            statusMessage = "Davet reddedildi."
            syncState = .idle
        } catch let error as HouseholdError {
            syncState = lifecycleState(after: error)
            statusMessage = error.errorDescription
        } catch {
            syncState = .failed
            statusMessage = error.localizedDescription
        }
    }

    private func rejectOnFake(code: String, in context: ModelContext) async {
        let transport = activeTransport()
        do {
            if snapshot.invites.contains(where: { HouseholdInviteCode.normalize($0.inviteCode) == HouseholdInviteCode.normalize(code) }) {
                try HouseholdReducer.rejectInvite(snapshot: &snapshot, code: code, now: .now)
                persist(in: context)
                enqueueTestSync { await self.push(in: context) }
                statusMessage = "Davet reddedildi."
                return
            }
            let lookup = try await transport.lookup(code: code)
            guard let url = lookup.shareURL else { throw HouseholdError.inviteNotFound }
            try await transport.acceptShare(url: url)
            guard var remote = try await transport.pullShared(url: url) else { throw HouseholdError.inviteNotFound }
            try HouseholdReducer.rejectInvite(snapshot: &remote, code: code, now: .now)
            _ = try await transport.push(remote)
            statusMessage = "Davet reddedildi."
        } catch {
            statusMessage = error.localizedDescription
        }
    }

    private func refreshFromAPI(in context: ModelContext) async {
        guard AuthServices.sharedTokens.load() != nil else {
            if !noteSessionExpired() { syncState = .idle }
            return
        }
        syncState = .syncing
        do {
            let state = try await lifecycleAPI().current()
            snapshot = HouseholdRemoteMerge.apply(state, to: snapshot, now: .now)
            var boardFailure: Error?
            var wires: [SharedGroceryWire] = []
            do {
                wires = try await groceryWires(in: context)
            } catch {
                boardFailure = error
            }
            try? HouseholdPlanBridge.apply(snapshot: snapshot, wires: wires, in: context)
            persist(in: context)
            if let boardFailure {
                settleSyncFailure(boardFailure, in: context)
                return
            }
            if let householdId = snapshot.household?.id {
                await refreshMemberPreferences(householdId: householdId, in: context)
            }
            resolveSettledEdits(in: context)
            boardGate.reset()
            clearTransientSyncMessage()
            markSyncIdle(in: context, serverConfirmed: true)
        } catch let error where SyncCancellation.isCancelled(error) {
            if syncState == .syncing { syncState = .idle }
        } catch let error as HouseholdError where error == .notMember {
            let previous = snapshot.household?.id
            snapshot = .empty(now: .now)
            persist(in: context)
            if let previous { PantryAccountPrivacy.dropHouseholdCache(householdID: previous, in: context) }
            syncState = .idle
        } catch {
            settleSyncFailure(error, in: context)
        }
    }

    private var clientCacheKey: String {
        isTestMode ? HouseholdCacheBox.testClientKey : HouseholdCacheBox.currentKey
    }

    private var signedInRequired: String {
        isTestMode ? "Test modunda önce Test olarak gir." : (HouseholdError.notSignedIn.errorDescription ?? "")
    }

    /// Throws when `/board` fails, so a refresh that missed the plan and grocery list is not reported as current.
    private func groceryWires(in context: ModelContext) async throws -> [SharedGroceryWire] {
        guard usesHouseholdAPI, let householdId = snapshot.household?.id else { return [] }
        let page = try await BoardSyncClient(client: lifecycleAPI().client).board(householdId: householdId)
        let edits = boardEdits(in: context)
        HouseholdRemoteMerge.applyBoardPreference(
            page.preference,
            householdId: householdId,
            to: &snapshot,
            serverWins: Self.serverWinsPreference(edits)
        )
        HouseholdBoardMerge.apply(plans: page.plans, activity: page.activity, to: &snapshot, pending: edits, now: .now)
        return page.grocery
    }

    private func boardEdits(in context: ModelContext) -> [PendingBoardEdit] {
        PendingOperationStore.items(in: context).map {
            PendingBoardEdit(entityType: $0.entityType, entityId: $0.entityId, baseRevision: BoardDeltaMerge.mealRevision(in: $0.payload), status: $0.status.rawValue)
        }
    }

    /// A refused preference edit leaves a local revision ahead of the server. The server copy replaces it.
    private static func serverWinsPreference(_ edits: [PendingBoardEdit]) -> Bool {
        let preference = edits.filter { $0.entityType == "preference" }
        return preference.contains(where: \.isRejected) && !preference.contains(where: \.isOpen)
    }

    /// `planBefore` is the plan before this pull started, so a plan the delta already moved still rewrites the local week.
    private func applyBoardPage(
        _ page: BoardPage,
        pending: [PendingBoardEdit],
        planBefore before: SharedMealPlan?,
        in context: ModelContext
    ) {
        guard let householdId = snapshot.household?.id else { return }
        HouseholdRemoteMerge.applyBoardPreference(
            page.preference,
            householdId: householdId,
            to: &snapshot,
            serverWins: Self.serverWinsPreference(pending)
        )
        HouseholdBoardMerge.apply(
            plans: page.plans,
            activity: page.activity,
            to: &snapshot,
            pending: pending,
            now: .now
        )
        if snapshot.plan != before {
            try? HouseholdPlanBridge.apply(snapshot: snapshot, in: context)
        }
        try? HouseholdPlanBridge.materialize(page.grocery, in: context)
    }

    private func activeTransport() -> any HouseholdSyncTransport {
        HouseholdSyncRouting.makeTransport(testMode: isTestMode)
    }

    private func enqueueTestSync(_ operation: @escaping @MainActor () async -> Void) {
        guard isTestMode else {
            Task { await operation() }
            return
        }
        let previous = testSyncChain
        let task = Task { @MainActor in
            await previous?.value
            await operation()
        }
        testSyncChain = task
    }

    private func restoreTestServer(in context: ModelContext) {
        guard let data = HouseholdCacheStore.loadData(in: context, key: HouseholdCacheBox.testServerKey) else { return }
        try? FakeHouseholdBackend.shared.importData(data)
    }

    private func persist(in context: ModelContext) {
        HouseholdCacheStore.save(snapshot, in: context, key: clientCacheKey)
        refreshPendingOutboxCount(in: context)
        guard isTestMode, let data = try? FakeHouseholdBackend.shared.exportData() else { return }
        HouseholdCacheStore.saveData(data, in: context, key: HouseholdCacheBox.testServerKey)
    }

    /// Server-settled conflicts and refused edits are not waiting on anything, so they do not hold the counter or the clock.
    func refreshPendingOutboxCount(in context: ModelContext) {
        pendingOutboxCount = SyncOutbox.outstandingCount(
            PendingOperationStore.items(in: context),
            pantryEntityType: PantrySync.entityType
        )
    }

    /// `serverConfirmed` is a pull or push the server accepted. A local edit that is still queued does not move the clock.
    private func markSyncIdle(in context: ModelContext, serverConfirmed: Bool) {
        refreshPendingOutboxCount(in: context)
        if HouseholdSyncClock.shouldAdvanceLastSyncedAt(serverConfirmed: serverConfirmed, pendingOutboxCount: pendingOutboxCount) {
            lastSyncedAt = .now
        }
        syncState = .idle
    }

    private func notifyPartners() {
        guard let account else { return }
        if isTestMode, snapshot.member(HouseholdTestPartner.userID) != nil {
            let outgoing = snapshot.activities.compactMap { activity in
                HouseholdNotificationPolicy.make(activity: activity, recipientUserId: HouseholdTestPartner.userID)
            }
            HouseholdTestMode.shared.record(outgoing, audience: .partner)
        }
        let pushes = snapshot.activities.compactMap { activity in
            HouseholdNotificationPolicy.make(activity: activity, recipientUserId: account.id)
        }
        let fresh = pushes.filter { !deliveredPushIDs.contains($0.id) }
        guard !fresh.isEmpty else { return }
        fresh.forEach { deliveredPushIDs.insert($0.id) }
        HouseholdNotifier.deliver(fresh)
    }

}

@MainActor
enum HouseholdNotifier {
    static func deliver(_ pushes: [HouseholdPush]) {
        if HouseholdTestMode.shared.isEnabled {
            HouseholdTestMode.shared.record(pushes, audience: .local)
            return
        }
        #if HOUSEHOLD_LOCAL
        return
        #else
        guard HouseholdLocalPushGate.deliversLocalNotification(
            testMode: false,
            remoteAPIConfigured: MealRoutineConfig.apiBaseURL != nil
        ) else { return }
        #if canImport(UserNotifications)
        let center = UNUserNotificationCenter.current()
        center.getNotificationSettings { settings in
            guard settings.authorizationStatus == .authorized
                || settings.authorizationStatus == .provisional
                || settings.authorizationStatus == .ephemeral else { return }
            for push in pushes {
                let content = UNMutableNotificationContent()
                content.title = push.title
                content.body = push.body
                content.sound = .default
                content.userInfo = ["route": NotificationDeepLink.url(for: push.kind)]
                let request = UNNotificationRequest(identifier: push.id.uuidString, content: content, trigger: nil)
                center.add(request)
            }
        }
        #endif
        #endif
    }
}
