import Foundation

/// Shared assertions for the Linux script and the XCTest target.
enum HouseholdLogicChecks {
    static func runAll() -> [String] {
        var failures: [String] = []
        func check(_ name: String, _ body: () throws -> Void) {
            do {
                try body()
            } catch {
                failures.append("\(name): \(error)")
            }
        }
        check("create invite accept") { try assertCreateInviteAccept() }
        check("invite edges") { try assertInviteEdges() }
        check("lifecycle edges") { try assertLifecycleEdges() }
        check("veto is not never again") { try assertVetoIsNotNeverAgain() }
        check("conflict labels") { try assertConflictLabels() }
        check("replacement filters") { try assertReplacementFilters() }
        check("grocery sync") { try assertGrocerySync() }
        check("two member score") { try assertTwoMemberScore() }
        check("server wins same meal") { try assertServerWinsSameMeal() }
        check("different meals both survive") { try assertDifferentMealsMerge() }
        check("recipe ownership") { try assertRecipeOwnership() }
        check("notifications") { try assertNotifications() }
        check("plan status") { try assertPlanStatus() }
        check("replacement log") { try assertReplacementLog() }
        check("two member board sync") { try assertTwoMemberBoardSync() }
        check("board response classes") { try assertBoardResponseClasses() }
        check("sync queue retry and reset") { try assertSyncQueueRetryAndReset() }
        check("sync outbox settles and merges") { try assertSyncOutbox() }
        check("sync status and gate") { try assertSyncStatusAndGate() }
        check("member preference merge") { try assertMemberPreferenceMerge() }
        check("planner uses merged preferences") { try assertPlannerUsesMergedPreferences() }
        check("shared week rules") { try assertSharedWeekRules() }
        check("owner only permissions") { try assertOwnerOnlyPermissions() }
        check("server plan wins second install") { try assertServerPlanWinsSecondInstall() }
        check("member preference sync") { try assertMemberPreferenceSync() }
        check("unique member initials") { try assertUniqueMemberInitials() }
        check("member limit up to eight") { try assertMemberLimitUpToEight() }
        return failures
    }

    private static func memberRow(
        _ userId: String,
        avoided: [String] = [],
        minutes: Int = 60,
        difficulty: DifficultyPreference = .mostlyEasy,
        categories: [String] = [],
        proteins: [String] = [],
        revision: Int = 1
    ) -> HouseholdMemberPreference {
        HouseholdMemberPreference(
            userId: userId,
            avoidedIngredients: avoided,
            maxCookMinutes: minutes,
            difficulty: difficulty,
            preferredCategories: categories,
            preferredProteins: proteins,
            revision: revision,
            baseRevision: revision,
            updatedAt: nil
        )
    }

    private static func assertMemberPreferenceMerge() throws {
        let ada = memberRow("ada", avoided: ["mushroom"], minutes: 45, difficulty: .openToHard, categories: ["Soup"], proteins: ["poultry"])
        let bea = memberRow("bea", avoided: ["eggplant", "mushroom"], minutes: 30, difficulty: .easyOnly, proteins: ["legume"])
        let merged = HouseholdMemberPreferenceMerge.merge([ada, bea], memberIds: ["ada", "bea"])
        try expect(merged.avoidedIngredients == ["mushroom", "eggplant"], "dislikes are a union")
        try expect(merged.maxCookMinutes == 30, "shortest time limit wins")
        try expect(merged.difficulty == .easyOnly, "most restrictive difficulty wins")
        try expect(merged.preferredCategories == ["soup"] && merged.preferredProteins == ["poultry", "legume"], "boosts are a union")
        try expect(merged.contributors == ["ada", "bea"], "both members count")

        let unsaved = HouseholdMemberPreference.unsaved(userId: "bea")
        let onlyAda = HouseholdMemberPreferenceMerge.merge([ada, unsaved], memberIds: ["ada", "bea"])
        try expect(onlyAda.maxCookMinutes == 45 && onlyAda.difficulty == .openToHard, "unsaved member does not drag the merge to defaults")
        let formerMember = HouseholdMemberPreferenceMerge.merge([ada, bea], memberIds: ["ada"])
        try expect(formerMember.avoidedIngredients == ["mushroom"], "a member who left no longer counts")
        let empty = HouseholdMemberPreferenceMerge.merge([], memberIds: ["ada"])
        try expect(empty.maxCookMinutes == 60 && empty.difficulty == .mostlyEasy && empty.contributors.isEmpty, "nobody saved uses defaults")

        try expect(HouseholdMemberPreferenceMerge.allows(recipeDifficulty: "", preference: .easyOnly), "unknown difficulty passes")
        try expect(!HouseholdMemberPreferenceMerge.allows(recipeDifficulty: "medium", preference: .easyOnly), "easy only blocks medium")
        try expect(!HouseholdMemberPreferenceMerge.allows(recipeDifficulty: "hard", preference: .openToMedium), "medium blocks hard")
        try expect(HouseholdMemberPreferenceMerge.allows(recipeDifficulty: "Hard", preference: .openToHard), "open to hard allows hard")
    }

    private static func assertPlannerUsesMergedPreferences() throws {
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let adaUser = HouseholdUser(id: "ada", displayName: "Ada", createdAt: now)
        let beaUser = HouseholdUser(id: "bea", displayName: "Bea", createdAt: now)
        var snapshot = try joined(owner: adaUser, partner: beaUser, now: now)
        snapshot.memberPreferences = [
            memberRow("ada", minutes: 45, difficulty: .openToHard),
            memberRow("bea", avoided: ["mushroom"], minutes: 30, difficulty: .mostlyEasy),
        ]
        let rule = SharedWeekRules.planningRule(snapshot: snapshot, evenings: 3)
        try expect(rule.dayOffsets == [0, 1, 2], "no cooking days uses the evening count from Monday")
        try expect(rule.maxCookMinutes == 30 && rule.difficulty == .mostlyEasy && rule.avoided == ["mushroom"], "rule comes from merged member rows")

        var hard = candidate("hunkar", score: 99, minutes: 25)
        hard.difficulty = "hard"
        let slow = candidate("guvec", score: 98, minutes: 40)
        let mushroom = candidate("mantar", score: 97, minutes: 20, ingredientIds: ["mushroom"])
        let fine = [candidate("corba", score: 60, minutes: 20, category: "soup"), candidate("pilav", score: 55, minutes: 25, category: "side"), candidate("salata", score: 50, minutes: 15, category: "salad")]
        let blank = { (user: HouseholdUser) in MemberTaste(userId: user.id, displayName: user.displayName, memories: [:], dislikedIngredientIds: []) }
        let slugs = HouseholdPlanner.slugs(
            candidates: [hard, slow, mushroom] + fine,
            evenings: rule.dayOffsets.count,
            dayOffsets: rule.dayOffsets,
            maxCookMinutes: rule.maxCookMinutes,
            weekdayCap: nil,
            tastes: [blank(adaUser), blank(beaUser)],
            memory: [],
            vetoSlugs: [],
            householdAvoided: rule.avoided,
            preferredCategories: rule.preferredCategories,
            preferredProteins: rule.preferredProteins,
            allowsHard: rule.difficulty == .openToHard,
            difficulty: rule.difficulty,
            now: now
        )
        try expect(slugs.count == 3, "three evenings filled")
        try expect(!slugs.contains("hunkar"), "difficulty filter from the strictest member")
        try expect(!slugs.contains("guvec"), "shortest time limit applies")
        try expect(!slugs.contains("mantar"), "one member's dislike is a hard filter")

        var legacy = snapshot
        legacy.memberPreferences = nil
        legacy.preference = HouseholdPreference(
            id: UUID(),
            householdId: snapshot.household?.id ?? UUID(),
            cookingDays: [4, 0, 2],
            maxWeekdayMinutes: 35,
            preferredCategories: ["Soup"],
            preferredProteins: [],
            avoidedIngredients: ["Eggplant"],
            revision: 1,
            baseRevision: 1
        )
        let legacyRule = SharedWeekRules.planningRule(snapshot: legacy, evenings: 2)
        try expect(legacyRule.dayOffsets == [0, 2, 4], "household cooking days decide the evenings")
        try expect(legacyRule.maxCookMinutes == 35 && legacyRule.avoided == ["eggplant"] && legacyRule.preferredCategories == ["soup"], "older server falls back to the household row")
    }

    private static func assertSharedWeekRules() throws {
        try expect(SharedWeekRules.dayOffsets(cookingDays: [5, 1, 1, 9, 3], evenings: 6) == [1, 3, 5], "cooking days win over the evening count")
        try expect(SharedWeekRules.dayOffsets(cookingDays: [], evenings: nil) == [0, 1, 2, 3, 4], "default five evenings")
        try expect(SharedWeekRules.dayOffsets(cookingDays: [], evenings: 2) == [0, 1], "owner-picked count without cooking days")
        try expect(SharedWeekRules.fixedEvenings(cookingDays: [6, 0]) == 2, "fixed count from cooking days")
        try expect(SharedWeekRules.fixedEvenings(cookingDays: []) == nil, "no fixed count without cooking days")
        try expect(SharedWeekRules.servings(memberCount: 2) == 2, "two members cook for two")
        try expect(SharedWeekRules.servings(memberCount: 8) == 8, "eight members cook for eight")
        try expect(SharedWeekRules.servings(memberCount: 0) == 1 && SharedWeekRules.servings(memberCount: 40) == 12, "servings clamp")
        let kept = UUID()
        let follows = UUID()
        let overrides = HouseholdServingsOverride.kept(weekSize: 2, meals: [(id: kept, servings: 4), (id: follows, servings: 2)])
        try expect(overrides == [kept: 4], "an evening changed by hand keeps its servings")
    }

    private static func assertOwnerOnlyPermissions() throws {
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let adaUser = HouseholdUser(id: "ada", displayName: "Ada", createdAt: now)
        let beaUser = HouseholdUser(id: "bea", displayName: "Bea", createdAt: now)
        let snapshot = try joined(owner: adaUser, partner: beaUser, now: now)
        try expect(HouseholdPermissions.canBuildSharedWeek(snapshot, userId: "ada"), "owner builds")
        try expect(!HouseholdPermissions.canBuildSharedWeek(snapshot, userId: "bea"), "member does not build")
        try expect(HouseholdPermissions.canEditCookingDays(snapshot, userId: "ada"), "owner picks days")
        try expect(!HouseholdPermissions.canEditCookingDays(snapshot, userId: "bea"), "member does not pick days")
        try expect(!HouseholdPermissions.canBuildSharedWeek(snapshot, userId: nil), "signed out does not build")
        try expect(!HouseholdPermissions.canBuildSharedWeek(HouseholdSnapshot.empty(now: Date(timeIntervalSince1970: 1_700_000_000)), userId: "ada"), "no household, no shared build")
        try expect(HouseholdPermissions.canEditMemberLimit(snapshot, userId: "ada"), "owner raises the cap")
        try expect(!HouseholdPermissions.canEditMemberLimit(snapshot, userId: "bea"), "member sees the cap read only")
        try expect(HouseholdPermissions.canEditPreferences(of: "BEA", userId: "bea"), "member edits own row")
        try expect(!HouseholdPermissions.canEditPreferences(of: "ada", userId: "bea"), "member only reads others")
    }

    private static func assertServerPlanWinsSecondInstall() throws {
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let adaUser = HouseholdUser(id: "ada", displayName: "Ada", createdAt: now)
        let beaUser = HouseholdUser(id: "bea", displayName: "Bea", createdAt: now)
        var ada = try joined(owner: adaUser, partner: beaUser, now: now)
        try HouseholdReducer.installPlan(
            snapshot: &ada,
            drafts: [
                HouseholdMealDraft(dayOffset: 0, recipeSlug: "corba", title: "Çorba", recipeOwnerUserId: nil),
                HouseholdMealDraft(dayOffset: 2, recipeSlug: "kofte", title: "Köfte", recipeOwnerUserId: nil),
            ],
            weekStart: now,
            actor: adaUser,
            now: now
        )
        let canonical = try unwrap(ada.plan, "server plan")

        var phone = ada
        try HouseholdReducer.installPlan(
            snapshot: &phone,
            drafts: [HouseholdMealDraft(dayOffset: 1, recipeSlug: "pilav", title: "Pilav", recipeOwnerUserId: nil)],
            weekStart: now,
            actor: adaUser,
            now: now
        )
        let local = try unwrap(phone.plan, "second install")
        try expect(local.id != canonical.id, "second install has its own id")

        var inFlight = phone
        let open = PendingBoardEdit(entityType: "plan", entityId: local.id.uuidString, baseRevision: 0, status: "pending")
        HouseholdBoardMerge.apply(plans: [boardPlan(canonical)], activity: [], to: &inFlight, pending: [open], now: now)
        try expect(inFlight.plan?.id == local.id, "an edit still in flight is not overwritten")

        var refused = phone
        let rejected = PendingBoardEdit(entityType: "plan", entityId: local.id.uuidString, baseRevision: 0, status: "requiresResolution")
        HouseholdBoardMerge.apply(plans: [boardPlan(canonical)], activity: [], to: &refused, pending: [rejected], now: now)
        try expect(refused.plan?.id == canonical.id, "refused install adopts the server plan")
        try expect(refused.plan?.meals.map(\.recipeSlug) == ["corba", "kofte"], "server meals replace the local week")

        var stray = phone
        HouseholdBoardMerge.apply(plans: [boardPlan(canonical)], activity: [], to: &stray, pending: [], now: now)
        try expect(stray.plan?.id == canonical.id && stray.plan?.meals.map(\.dayOffset) == [0, 2], "a local plan the server never took gives way")
        try expect(stray.plan?.baseRevision == stray.plan?.revision, "adopted plan has nothing left to send")
        try expect(BoardSyncCopy.isBoardNotice(BoardSyncCopy.planKeptOnServer), "plan kept notice clears with the board")
    }

    private static func assertMemberPreferenceSync() throws {
        let wire = MemberPreferenceWire(
            accountId: "BEA",
            displayName: "Bea",
            role: "member",
            revision: 3,
            updatedAt: "2026-12-04T10:00:00Z",
            avoidedIngredients: ["mushroom"],
            maxCookMinutes: 30,
            difficulty: "easyOnly",
            preferredCategories: nil,
            preferredProteins: ["legume"]
        )
        let row = wire.preference
        try expect(row.userId == "bea" && row.revision == 3 && row.baseRevision == 3 && !row.hasPendingUpload, "wire row is synced")
        try expect(row.difficulty == .easyOnly && row.preferredCategories.isEmpty && row.updatedAt != nil, "wire fields decode")
        var unknown = wire
        unknown.difficulty = "chef"
        try expect(unknown.preference.difficulty == .mostlyEasy, "unknown difficulty falls back")

        var mine = memberRow("bea", minutes: 20, revision: 4)
        mine.baseRevision = 3
        let kept = MemberPreferenceSync.adopt(server: [wire], local: [mine], selfId: "bea")
        try expect(kept.first?.maxCookMinutes == 20 && kept.first?.hasPendingUpload == true, "unsent own edit on the same base is kept")
        var moved = wire
        moved.revision = 5
        let replaced = MemberPreferenceSync.adopt(server: [moved], local: [mine], selfId: "bea")
        try expect(replaced.first?.maxCookMinutes == 30 && replaced.first?.revision == 5, "newer server row wins")
        let other = MemberPreferenceSync.adopt(server: [wire], local: [mine], selfId: "ada")
        try expect(other.first?.maxCookMinutes == 30, "another member's local copy never wins")

        let body = MemberPreferenceSync.body(memberRow("bea", minutes: 500, revision: 2))
        try expect(body["maxCookMinutes"] as? Int == 240 && body["baseRevision"] as? Int == 2, "body clamps time and sends the base")

        var local = HouseholdSnapshot.empty(now: Date(timeIntervalSince1970: 1_700_000_000))
        local.memberPreferences = [mine]
        var server = HouseholdSnapshot.empty(now: Date(timeIntervalSince1970: 1_700_000_000))
        server.memberPreferences = [row]
        try expect(HouseholdConflictResolver.hasPending(local), "pending own row counts as unsent")
        let merged = HouseholdConflictResolver.merge(local: local, server: server)
        try expect(merged.memberPreferences?.first?.maxCookMinutes == 20, "test-mode merge keeps the unsent edit")

        let starter = MemberPreferenceSync.starter(userId: "bea", personalAvoided: ["mushroom", "mushroom"], personalMaxCookMinutes: 45, personalDifficulty: .openToMedium)
        try expect(starter.avoidedIngredients == ["mushroom"] && starter.difficulty == .openToMedium && !starter.isSaved, "first edit starts from personal settings")

        let old = try JSONEncoder().encode(HouseholdSnapshot.empty(now: Date(timeIntervalSince1970: 1_700_000_000)))
        let decoded = try JSONDecoder().decode(HouseholdSnapshot.self, from: old)
        try expect(decoded.memberPreferences == nil, "a cache from before member rows still decodes")
    }

    private static func assertBoardResponseClasses() throws {
        try expect(BoardResponseClass.classify(status: 200, errorCode: nil) == .applied, "2xx applied")
        try expect(BoardResponseClass.classify(status: 409, errorCode: "version_conflict") == .conflict, "version conflict")
        try expect(BoardResponseClass.classify(status: 409, errorCode: "idempotency_key_reused") == .rejected(code: "idempotency_key_reused"), "other 409 refused")
        try expect(BoardResponseClass.classify(status: 400, errorCode: "invalid_request") == .rejected(code: "invalid_request"), "400 refused")
        try expect(BoardResponseClass.classify(status: 403, errorCode: "forbidden") == .rejected(code: "forbidden"), "403 refused")
        try expect(BoardResponseClass.classify(status: 404, errorCode: "not_found") == .rejected(code: "not_found"), "404 refused")
        try expect(BoardResponseClass.classify(status: 401, errorCode: "session_expired") == .sessionExpired, "401 session")
        try expect(BoardResponseClass.classify(status: 429, errorCode: "rate_limited", retryAfter: "17") == .throttled(retryAfter: 17), "429 honours Retry-After")
        try expect(BoardResponseClass.classify(status: 429, errorCode: nil, retryAfter: "9999") == .throttled(retryAfter: BoardResponseClass.maxRetryAfter), "Retry-After capped")
        try expect(BoardResponseClass.classify(status: 429, errorCode: nil, retryAfter: "soon") == .throttled(retryAfter: nil), "bad Retry-After ignored")
        try expect(BoardResponseClass.classify(status: 408, errorCode: nil) == .throttled(retryAfter: nil), "408 waits")
        try expect(BoardResponseClass.classify(status: 500, errorCode: "internal") == .retry, "500 retries the item")
        for status in [502, 503, 504, 520, 524, 530] {
            try expect(BoardResponseClass.classify(status: status, errorCode: nil) == .unreachable, "\(status) unreachable")
        }
        try expect(HouseholdSyncState.transportFailure(pathSatisfied: true, remoteAPI: true) == .unreachable, "online host failure")
        try expect(HouseholdSyncState.transportFailure(pathSatisfied: false, remoteAPI: true) == .offline, "no path is offline")
        try expect(HouseholdSyncState.transportFailure(pathSatisfied: true, remoteAPI: false) == .offline, "test mode stays offline")
    }

    private static func assertSyncQueueRetryAndReset() throws {
        let created = Date(timeIntervalSince1970: 1_700_000_000)
        let item = syncItem(entityType: "meal", status: .pending, createdAt: created)
        let later = created.addingTimeInterval(600)
        let retried = SyncQueueMachine.markRetry(SyncQueueMachine.markSyncing(item), now: later)
        try expect(retried.lastAttemptAt == later, "retry stamps the attempt")
        try expect(!SyncQueueMachine.isReady(retried, now: later.addingTimeInterval(0.5)), "backoff runs from the last attempt, not createdAt")
        try expect(SyncQueueMachine.isReady(retried, now: later.addingTimeInterval(SyncBackoff.delay(retryCount: 0, jitterUnit: 0))), "ready after backoff")
        let deferred = SyncQueueMachine.markDeferred(SyncQueueMachine.markSyncing(item), now: later)
        try expect(deferred.status == .pending && deferred.retryCount == 0, "deferral keeps the retry budget")
        var exhausted = item
        for _ in 0..<SyncQueueMachine.maxRetries {
            exhausted = SyncQueueMachine.markRetry(SyncQueueMachine.markSyncing(exhausted), now: later)
        }
        try expect(exhausted.status == .failed, "budget spent")
        try expect(exhausted.isOutstanding, "a failed edit still counts as unsent")
        let reset = SyncQueueMachine.resetFailed(exhausted)
        try expect(reset.status == .pending && reset.retryCount == 0 && reset.lastAttemptAt == nil, "reset sends it again")
        try expect(SyncQueueMachine.isReady(reset, now: later), "reset item is ready at once")
        try expect(reset.id == item.id, "reset keeps the idempotency key")
        let discarded = SyncQueueMachine.markDiscarded(item, now: later)
        try expect(discarded.status == .discarded && discarded.isSettledByServer && !discarded.isOutstanding, "refused edit is settled")
        try expect(SyncQueueMachine.resetFailed(discarded) == discarded, "reset leaves refused edits alone")
    }

    private static func assertSyncOutbox() throws {
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let pending = syncItem(entityType: "meal", status: .pending, createdAt: now)
        let completed = syncItem(entityType: "grocery", status: .completed, createdAt: now)
        let freshConflict = syncItem(entityType: "meal", status: .requiresResolution, createdAt: now)
        let staleConflict = syncItem(entityType: "reaction", status: .requiresResolution, createdAt: now.addingTimeInterval(-2 * SyncOutbox.settledRetention))
        let pantryConflict = syncItem(entityType: "pantry", status: .requiresResolution, createdAt: now.addingTimeInterval(-2 * SyncOutbox.settledRetention))
        let pantryFailed = syncItem(entityType: "pantry", status: .failed, createdAt: now)
        let boardFailed = syncItem(entityType: "plan", status: .failed, createdAt: now)
        let all = [pending, completed, freshConflict, staleConflict, pantryConflict, pantryFailed, boardFailed]
        let kept = SyncOutbox.retained(all, now: now).map(\.id)
        try expect(kept == [pending.id, freshConflict.id, pantryConflict.id, pantryFailed.id, boardFailed.id], "drops sent rows and day-old board conflicts, keeps pantry conflicts")
        try expect(SyncOutbox.resolvingSettled(all).map(\.id) == [pending.id, completed.id, pantryConflict.id, pantryFailed.id, boardFailed.id], "board pull resolves board conflicts only")
        try expect(SyncOutbox.outstandingCount(all, pantryEntityType: "pantry") == 2, "conflicts and pantry failures do not hold the counter")

        let queuedMeanwhile = syncItem(entityType: "grocery", status: .pending, createdAt: now.addingTimeInterval(5))
        var rewritten = pending
        rewritten.payload = Data("newer".utf8)
        let drained = [SyncQueueMachine.markCompleted(pending), freshConflict]
        let merged = SyncOutbox.merging(drained, snapshot: [pending, freshConflict], stored: [pending, freshConflict, queuedMeanwhile])
        try expect(merged.map(\.id) == [pending.id, freshConflict.id, queuedMeanwhile.id], "an edit queued during the drain survives")
        let mergedRewrite = SyncOutbox.merging(drained, snapshot: [pending, freshConflict], stored: [rewritten, freshConflict])
        try expect(mergedRewrite.first { $0.id == pending.id }?.payload == rewritten.payload, "a newer body under the same id wins")
        try expect(mergedRewrite.first { $0.id == pending.id }?.status == .pending, "the newer body is still sent")

        let waiting = SyncQueueMachine.markRetry(pending, now: now)
        let delay = try unwrap(SyncOutbox.nextRetryDelay([waiting, completed], now: now.addingTimeInterval(0.25)), "a retry is scheduled")
        try expect(abs(delay - 0.75) < 0.001, "re-drain when the first backoff ends")
        try expect(SyncOutbox.nextRetryDelay([pending], now: now) == nil, "nothing waiting")

        try expect(PendingBoardEdit(entityType: "meal", entityId: "m", baseRevision: nil, status: "discarded").isRejected, "refused edit lets the server row win")
        try expect(!PendingBoardEdit(entityType: "meal", entityId: "m", baseRevision: nil, status: "discarded").isOpen, "refused edit is not open")
    }

    private static func assertSyncStatusAndGate() throws {
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let relative: (Date) -> String = { _ in "şimdi" }
        try expect(HouseholdSyncStatus(state: .idle, lastSyncedAt: now, pendingCount: 0).title(relative: relative) == "Güncellendi · şimdi", "connected title")
        try expect(HouseholdSyncStatus(state: .idle, lastSyncedAt: now, pendingCount: 2).title(relative: relative) == "Kaydedildi · 2 değişiklik gönderilecek", "pending title")
        let unreachable = HouseholdSyncStatus(state: .unreachable, lastSyncedAt: now, pendingCount: 1)
        try expect(unreachable.title(relative: relative) == "Sunucuya ulaşılamıyor · 1 değişiklik bekliyor", "unreachable is not offline")
        try expect(!unreachable.isHealthy && unreachable.offersRetry, "unreachable is red and retryable")
        try expect(HouseholdSyncStatus(state: .offline, lastSyncedAt: nil, pendingCount: 0).title(relative: relative) == "Çevrimdışı", "offline title")
        try expect(!HouseholdSyncStatus(state: .offline, lastSyncedAt: nil, pendingCount: 0).offersRetry, "offline waits for the network")
        try expect(HouseholdSyncStatus(state: .sessionExpired, lastSyncedAt: nil, pendingCount: 0).phase == .sessionExpired, "expired phase")
        try expect(HouseholdSyncStatus(state: .syncing, lastSyncedAt: nil, pendingCount: 0).isHealthy, "syncing is healthy")
        try expect(HouseholdSyncStatus(state: .failed, lastSyncedAt: nil, pendingCount: 0).phase == .error, "failed is error")

        var gate = HouseholdSyncGate()
        try expect(gate.allows(now: now), "open by default")
        let first = gate.postpone(now: now, retryAfter: nil)
        try expect(first == SyncBackoff.delay(retryCount: 0, jitterUnit: 0), "first wait is the base backoff")
        try expect(!gate.allows(now: now.addingTimeInterval(first / 2)) && gate.allows(now: now.addingTimeInterval(first)), "closed until the wait ends")
        let second = gate.postpone(now: now, retryAfter: nil)
        try expect(second > first, "grows")
        let honoured = gate.postpone(now: now, retryAfter: 45)
        try expect(honoured == 45, "Retry-After wins when longer")
        for _ in 0..<12 { _ = gate.postpone(now: now, retryAfter: nil) }
        try expect(gate.postpone(now: now, retryAfter: nil) <= SyncBackoff.cap, "capped")
        gate.reset()
        try expect(gate.allows(now: now) && gate.deferrals == 0, "reset opens the gate")

        try expect(HouseholdSyncPoll.shouldPoll(householdMode: true, remoteAPI: true, online: true, state: .idle), "polls in a household")
        try expect(!HouseholdSyncPoll.shouldPoll(householdMode: true, remoteAPI: true, online: true, state: .sessionExpired), "no poll while signed out")
        try expect(!HouseholdSyncPoll.shouldPoll(householdMode: false, remoteAPI: true, online: true, state: .idle), "no poll without a household")
        try expect(!HouseholdSyncPoll.shouldPoll(householdMode: true, remoteAPI: false, online: true, state: .idle), "no poll in test mode")
        try expect(BoardSyncCopy.isBoardNotice(BoardSyncCopy.discarded(2)) && BoardSyncCopy.isBoardNotice(SharedConflictNotice.mealUpdated), "This Week shows sync notices")
    }

    private static func syncItem(entityType: String, status: PendingOperationStatus, createdAt: Date) -> SyncWorkItem {
        SyncWorkItem(
            id: UUID(),
            entityType: entityType,
            entityId: UUID().uuidString,
            operationType: "set",
            payload: Data("{}".utf8),
            createdAt: createdAt,
            retryCount: 0,
            status: status
        )
    }

    private static func unwrap<T>(_ value: T?, _ message: String) throws -> T {
        guard let value else { throw CheckError(message) }
        return value
    }

    private static func assertCreateInviteAccept() throws {
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let owner = HouseholdUser(id: "apple-owner", displayName: "Berkay", createdAt: now)
        var snapshot = try HouseholdReducer.createHousehold(user: owner, name: "  Ev  ", now: now, householdId: UUID(uuidString: "AAAAAAAA-AAAA-AAAA-AAAA-AAAAAAAAAAAA")!)
        try expect(snapshot.household?.name == "Ev", "trimmed name")
        try expect(snapshot.role(of: owner.id) == .owner, "owner role")
        try expect(snapshot.members.count == 1, "one member")
        let invite = try HouseholdReducer.createInvite(snapshot: &snapshot, user: owner, now: now, seed: 42)
        try expect(invite.inviteCode.count == 6, "code length")
        try expect(HouseholdInviteLink.code(from: HouseholdInviteLink.url(for: invite.inviteCode)) == invite.inviteCode, "link roundtrip")
        let partner = HouseholdUser(id: "apple-partner", displayName: "Ayşe", createdAt: now)
        try HouseholdReducer.acceptInvite(snapshot: &snapshot, user: partner, code: invite.inviteCode.lowercased(), now: now.addingTimeInterval(60))
        try expect(snapshot.members.count == 2, "two members")
        try expect(snapshot.role(of: partner.id) == .member, "member role")
        try expect(snapshot.members.count == HouseholdLimits.maxMembers, "cap")
        let third = HouseholdUser(id: "apple-third", displayName: "Üçüncü", createdAt: now)
        try expectThrows(HouseholdError.householdFull) {
            try HouseholdReducer.acceptInvite(snapshot: &snapshot, user: third, code: "ZZZZZZ", now: now)
        }
    }

    private static func assertInviteEdges() throws {
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let owner = HouseholdUser(id: "owner", displayName: "Berkay", createdAt: now)
        var snapshot = try HouseholdReducer.createHousehold(user: owner, name: "Ev", now: now)
        let invite = try HouseholdReducer.createInvite(snapshot: &snapshot, user: owner, now: now, seed: 7)
        var expired = snapshot
        try expectThrows(HouseholdError.inviteExpired) {
            try HouseholdReducer.acceptInvite(
                snapshot: &expired,
                user: HouseholdUser(id: "p", displayName: "Eş", createdAt: now),
                code: invite.inviteCode,
                now: invite.expiresAt.addingTimeInterval(1)
            )
        }
        try HouseholdReducer.revokeInvite(snapshot: &snapshot, userId: owner.id, inviteId: invite.id, now: now)
        try expectThrows(HouseholdError.inviteRevoked) {
            try HouseholdReducer.acceptInvite(
                snapshot: &snapshot,
                user: HouseholdUser(id: "p", displayName: "Eş", createdAt: now),
                code: invite.inviteCode,
                now: now
            )
        }
        try expectThrows(HouseholdError.notOwner) {
            var fresh = try HouseholdReducer.createHousehold(user: owner, name: "Ev", now: now)
            _ = try HouseholdReducer.createInvite(
                snapshot: &fresh,
                user: HouseholdUser(id: "other", displayName: "X", createdAt: now),
                now: now,
                seed: 1
            )
        }
    }

    private static func assertLifecycleEdges() throws {
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let owner = HouseholdUser(id: "owner", displayName: "Berkay", createdAt: now)
        let partner = HouseholdUser(id: "partner", displayName: "Ayşe", createdAt: now)
        var personal = MealMemorySnapshot(recipeID: "corba")
        personal.neverAgain = true
        personal.lovedCount = 4

        var snapshot = try HouseholdReducer.createHousehold(user: owner, name: "Ev", now: now)
        let householdId = snapshot.household?.id
        let preferenceId = snapshot.preference?.id
        try expectThrows(HouseholdError.notOwner) {
            try HouseholdReducer.rename(snapshot: &snapshot, userId: partner.id, name: "Başka", now: now)
        }
        try expectThrows(HouseholdError.nameEmpty) {
            try HouseholdReducer.rename(snapshot: &snapshot, userId: owner.id, name: "   ", now: now)
        }
        try HouseholdReducer.rename(snapshot: &snapshot, userId: owner.id, name: " Yeni ev ", now: now)
        try expect(snapshot.household?.name == "Yeni ev", "renamed")
        try expect(snapshot.household?.id == householdId, "same household")
        try expect(snapshot.preference?.id == preferenceId, "preference stays")

        let invite = try HouseholdReducer.createInvite(snapshot: &snapshot, user: owner, now: now, seed: 11)
        try expectThrows(HouseholdError.duplicateInvite) {
            _ = try HouseholdReducer.createInvite(snapshot: &snapshot, user: owner, now: now, seed: 12)
        }
        let resent = try HouseholdReducer.resendInvite(snapshot: &snapshot, userId: owner.id, inviteId: invite.id, now: now.addingTimeInterval(60))
        try expect(resent.expiresAt == now.addingTimeInterval(60).addingTimeInterval(HouseholdLimits.inviteLifetime), "resend expiry")
        try expect(resent.inviteCode == invite.inviteCode, "same code")
        try HouseholdReducer.rejectInvite(snapshot: &snapshot, code: invite.inviteCode, now: now.addingTimeInterval(120))
        try expectThrows(HouseholdError.inviteClosed) {
            try HouseholdReducer.acceptInvite(snapshot: &snapshot, user: partner, code: invite.inviteCode, now: now.addingTimeInterval(180))
        }
        try expectThrows(HouseholdError.inviteClosed) {
            try HouseholdReducer.resendInvite(snapshot: &snapshot, userId: owner.id, inviteId: invite.id, now: now)
        }

        var open = try HouseholdReducer.createHousehold(user: owner, name: "Ev", now: now)
        let live = try HouseholdReducer.createInvite(snapshot: &open, user: owner, now: now, seed: 3)
        var stale = open
        stale.invites[0].status = .expired
        let renewed = try HouseholdReducer.resendInvite(snapshot: &stale, userId: owner.id, inviteId: live.id, now: now)
        try expect(renewed.status == .pending, "expired invite can be resent")

        try HouseholdReducer.acceptInvite(snapshot: &open, user: partner, code: live.inviteCode, now: now)
        try HouseholdReducer.transferOwnership(snapshot: &open, actorId: owner.id, memberUserId: partner.id, now: now)
        try expect(open.role(of: partner.id) == .owner, "partner owns")
        try expect(open.role(of: owner.id) == .member, "former owner is a member")
        try expect(open.household?.ownerId == partner.id, "owner id")
        try expect(open.preference?.householdId == open.household?.id, "shared preference stays")
        try expectThrows(HouseholdError.notOwner) {
            _ = try HouseholdReducer.deleteHousehold(snapshot: &open, userId: owner.id)
        }

        try HouseholdReducer.leave(snapshot: &open, userId: partner.id, now: now)
        try expect(open.role(of: owner.id) == .owner, "leave transfers ownership back")
        try expect(open.member(partner.id) == nil, "partner left")
        try expect(open.household != nil, "household remains")
        try expect(open.preference != nil, "shared preference remains after leave")

        var alone = try HouseholdReducer.createHousehold(user: owner, name: "Tek", now: now)
        try HouseholdReducer.leave(snapshot: &alone, userId: owner.id, now: now)
        try expect(alone.household == nil, "sole owner leave closes the household cache")
        try expect(personal.neverAgain, "personal never-again stays")
        try expect(personal.lovedCount == 4, "personal rating stays")
        try expect(personal.recipeID == "corba", "personal recipe stays")
    }

    private static func assertVetoIsNotNeverAgain() throws {
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let owner = HouseholdUser(id: "owner", displayName: "Berkay", createdAt: now)
        let partner = HouseholdUser(id: "partner", displayName: "Ayşe", createdAt: now)
        var snapshot = try joined(owner: owner, partner: partner, now: now)
        let mealId = UUID(uuidString: "BBBBBBBB-BBBB-BBBB-BBBB-BBBBBBBBBBBB")!
        try HouseholdReducer.installPlan(
            snapshot: &snapshot,
            drafts: [HouseholdMealDraft(dayOffset: 2, recipeSlug: "beyti", title: "Beyti Sarma", recipeOwnerUserId: nil)],
            weekStart: now,
            actor: owner,
            now: now,
            mealIds: [mealId]
        )
        let personal = MealMemorySnapshot(recipeID: "beyti")
        try HouseholdReducer.setReaction(snapshot: &snapshot, mealId: mealId, user: partner, reaction: .veto, now: now)
        try expect(personal.neverAgain == false, "veto does not write never again")
        try expect(snapshot.plan?.meals.first?.status == .vetoed, "meal vetoed")
        try expect(HouseholdConflict.needsDecision(snapshot.plan?.meals.first?.reactions ?? []), "conflict")
        let exclusion = HouseholdRecommendation.exclusion(
            for: candidate("beyti"),
            tastes: [taste(owner, loved: ["beyti"]), taste(partner, loved: ["beyti"])],
            vetoSlugs: ["beyti"],
            householdAvoided: [],
            maxCookMinutes: 60
        )
        try expect(exclusion == .currentHouseholdVeto, "veto beats love")
        var banned = MealMemorySnapshot(recipeID: "asla")
        banned.neverAgain = true
        let never = HouseholdRecommendation.exclusion(
            for: candidate("asla", score: 99),
            tastes: [
                MemberTaste(userId: owner.id, displayName: owner.displayName, memories: ["asla": banned], dislikedIngredientIds: []),
                taste(partner, loved: ["asla"]),
            ],
            vetoSlugs: [],
            householdAvoided: [],
            maxCookMinutes: 90
        )
        try expect(never == .neverAgain, "never again stays personal and hard")
        try expect(banned.neverAgain, "personal flag remains")
    }

    private static func assertConflictLabels() throws {
        let want = MealReaction(id: UUID(), sharedMealId: UUID(), userId: "a", reaction: .want, createdAt: .now)
        let okay = MealReaction(id: UUID(), sharedMealId: UUID(), userId: "b", reaction: .okay, createdAt: .now)
        let veto = MealReaction(id: UUID(), sharedMealId: UUID(), userId: "b", reaction: .veto, createdAt: .now)
        try expect(HouseholdConflict.label(reactions: [want, MealReaction(id: UUID(), sharedMealId: UUID(), userId: "b", reaction: .want, createdAt: .now)], memberIds: ["a", "b"]) == .greatMatch, "both want")
        try expect(HouseholdConflict.label(reactions: [want, okay], memberIds: ["a", "b"]) == .goodMatch, "want okay")
        try expect(HouseholdConflict.label(reactions: [want], memberIds: ["a", "b"]) == .unsure, "waiting")
        try expect(HouseholdConflict.label(reactions: [want, veto], memberIds: ["a", "b"]) == .needsDecision, "veto")
    }

    private static func assertReplacementFilters() throws {
        let owner = MemberTaste(userId: "owner", displayName: "Berkay", memories: [
            "sis": loved("sis"),
            "makarna": loved("makarna"),
        ], dislikedIngredientIds: [])
        var partnerMemory = loved("sis")
        partnerMemory.timesCooked = 2
        var mushroomDislike = MealMemorySnapshot(recipeID: "mantarli")
        mushroomDislike.timesReplaced = 3
        let partner = MemberTaste(userId: "partner", displayName: "Ayşe", memories: [
            "sis": partnerMemory,
            "makarna": MealMemorySnapshot(recipeID: "makarna", okayCount: 1, latestRating: .okay),
            "asla": MealMemorySnapshot(recipeID: "asla", neverAgain: true),
            "mantarli": mushroomDislike,
        ], dislikedIngredientIds: ["mushroom"])
        let current = candidate("beyti", minutes: 50, protein: "red-meat")
        let catalog = [
            current,
            candidate("sis", minutes: 40, protein: "poultry", ingredientIds: ["chicken"]),
            candidate("makarna", minutes: 25, protein: "dairy"),
            candidate("asla", minutes: 15, protein: "tofu"),
            candidate("mantarli", minutes: 20, protein: "legume", ingredientIds: ["mushroom"]),
            candidate("kofte", minutes: 35, protein: "red-meat"),
        ]
        let bothChoices = HouseholdReplacement.choices(
            catalog: catalog,
            current: current,
            tastes: [owner, partner],
            memory: [],
            vetoSlugs: ["beyti"],
            householdAvoided: [],
            maxCookMinutes: 60,
            intent: .bothWillLike,
            currentUserId: owner.userId
        )
        let both = bothChoices.map(\.slug)
        try expect(both.contains("sis"), "both like sis")
        try expect(bothChoices.contains { $0.slug == "sis" && $0.reason == "İkiniz de sever" }, "both will like reason")
        let third = MemberTaste(userId: "third", displayName: "Cem", memories: ["sis": loved("sis")], dislikedIngredientIds: [])
        let everyone = HouseholdReplacement.choices(
            catalog: catalog,
            current: current,
            tastes: [owner, partner, third],
            memory: [],
            vetoSlugs: ["beyti"],
            householdAvoided: [],
            maxCookMinutes: 60,
            intent: .bothWillLike,
            currentUserId: owner.userId
        )
        try expect(everyone.contains { $0.slug == "sis" && $0.reason == "Herkes sever" }, "three people who love it")
        try expect(!both.contains("asla"), "never again out")
        try expect(!both.contains("beyti"), "current veto out")
        try expect(!both.contains("mantarli"), "strong dislike out")
        let neutral = MemberTaste(userId: "partner", displayName: "Ayşe", memories: [:], dislikedIngredientIds: [])
        let mushroom = candidate("orman", minutes: 30, protein: "legume", ingredientIds: ["porcini-mushroom"])
        let noMushroom = HouseholdReplacement.choices(
            catalog: catalog + [mushroom],
            current: current,
            tastes: [owner, neutral],
            memory: [],
            vetoSlugs: [],
            householdAvoided: [],
            maxCookMinutes: 60,
            intent: .noMushrooms,
            currentUserId: owner.userId
        ).map(\.slug)
        try expect(!noMushroom.contains("orman"), "mushroom filter")
        try expect(noMushroom.contains("makarna"), "other meals stay")
        let faster = HouseholdReplacement.choices(
            catalog: catalog,
            current: current,
            tastes: [owner, partner],
            memory: [],
            vetoSlugs: [],
            householdAvoided: [],
            maxCookMinutes: 60,
            intent: .faster,
            currentUserId: owner.userId
        )
        try expect(faster.allSatisfy { $0.minutes < current.totalMinutes }, "faster")
    }

    private static func assertGrocerySync() throws {
        let earlier = Date(timeIntervalSince1970: 100)
        let later = Date(timeIntervalSince1970: 200)
        let local = HouseholdGroceryCompletion(itemKey: "milk|l", isChecked: true, updatedAt: later, updatedBy: "a", revision: 2, baseRevision: 1)
        let server = HouseholdGroceryCompletion(itemKey: "milk|l", isChecked: false, updatedAt: earlier, updatedBy: "b", revision: 4, baseRevision: 4)
        let merged = GroceryCompletionSync.merge(local: local, server: server)
        try expect(merged.isChecked == false && merged.revision == 4, "higher server revision wins")
        let sameRevisionLocal = HouseholdGroceryCompletion(itemKey: "milk|l", isChecked: true, updatedAt: later, updatedBy: "a", revision: 3, baseRevision: 2)
        let sameRevisionServer = HouseholdGroceryCompletion(itemKey: "milk|l", isChecked: false, updatedAt: earlier, updatedBy: "b", revision: 3, baseRevision: 3)
        let laterWins = GroceryCompletionSync.merge(local: sameRevisionLocal, server: sameRevisionServer)
        try expect(laterWins.isChecked == true, "later timestamp on equal revision")
        let tieLocal = HouseholdGroceryCompletion(itemKey: "yogurt|kg", isChecked: false, updatedAt: earlier, updatedBy: "a", revision: 1, baseRevision: 1)
        let tieServer = HouseholdGroceryCompletion(itemKey: "yogurt|kg", isChecked: true, updatedAt: earlier, updatedBy: "b", revision: 1, baseRevision: 1)
        try expect(GroceryCompletionSync.merge(local: tieLocal, server: tieServer).isChecked, "tie adopts server")
    }

    private static func assertTwoMemberScore() throws {
        let lovedChicken = candidate("sis", score: 40, protein: "poultry")
        let disliked = candidate("mantar", score: 90, ingredientIds: ["mushroom"])
        let fresh = candidate("yeni", score: 70, protein: "legume", cuisine: "TR", category: "stew")
        let owner = MemberTaste(userId: "a", displayName: "Berkay", memories: [
            "sis": loved("sis"),
        ], dislikedIngredientIds: [])
        let partner = MemberTaste(userId: "b", displayName: "Ayşe", memories: [
            "sis": loved("sis"),
        ], dislikedIngredientIds: ["mushroom"])
        let memory = [
            HouseholdMemorySignal(
                recipeSlug: "sis",
                togetherCooked: 5,
                bothLiked: 4,
                splitReaction: 0,
                vetoCount: 0,
                selectedCount: 5,
                replacedCount: 0,
                skippedCount: 0,
                revision: 2,
                baseRevision: 2
            ),
        ]
        try expect(
            HouseholdRecommendation.exclusion(for: disliked, tastes: [owner, partner], vetoSlugs: [], householdAvoided: [], maxCookMinutes: 60) == .strongPersonalDislike,
            "partner dislike"
        )
        let vetoed = HouseholdRecommendation.exclusion(
            for: lovedChicken,
            tastes: [owner, partner],
            vetoSlugs: ["sis"],
            householdAvoided: [],
            maxCookMinutes: 60
        )
        try expect(vetoed == .currentHouseholdVeto, "current veto excludes a favorite")
        let sis = HouseholdRecommendation.score(lovedChicken, tastes: [owner, partner], memory: memory, anchors: [], preferredCategories: [], preferredProteins: [])
        let yeni = HouseholdRecommendation.score(fresh, tastes: [owner, partner], memory: [], anchors: [], preferredCategories: [], preferredProteins: [])
        try expect(sis > yeni, "shared favorite outranks discovery")
        let slugs = HouseholdPlanner.slugs(
            candidates: [lovedChicken, disliked, fresh, candidate("asla", score: 100)],
            evenings: 2,
            dayOffsets: [0, 1],
            maxCookMinutes: 60,
            weekdayCap: nil,
            tastes: [
                owner,
                MemberTaste(
                    userId: "b",
                    displayName: "Ayşe",
                    memories: [
                        "sis": loved("sis"),
                        "asla": MealMemorySnapshot(recipeID: "asla", neverAgain: true),
                    ],
                    dislikedIngredientIds: ["mushroom"]
                ),
            ],
            memory: memory,
            vetoSlugs: [],
            householdAvoided: []
        )
        try expect(slugs.first == "sis", "planner leads with compatibility")
        try expect(!slugs.contains("asla") && !slugs.contains("mantar"), "exclusions stay out")
    }

    private static func assertServerWinsSameMeal() throws {
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let owner = HouseholdUser(id: "owner", displayName: "Berkay", createdAt: now)
        let partner = HouseholdUser(id: "partner", displayName: "Ayşe", createdAt: now)
        var base = try joined(owner: owner, partner: partner, now: now)
        let mealId = UUID(uuidString: "CCCCCCCC-CCCC-CCCC-CCCC-CCCCCCCCCCCC")!
        try HouseholdReducer.installPlan(
            snapshot: &base,
            drafts: [HouseholdMealDraft(dayOffset: 0, recipeSlug: "tavuk", title: "Tavuk", recipeOwnerUserId: nil)],
            weekStart: now,
            actor: owner,
            now: now,
            mealIds: [mealId]
        )
        HouseholdReducer.markSynced(&base)
        var local = base
        var server = base
        try HouseholdReducer.replaceMeal(
            snapshot: &local,
            mealId: mealId,
            slug: "kofte",
            title: "Köfte",
            recipeOwnerUserId: nil,
            actor: owner,
            now: now.addingTimeInterval(10)
        )
        try HouseholdReducer.setReaction(
            snapshot: &server,
            mealId: mealId,
            user: partner,
            reaction: .veto,
            now: now.addingTimeInterval(20)
        )
        HouseholdReducer.markSynced(&server)
        let merged = HouseholdConflictResolver.merge(local: local, server: server)
        try expect(merged.plan?.meals.first?.recipeSlug == "tavuk", "server meal stays")
        try expect(merged.plan?.meals.first?.reactions.contains { $0.reaction == .veto } == true, "server veto kept")
    }

    private static func assertDifferentMealsMerge() throws {
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let owner = HouseholdUser(id: "owner", displayName: "Berkay", createdAt: now)
        let partner = HouseholdUser(id: "partner", displayName: "Ayşe", createdAt: now)
        var base = try joined(owner: owner, partner: partner, now: now)
        let monday = UUID(uuidString: "DDDDDDDD-DDDD-DDDD-DDDD-DDDDDDDDDDDD")!
        let wednesday = UUID(uuidString: "EEEEEEEE-EEEE-EEEE-EEEE-EEEEEEEEEEEE")!
        try HouseholdReducer.installPlan(
            snapshot: &base,
            drafts: [
                HouseholdMealDraft(dayOffset: 0, recipeSlug: "tavuk", title: "Tavuk", recipeOwnerUserId: nil),
                HouseholdMealDraft(dayOffset: 2, recipeSlug: "beyti", title: "Beyti", recipeOwnerUserId: nil),
            ],
            weekStart: now,
            actor: owner,
            now: now,
            mealIds: [monday, wednesday]
        )
        HouseholdReducer.markSynced(&base)
        var local = base
        var server = base
        try HouseholdReducer.replaceMeal(
            snapshot: &local,
            mealId: monday,
            slug: "kofte",
            title: "Köfte",
            recipeOwnerUserId: nil,
            actor: owner,
            now: now.addingTimeInterval(5)
        )
        try HouseholdReducer.setReaction(
            snapshot: &server,
            mealId: wednesday,
            user: partner,
            reaction: .veto,
            now: now.addingTimeInterval(5)
        )
        HouseholdReducer.markSynced(&server)
        let merged = HouseholdConflictResolver.merge(local: local, server: server)
        let meals = Dictionary(uniqueKeysWithValues: (merged.plan?.meals ?? []).map { ($0.id, $0) })
        try expect(meals[monday]?.recipeSlug == "kofte", "local replacement kept")
        try expect(meals[wednesday]?.status == .vetoed, "server veto kept")
    }

    private static func assertRecipeOwnership() throws {
        let projection = HouseholdRecipeProjection(
            slug: "annemin-makarna",
            ownerUserId: "owner",
            title: "Annemin Makarna Tarifi",
            totalMinutes: 30,
            ingredientIds: ["pasta"],
            protein: "dairy",
            category: "pasta",
            cuisine: "TR",
            diets: [],
            isReadyToCook: true,
            revision: 1,
            baseRevision: 0
        )
        try expect(HouseholdRecipeAccess.visibleForPlanning([projection]).count == 1, "visible")
        try expect(!HouseholdRecipeAccess.copiesIntoPersonalCollection(projection, viewerId: "partner"), "no copy")
        try expect(HouseholdRecipeAccess.isOwnedByViewer(projection, viewerId: "owner"), "owner")
        try expect(!HouseholdRecipeAccess.isOwnedByViewer(projection, viewerId: "partner"), "partner does not own")
        var snapshot = HouseholdSnapshot.empty(now: Date(timeIntervalSince1970: 10))
        HouseholdReducer.publishRecipes(snapshot: &snapshot, projections: [projection], ownerId: "owner")
        try expect(snapshot.recipeProjections.first?.ownerUserId == "owner", "publish keeps owner")
    }

    private static func assertNotifications() throws {
        let now = Date(timeIntervalSince1970: 50)
        let veto = HouseholdActivity(id: UUID(), householdId: UUID(), actorId: "a", actorName: "Ayşe", kind: .veto, mealTitle: "Beyti", detail: "Veto", createdAt: now)
        let push = HouseholdNotificationPolicy.make(activity: veto, recipientUserId: "b")
        try expect(push?.kind == .veto, "veto push")
        try expect(push?.body.contains("Beyti") == true, "meal in body")
        try expect(HouseholdNotificationPolicy.make(activity: veto, recipientUserId: "a") == nil, "no self push")
        let okay = HouseholdActivity(id: UUID(), householdId: UUID(), actorId: "a", actorName: "Ayşe", kind: .okay, mealTitle: "Köfte", detail: "Olur", createdAt: now)
        try expect(HouseholdNotificationPolicy.make(activity: okay, recipientUserId: "b") == nil, "okay is not a push")
        let grocery = HouseholdActivity(id: UUID(), householdId: UUID(), actorId: "a", actorName: "Ayşe", kind: .groceryChecked, mealTitle: "Süt", detail: "Alındı", createdAt: now)
        try expect(HouseholdNotificationPolicy.make(activity: grocery, recipientUserId: "b") == nil, "grocery is not a push")
        let review = HouseholdActivity(id: UUID(), householdId: UUID(), actorId: "a", actorName: "Berkay", kind: .planGenerated, mealTitle: "Bu hafta", detail: "", createdAt: now)
        try expect(HouseholdNotificationPolicy.make(activity: review, recipientUserId: "b")?.kind == .planReview, "review")
        let replacement = HouseholdActivity(id: UUID(), householdId: UUID(), actorId: "a", actorName: "Berkay", kind: .replacement, mealTitle: "Köfte", detail: "", createdAt: now)
        try expect(HouseholdNotificationPolicy.make(activity: replacement, recipientUserId: "b")?.kind == .replacement, "replacement")
        let finalized = HouseholdActivity(id: UUID(), householdId: UUID(), actorId: "a", actorName: "Berkay", kind: .planFinalized, mealTitle: "Bu hafta", detail: "", createdAt: now)
        try expect(HouseholdNotificationPolicy.make(activity: finalized, recipientUserId: "b")?.kind == .planFinalized, "finalized")
    }

    private static func assertPlanStatus() throws {
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let owner = HouseholdUser(id: "owner", displayName: "Berkay", createdAt: now)
        let partner = HouseholdUser(id: "partner", displayName: "Ayşe", createdAt: now)
        var snapshot = try joined(owner: owner, partner: partner, now: now)
        let mealId = UUID()
        try HouseholdReducer.installPlan(
            snapshot: &snapshot,
            drafts: [HouseholdMealDraft(dayOffset: 0, recipeSlug: "corba", title: "Çorba", recipeOwnerUserId: owner.id)],
            weekStart: now,
            actor: owner,
            now: now,
            mealIds: [mealId]
        )
        try expect(snapshot.plan?.status == .draft, "draft before reactions")
        try HouseholdReducer.setReaction(snapshot: &snapshot, mealId: mealId, user: owner, reaction: .want, now: now)
        try expect(snapshot.plan?.status == .draft, "still waiting")
        try HouseholdReducer.setReaction(snapshot: &snapshot, mealId: mealId, user: partner, reaction: .okay, now: now)
        try expect(snapshot.plan?.status == .ready, "ready")
        try HouseholdReducer.finalize(snapshot: &snapshot, actor: owner, now: now)
        try expect(snapshot.plan?.isFinalized == true, "finalized")
        try expect(snapshot.activities.contains { $0.kind == .planFinalized }, "history")
    }

    private static func assertReplacementLog() throws {
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let owner = HouseholdUser(id: "owner", displayName: "Ada", createdAt: now)
        var snapshot = try HouseholdReducer.createHousehold(user: owner, name: "Ev", now: now)
        try HouseholdReducer.installPlan(
            snapshot: &snapshot,
            drafts: [HouseholdMealDraft(dayOffset: 0, recipeSlug: "menemen", title: "Menemen", recipeOwnerUserId: nil)],
            weekStart: now,
            actor: owner,
            now: now
        )
        guard let mealId = snapshot.plan?.meals.first?.id else { throw CheckError("meal") }
        try HouseholdReducer.setReaction(snapshot: &snapshot, mealId: mealId, user: owner, reaction: .want, now: now)
        try HouseholdReducer.setReaction(
            snapshot: &snapshot,
            mealId: mealId,
            user: owner,
            reaction: .okay,
            now: now.addingTimeInterval(20)
        )
        let collapsed = snapshot.activities.filter { HouseholdActivityCopy.isReaction($0.kind) }
        try expect(collapsed.count == 1, "rapid repeat collapsed")
        try expect(collapsed.first?.kind == .okay, "latest vote kept")
        try expect(collapsed.first?.detail == "Olur", "latest label kept")
        try HouseholdReducer.setReaction(
            snapshot: &snapshot,
            mealId: mealId,
            user: owner,
            reaction: .veto,
            now: now.addingTimeInterval(90)
        )
        let later = snapshot.activities.filter { HouseholdActivityCopy.isReaction($0.kind) }
        try expect(later.count == 2, "later vote stays")
        try HouseholdReducer.replaceMeal(
            snapshot: &snapshot,
            mealId: mealId,
            slug: "kofte",
            title: "Köfte",
            recipeOwnerUserId: nil,
            actor: owner,
            now: now.addingTimeInterval(120)
        )
        guard let logged = snapshot.activities.first(where: { $0.kind == .replacement }) else {
            throw CheckError("replacement row")
        }
        let line = HouseholdActivityCopy.summary(kind: logged.kind, mealTitle: logged.mealTitle, detail: logged.detail)
        try expect(line == "Menemen yerine Köfte geldi", "old and new titles")
        try expect(logged.mealTitle == "Köfte", "new title stays on the row")
        let legacy = HouseholdActivityCopy.summary(kind: .replacement, mealTitle: "Menemen", detail: "Yerine Menemen geldi")
        try expect(legacy == "Menemen · Yerine Menemen geldi", "old rows stay readable")
    }

    private static func assertTwoMemberBoardSync() throws {
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let adaUser = HouseholdUser(id: "ada", displayName: "Ada", createdAt: now)
        let beaUser = HouseholdUser(id: "bea", displayName: "Bea", createdAt: now)
        var ada = try joined(owner: adaUser, partner: beaUser, now: now)
        let monday = UUID(uuidString: "BBBBBBBB-BBBB-4BBB-8BBB-BBBBBBBBBBBB")!
        let wednesday = UUID(uuidString: "CCCCCCCC-CCCC-4CCC-8CCC-CCCCCCCCCCCC")!
        try HouseholdReducer.installPlan(
            snapshot: &ada,
            drafts: [
                HouseholdMealDraft(dayOffset: 0, recipeSlug: "corba", title: "Çorba", recipeOwnerUserId: nil),
                HouseholdMealDraft(dayOffset: 2, recipeSlug: "not-a-real-recipe", title: "Bilinmeyen", recipeOwnerUserId: nil),
            ],
            weekStart: now,
            actor: adaUser,
            now: now,
            mealIds: [monday, wednesday]
        )
        var bea = ada
        bea.plan = nil
        bea.activities = []
        let created = boardWire(from: ada)
        HouseholdBoardMerge.apply(plans: created.plans, activity: created.activity, to: &bea, now: now)
        try expect(bea.plan?.meals.map(\.dayOffset) == [0, 2], "shared days")
        try expect(bea.plan?.meals.map(\.recipeSlug) == ["corba", "not-a-real-recipe"], "unknown slug is kept")
        try expect(bea.plan?.meals.map(\.title) == ["Çorba", "Bilinmeyen"], "shared titles")
        try expect(bea.plan?.meals.map(\.status) == ada.plan?.meals.map(\.status), "shared status")

        try HouseholdReducer.replaceMeal(
            snapshot: &ada,
            mealId: monday,
            slug: "kofte",
            title: "Köfte",
            recipeOwnerUserId: nil,
            actor: adaUser,
            now: now.addingTimeInterval(60)
        )
        let replaced = boardWire(from: ada)
        HouseholdBoardMerge.apply(plans: replaced.plans, activity: replaced.activity, to: &bea, now: now.addingTimeInterval(60))
        let mondayMeal = bea.plan?.meals.first { $0.id == monday }
        try expect(mondayMeal?.recipeSlug == "kofte", "replacement slug")
        try expect(mondayMeal?.title == "Köfte", "replacement title")
        let logged = bea.activities.first { $0.kind == .replacement }
        try expect(logged?.detail == "Çorba yerine Köfte geldi", "replacement sentence")
        let optimistic = HouseholdActivity(
            id: UUID(),
            householdId: bea.household?.id ?? UUID(),
            actorId: adaUser.id,
            actorName: "Ada",
            kind: .replacement,
            mealTitle: "Köfte",
            detail: "Çorba yerine Köfte geldi",
            createdAt: now.addingTimeInterval(30)
        )
        bea.activities.insert(optimistic, at: 0)
        HouseholdBoardMerge.apply(plans: replaced.plans, activity: replaced.activity, to: &bea, now: now.addingTimeInterval(90))
        try expect(bea.activities.filter { $0.kind == .replacement }.count == 1, "replacement log is not duplicated")

        try HouseholdReducer.setReaction(snapshot: &ada, mealId: wednesday, user: beaUser, reaction: .want, now: now.addingTimeInterval(40))
        try HouseholdReducer.setReaction(snapshot: &ada, mealId: wednesday, user: adaUser, reaction: .okay, now: now.addingTimeInterval(50))
        try HouseholdReducer.markCooked(snapshot: &ada, mealId: monday, actor: adaUser, now: now.addingTimeInterval(120), cooked: true)
        try HouseholdReducer.markSkipped(snapshot: &ada, mealId: wednesday, actor: beaUser, now: now.addingTimeInterval(130))
        let states = boardWire(from: ada)
        HouseholdBoardMerge.apply(plans: states.plans, activity: states.activity, to: &bea, now: now.addingTimeInterval(130))
        try expect(bea.plan?.meals.first { $0.id == monday }?.status == .cooked, "cooked syncs")
        try expect(bea.plan?.meals.first { $0.id == wednesday }?.status == .skipped, "skipped syncs")
        try expect(bea.plan?.meals.first { $0.id == wednesday }?.reactions.contains { $0.reaction == .want } == true, "want syncs")
        try expect(bea.plan?.meals.first { $0.id == wednesday }?.reactions.contains { $0.reaction == .okay } == true, "okay syncs")
        try expect(bea.activities.contains { $0.kind == .mealCooked }, "cooked karar")
        try expect(bea.activities.contains { $0.kind == .mealSkipped }, "skipped karar")

        guard var queued = bea.plan, let index = queued.meals.firstIndex(where: { $0.id == wednesday }) else {
            throw CheckError("queued meal")
        }
        let base = queued.meals[index].revision
        queued.meals[index].recipeSlug = "taslak"
        queued.meals[index].title = "Taslak"
        queued.meals[index].revision = base + 1
        bea.plan = queued
        let pending = PendingBoardEdit(entityType: "meal", entityId: wednesday.uuidString, baseRevision: base, status: "pending")
        HouseholdBoardMerge.apply(plans: states.plans, activity: [], to: &bea, pending: [pending], now: now.addingTimeInterval(200))
        try expect(bea.plan?.meals.first { $0.id == wednesday }?.recipeSlug == "taslak", "outbox keeps the local dish")

        var newer = states
        guard let mealIndex = newer.plans[0].meals.firstIndex(where: { $0.id == wednesday }) else {
            throw CheckError("wednesday wire")
        }
        newer.plans[0].meals[mealIndex].recipeSlug = "pilav"
        newer.plans[0].meals[mealIndex].title = "Pilav"
        newer.plans[0].meals[mealIndex].revision = base + 4
        newer.plans[0].revision = (bea.plan?.revision ?? 0) + 4
        HouseholdBoardMerge.apply(plans: newer.plans, activity: [], to: &bea, pending: [pending], now: now.addingTimeInterval(220))
        try expect(bea.plan?.meals.first { $0.id == wednesday }?.recipeSlug == "pilav", "newer remote wins over the outbox")
        try expect(bea.plan?.meals.first { $0.id == wednesday }?.title == "Pilav", "newer remote title")

        if var rejectedPlan = bea.plan, let rejectedIndex = rejectedPlan.meals.firstIndex(where: { $0.id == wednesday }) {
            rejectedPlan.meals[rejectedIndex].recipeSlug = "taslak"
            rejectedPlan.meals[rejectedIndex].title = "Taslak"
            rejectedPlan.meals[rejectedIndex].revision += 1
            rejectedPlan.revision += 1
            bea.plan = rejectedPlan
            let rejected = PendingBoardEdit(entityType: "plan", entityId: rejectedPlan.id.uuidString, baseRevision: states.plans[0].revision, status: "requiresResolution")
            HouseholdBoardMerge.apply(plans: states.plans, activity: [], to: &bea, pending: [rejected], now: now.addingTimeInterval(240))
            try expect(bea.plan?.meals.first { $0.id == wednesday }?.recipeSlug == "not-a-real-recipe", "rejected rebuild yields to the server")
        }

        var synced = bea
        if var plan = synced.plan {
            plan.baseRevision = plan.revision
            synced.plan = plan
        }
        HouseholdBoardMerge.apply(plans: [], activity: [], to: &synced, now: now)
        try expect(synced.plan == nil, "empty board clears a synced plan")
        var unsent = ada
        unsent.plan?.baseRevision = 0
        unsent.plan?.revision = 1
        HouseholdBoardMerge.apply(plans: [], activity: [], to: &unsent, now: now)
        try expect(unsent.plan != nil, "empty board keeps an unsent plan")

        let future = ISO8601DateFormatter().string(from: now.addingTimeInterval(3_600))
        let skewed = BoardActivityWire(
            id: UUID(),
            actorAccountId: adaUser.id,
            actorName: "Ada",
            kind: "veto",
            mealTitle: "Pilav",
            detail: "Bu hafta olmaz",
            createdAt: future
        )
        let unknown = BoardActivityWire(
            id: UUID(),
            actorAccountId: adaUser.id,
            actorName: "Ada",
            kind: "not-a-kind",
            mealTitle: "Pilav",
            detail: "yok",
            createdAt: future
        )
        let beforeSkew = bea.activities.count
        HouseholdBoardMerge.apply(plans: bea.plan.map { [boardPlan($0)] } ?? [], activity: [skewed, unknown], to: &bea, now: now)
        try expect(bea.activities.contains { $0.id == skewed.id }, "future server time is kept")
        try expect(!bea.activities.contains { $0.detail == "yok" }, "unknown activity kind is ignored")
        HouseholdBoardMerge.apply(plans: bea.plan.map { [boardPlan($0)] } ?? [], activity: [skewed, unknown], to: &bea, now: now)
        try expect(bea.activities.filter { $0.id == skewed.id }.count == 1, "skewed row is not duplicated")
        try expect(bea.activities.count == beforeSkew + 1, "one new karar")

        let raw = """
        {"id":"\(monday.uuidString)","dayOffset":0,"recipeSlug":"kofte","title":"Köfte","status":"cooked","revision":3,"reactions":[]}
        """
        let decoded = try JSONDecoder().decode(BoardMealWire.self, from: Data(raw.utf8))
        try expect(decoded.recipeSlug == "kofte", "meal wire decodes")
        try expect(!HouseholdSyncClock.shouldAdvanceLastSyncedAt(serverConfirmed: false, pendingOutboxCount: 0), "failed sync does not move the clock")
        try expect(!HouseholdSyncClock.shouldAdvanceLastSyncedAt(serverConfirmed: true, pendingOutboxCount: 2), "queued edits do not move the clock")
        try expect(HouseholdSyncClock.shouldAdvanceLastSyncedAt(serverConfirmed: true, pendingOutboxCount: 0), "clear outbox moves the clock")
        var acknowledged = ada
        if var plan = acknowledged.plan {
            plan.baseRevision = 0
            acknowledged.plan = plan
            var server = boardPlan(plan)
            server.revision = plan.revision
            HouseholdBoardMerge.acknowledge(server, to: &acknowledged, now: now)
            try expect(acknowledged.plan?.baseRevision == plan.revision, "ack stores the server revision")
            try expect(acknowledged.plan?.meals.map(\.recipeSlug) == plan.meals.map(\.recipeSlug), "ack keeps the local week")
        }
        try expect(HouseholdPreferencePrompt.offersRebuild(changed: true, hasActiveSharedWeek: true), "changed week offers rebuild")
        try expect(!HouseholdPreferencePrompt.offersRebuild(changed: false, hasActiveSharedWeek: true), "same preferences stay quiet")
        try expect(!HouseholdPreferencePrompt.offersRebuild(changed: true, hasActiveSharedWeek: false), "no active week stays quiet")
    }

    private static func boardWire(from snapshot: HouseholdSnapshot) -> (plans: [BoardPlanWire], activity: [BoardActivityWire]) {
        let plans = snapshot.plan.map { [boardPlan($0)] } ?? []
        let activity = snapshot.activities.map { row in
            BoardActivityWire(
                id: row.id,
                actorAccountId: row.actorId,
                actorName: row.actorName,
                kind: row.kind.rawValue,
                mealTitle: row.mealTitle,
                detail: row.detail,
                createdAt: ISO8601DateFormatter().string(from: row.createdAt)
            )
        }
        return (plans, activity)
    }

    private static func boardPlan(_ plan: SharedMealPlan) -> BoardPlanWire {
        BoardPlanWire(
            id: plan.id,
            weekStart: BoardClock.civilString(plan.weekStart),
            status: plan.status.rawValue,
            isFinalized: plan.isFinalized,
            revision: plan.revision,
            meals: plan.meals.map { meal in
                BoardMealWire(
                    id: meal.id,
                    dayOffset: meal.dayOffset,
                    recipeSlug: meal.recipeSlug,
                    title: meal.title,
                    status: meal.status.rawValue,
                    revision: meal.revision,
                    reactions: meal.reactions.map {
                        BoardReactionWire(id: $0.id, accountId: $0.userId, reaction: $0.reaction.rawValue, revision: $0.revision)
                    },
                    cookedAt: meal.cookedAt.map { ISO8601DateFormatter().string(from: $0) },
                    replacedAt: meal.replacedAt.map { ISO8601DateFormatter().string(from: $0) },
                    skippedAt: meal.skippedAt.map { ISO8601DateFormatter().string(from: $0) }
                )
            }
        )
    }

    private static func joined(owner: HouseholdUser, partner: HouseholdUser, now: Date) throws -> HouseholdSnapshot {
        var snapshot = try HouseholdReducer.createHousehold(user: owner, name: "Ev", now: now)
        let invite = try HouseholdReducer.createInvite(snapshot: &snapshot, user: owner, now: now, seed: 99)
        try HouseholdReducer.acceptInvite(snapshot: &snapshot, user: partner, code: invite.inviteCode, now: now)
        return snapshot
    }

    private static func taste(_ user: HouseholdUser, loved slugs: [String]) -> MemberTaste {
        var memories: [String: MealMemorySnapshot] = [:]
        for slug in slugs { memories[slug] = loved(slug) }
        return MemberTaste(userId: user.id, displayName: user.displayName, memories: memories, dislikedIngredientIds: [])
    }

    private static func loved(_ slug: String) -> MealMemorySnapshot {
        MealMemorySnapshot(recipeID: slug, lovedCount: 1, latestRating: .loved, isFavorite: true)
    }

    private static func candidate(
        _ slug: String,
        score: Int = 50,
        minutes: Int = 30,
        protein: String = "poultry",
        ingredientIds: Set<String> = [],
        cuisine: String = "TR",
        category: String = "skillet"
    ) -> PickerCandidate {
        PickerCandidate(
            slug: slug,
            totalMinutes: minutes,
            trDogfoodScore: score,
            ingredientIds: ingredientIds,
            rating: nil,
            cuisine: cuisine,
            category: category,
            tags: [],
            protein: protein
        )
    }

    private static func assertUniqueMemberInitials() throws {
        try expect(MemberInitials.labels(for: ["Berkay", "Berra"]) == ["B", "Be"], "Berkay keeps B, Berra becomes Be")
        try expect(MemberInitials.labels(for: ["Berra", "Berkay"]) == ["B", "Be"], "the first name keeps the short form")
        try expect(MemberInitials.labels(for: ["Ali", "Ayşe", "Ahmet"]) == ["A", "Ay", "Ah"], "three shared prefixes stay distinct")
        try expect(MemberInitials.labels(for: ["Ali", "Ali"]) == ["A", "Al"], "identical names grow")
        try expect(MemberInitials.labels(for: ["  ", "Berkay"]) == ["?", "B"], "a blank name is a question mark")
        try expect(MemberInitials.labels(for: ["ışık"]) == ["I"] || MemberInitials.labels(for: ["ışık"]) == ["İ"], "a single name still shortens")
        let eight = ["Ada", "Bea", "Cem", "Deniz", "Ece", "Ferhat", "Gül", "Hakan"]
        let labels = MemberInitials.labels(for: eight)
        try expect(labels.count == 8 && Set(labels).count == 8, "eight names stay distinct")
    }

    private static func assertMemberLimitUpToEight() throws {
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let owner = HouseholdUser(id: "owner", displayName: "Ada", createdAt: now)
        var snapshot = try HouseholdReducer.createHousehold(user: owner, name: "Ev", now: now)
        try expect(snapshot.effectiveMemberLimit == 2, "a new home starts at two")
        let names = ["Bea", "Cem", "Deniz", "Ece", "Ferhat", "Gül", "Hakan"]
        try expectThrows(HouseholdError.householdFull) {
            _ = try HouseholdReducer.createInvite(snapshot: &snapshot, user: owner, now: now, seed: 1)
            try HouseholdReducer.acceptInvite(
                snapshot: &snapshot,
                user: HouseholdUser(id: "bea", displayName: "Bea", createdAt: now),
                code: snapshot.invites[0].inviteCode,
                now: now
            )
            _ = try HouseholdReducer.createInvite(snapshot: &snapshot, user: owner, now: now, seed: 2)
        }
        try expectThrows(HouseholdError.notOwner) {
            try HouseholdReducer.setMemberLimit(snapshot: &snapshot, userId: "bea", limit: 8, now: now)
        }
        try HouseholdReducer.setMemberLimit(snapshot: &snapshot, userId: owner.id, limit: 8, now: now)
        try expect(snapshot.effectiveMemberLimit == 8, "owner can raise the cap to eight")
        for (index, name) in names.dropFirst().enumerated() {
            let invite = try HouseholdReducer.createInvite(snapshot: &snapshot, user: owner, now: now, seed: UInt64(index + 3))
            try HouseholdReducer.acceptInvite(
                snapshot: &snapshot,
                user: HouseholdUser(id: name.lowercased(), displayName: name, createdAt: now),
                code: invite.inviteCode,
                now: now.addingTimeInterval(TimeInterval(index + 1))
            )
        }
        try expect(snapshot.members.count == 8, "eight members fit")
        try expect(HouseholdWeekCopy.headline(members: snapshot.members).hasPrefix("Ada + Bea + "), "a large home keeps two names and a count")
        try expectThrows(HouseholdError.householdFull) {
            _ = try HouseholdReducer.createInvite(snapshot: &snapshot, user: owner, now: now, seed: 99)
        }
        try expectThrows(HouseholdError.memberLimitTooLow) {
            try HouseholdReducer.setMemberLimit(snapshot: &snapshot, userId: owner.id, limit: 4, now: now)
        }
        let rows = (0..<8).map { memberRow("m\($0)", avoided: $0 == 3 ? ["soğan"] : [], minutes: 20 + $0) }
        let merged = HouseholdMemberPreferenceMerge.merge(rows, memberIds: rows.map(\.userId))
        try expect(merged.contributors.count == 8 && merged.maxCookMinutes == 20 && merged.avoidedIngredients == Set(["soğan"]), "eight preference rows still merge")
        try expect(HouseholdConflict.label(reactions: [], memberIds: snapshot.members.map(\.userId)) == .unsure, "waiting still covers every member")
        try expect(HouseholdCompatibilityLabel.greatMatch.title == "Herkes için uyumlu", "match copy is not a pair")
    }

    private static func expect(_ condition: Bool, _ message: String) throws {
        if !condition { throw CheckError(message) }
    }

    private static func expectThrows(_ expected: HouseholdError, _ body: () throws -> Void) throws {
        do {
            try body()
            throw CheckError("expected \(expected)")
        } catch let error as HouseholdError {
            if error != expected { throw CheckError("expected \(expected) got \(error)") }
        }
    }
}

private struct CheckError: Error, CustomStringConvertible {
    var description: String
    init(_ description: String) { self.description = description }
}
