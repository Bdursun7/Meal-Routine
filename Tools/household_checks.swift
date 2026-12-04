import Foundation

private func checkPlanKeys() {
    let dictionary = IngredientDictionary(entries: [
        IngredientEntry(id: "tomato", name: "Domates", synonyms: ["İri domates"], sourceIds: ["tomatoes"]),
        IngredientEntry(id: "cherry-tomato", name: "Cherry domates", sourceIds: []),
    ])
    let canonical = HouseholdGroceryKey.make(
        ingredientId: "tomatoes", unit: "adet", isManual: false, uuid: UUID(), dictionary: dictionary
    )
    if canonical != "tomato|piece" {
        fputs("FAIL plan sync key \(canonical)\n", stderr)
        exit(1)
    }
    if !HouseholdGroceryKey.samePlanIdentity("tomatoes|piece", "tomato|piece", dictionary: dictionary) {
        fputs("FAIL legacy tomatoes key should match tomato\n", stderr)
        exit(1)
    }
    if HouseholdGroceryKey.samePlanIdentity("cherry-tomato|piece", "tomato|piece", dictionary: dictionary) {
        fputs("FAIL cherry-tomato must stay separate\n", stderr)
        exit(1)
    }
    if HouseholdGroceryKey.samePlanIdentity("pantry-auto:tomato|unit:piece", "tomato|piece", dictionary: dictionary) {
        fputs("FAIL pantry shortfall must not match the plan key\n", stderr)
        exit(1)
    }
    let manual = UUID()
    if HouseholdGroceryKey.make(ingredientId: "tomato", unit: "piece", isManual: true, uuid: manual, dictionary: dictionary) != "manual:\(manual.uuidString)" {
        fputs("FAIL typed row keeps manual uuid key\n", stderr)
        exit(1)
    }
    let shortfall = "pantry-auto:tomato|unit:piece"
    if HouseholdGroceryKey.make(ingredientId: shortfall, unit: "piece", isManual: true, uuid: UUID(), dictionary: dictionary) != shortfall {
        fputs("FAIL shortfall check must keep the server key\n", stderr)
        exit(1)
    }
    if !HouseholdGroceryPreserve.survivesWeekRebuild(ingredientId: shortfall, isManual: true)
        || !HouseholdGroceryPreserve.survivesWeekRebuild(ingredientId: "pantry-cook:meal:tomato|unit:piece", isManual: false)
        || !HouseholdGroceryPreserve.survivesWeekRebuild(ingredientId: "manual:\(manual.uuidString)", isManual: true)
        || HouseholdGroceryPreserve.survivesWeekRebuild(ingredientId: "tomato", isManual: false) {
        fputs("FAIL week rebuild must keep extras and drop plan rows\n", stderr)
        exit(1)
    }
    let wireID = "aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa"
    let materialized = SharedGroceryMaterializer.rows(from: [
        SharedGroceryWire(id: wireID, itemKey: shortfall, quantity: 0.6, unit: "kg", lineSource: "shortfall", isChecked: true, revision: 2),
        SharedGroceryWire(id: wireID, itemKey: "tomato|piece", quantity: 2, unit: nil, lineSource: nil, isChecked: false, revision: 1),
    ], dictionary: dictionary)
    if materialized.count != 1 || materialized[0].quantity != 0.6 || materialized[0].unit != "kg" || materialized[0].isChecked != true || materialized[0].sourceRaw != "shortfall" {
        fputs("FAIL shared shortfall must materialize with decimal quantity\n", stderr)
        exit(1)
    }
}

private func checkCookingStepText() {
    let fifteen = StepDurationParser.durations(in: "15 dk dinlendirin")
    if fifteen.count != 1 || fifteen[0].seconds != 15 * 60 || fifteen[0].chipTitle != "15 dk" {
        fputs("FAIL 15 dk\n", stderr)
        exit(1)
    }
    let twenty = StepDurationParser.durations(in: "yaklaşık 20 dakika pişirin")
    if twenty.count != 1 || twenty[0].seconds != 20 * 60 || twenty[0].chipTitle != "20 dk" {
        fputs("FAIL 20 dakika\n", stderr)
        exit(1)
    }
    let hour = StepDurationParser.durations(in: "1 saat bekletin")
    if hour.count != 1 || hour[0].seconds != 3600 || hour[0].chipTitle != "1 saat" {
        fputs("FAIL 1 saat\n", stderr)
        exit(1)
    }
    let mixed = StepDurationParser.durations(in: "1 saat 15 dakika dinlendirin")
    if mixed.count != 1 || mixed[0].seconds != 75 * 60 || mixed[0].chipTitle != "1 sa 15 dk" {
        fputs("FAIL 1 saat 15 dakika -> \(mixed)\n", stderr)
        exit(1)
    }
    let half = StepDurationParser.durations(in: "1,5 saat mayalansın")
    if half.count != 1 || half[0].seconds != 5400 {
        fputs("FAIL 1,5 saat\n", stderr)
        exit(1)
    }
    let tight = StepDurationParser.durations(in: "1 dakika 30 saniye")
    if tight.count != 1 || tight[0].seconds != 90 || tight[0].chipTitle != "1 dk 30 sn" {
        fputs("FAIL 1 dakika 30 saniye -> \(tight)\n", stderr)
        exit(1)
    }
    let oven = StepDurationParser.durations(in: "230°C fırında salça ile kızartın")
    if !oven.isEmpty {
        fputs("FAIL oven text must not invent a timer -> \(oven)\n", stderr)
        exit(1)
    }
    let two = StepDurationParser.durations(in: "Önce 10 dk soteyin. Sonra 2 saat dinlendirin.")
    if two.count != 2 || two[0].seconds != 600 || two[1].seconds != 7200 {
        fputs("FAIL two separate durations -> \(two)\n", stderr)
        exit(1)
    }
    let quarter = StepDurationParser.durations(in: "yarım saat dinlendirin")
    if quarter.count != 1 || quarter[0].seconds != 1800 {
        fputs("FAIL yarım saat\n", stderr)
        exit(1)
    }

    let step = "Ilık suda mayayı eritip un ve tuzla yumuşak bir hamur yoğurun"
    let ingredients = [
        CookingIngredientMention(name: "Su", amount: "1 su bardağı"),
        CookingIngredientMention(name: "Un", amount: "2,5 su bardağı"),
        CookingIngredientMention(name: "Tuz", amount: "1 tatlı kaşığı"),
        CookingIngredientMention(name: "Dana kıyma", amount: "200 g"),
        CookingIngredientMention(name: "Kuru soğan & yeşil biber", amount: "2 adet"),
    ]
    let matched = CookingStepMentions.mentioned(in: step, ingredients: ingredients).map(\.name)
    if matched != ["Su", "Un", "Tuz"] {
        fputs("FAIL step ingredients -> \(matched)\n", stderr)
        exit(1)
    }
    let filling = "Kıyma, ince doğranmış soğan ve biberi harmanlayın"
    let fillingMatch = CookingStepMentions.mentioned(in: filling, ingredients: ingredients).map(\.name)
    if fillingMatch != ["Dana kıyma", "Kuru soğan & yeşil biber"] {
        fputs("FAIL filling ingredients -> \(fillingMatch)\n", stderr)
        exit(1)
    }
    if CookingStepMentions.mentions(name: "Un", in: "Hamuru yoğurun") {
        fputs("FAIL un must not match hamur\n", stderr)
        exit(1)
    }
}

private func checkWeekWizard() {
    func fail(_ message: String) -> Never {
        fputs("FAIL week wizard \(message)\n", stderr)
        exit(1)
    }
    let dictionary = IngredientDictionary(entries: [
        IngredientEntry(id: "tomato", name: "Domates", sourceIds: ["tomatoes"]),
        IngredientEntry(id: "yogurt", name: "Yoğurt", sourceIds: ["yogurt"]),
        IngredientEntry(id: "flour", name: "Un", sourceIds: ["flour"]),
    ])
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? calendar.timeZone
    let now = calendar.date(from: DateComponents(year: 2026, month: 10, day: 7, hour: 12)) ?? Date(timeIntervalSince1970: 0)
    let expiring = [
        PantryPlanningStock(ingredientId: "yogurt", quantity: 1, unit: "piece", dateType: .useBy, dateValue: "2026-10-08"),
        PantryPlanningStock(ingredientId: "tomato", quantity: 2, unit: "piece"),
        PantryPlanningStock(ingredientId: "flour", quantity: 0, unit: "g"),
        PantryPlanningStock(ingredientId: "tomato", quantity: 1, unit: "piece", dateType: .useBy, dateValue: "2026-10-06"),
    ]
    let summary = PantryWizardStockSummary.make(stock: expiring, now: now, calendar: calendar, dictionary: dictionary)
    if summary.availableCount != 2 || summary.expiringCount != 1 {
        fail("pantry count available \(summary.availableCount) expiring \(summary.expiringCount)")
    }
    if WeekWizardRanking.defaultEvenings(saved: 7, cookingDays: []) != 7 {
        fail("saved evenings")
    }
    if WeekWizardRanking.defaultEvenings(saved: 7, cookingDays: [0, 1, 3, 3]) != 3 {
        fail("household cooking days")
    }
    if WeekWizardRanking.dayOffsets(evenings: 3, cookingDays: [0, 2, 4, 5]) != [0, 2, 4] {
        fail("first cooking days")
    }
    if WeekWizardRanking.maxCookMinutes(saved: 90, options: nil) != 90 {
        fail("nil tempo must keep the saved ceiling")
    }
    if WeekWizardRanking.maxCookMinutes(saved: 90, options: WeekWizardOptions(evenings: 3, tempo: .pratik, prioritizePantry: false)) != 30 {
        fail("pratik ceiling")
    }

    func candidate(_ slug: String, minutes: Int, score: Int, ingredients: Set<String>) -> PickerCandidate {
        PickerCandidate(
            slug: slug,
            totalMinutes: minutes,
            trDogfoodScore: score,
            ingredientIds: ingredients,
            rating: nil,
            cuisine: "",
            category: "",
            tags: [],
            protein: ""
        )
    }
    let fast = candidate("fast", minutes: 18, score: 40, ingredients: ["flour"])
    let mid = candidate("mid", minutes: 28, score: 46, ingredients: ["flour"])
    let long = candidate("long", minutes: 70, score: 200, ingredients: ["flour"])
    let tempoPool = [long, mid, fast]
    let pratik = WeekWizardOptions(evenings: 1, tempo: .pratik, prioritizePantry: false)
    let dengeli = WeekWizardOptions(evenings: 1, tempo: .dengeli, prioritizePantry: false)
    let pratikPick = MealRecommender.pick(
        candidates: tempoPool, evenings: 1, maxCookMinutes: 90, dislikedIngredientIds: [], wizard: pratik, now: now, dictionary: dictionary
    )
    let dengeliPick = MealRecommender.pick(
        candidates: tempoPool, evenings: 1, maxCookMinutes: 90, dislikedIngredientIds: [], wizard: dengeli, now: now, dictionary: dictionary
    )
    if pratikPick != ["fast"] {
        fail("pratik should prefer the shorter recipe, got \(pratikPick)")
    }
    if dengeliPick != ["long"] {
        fail("dengeli should keep the saved ceiling and the higher score, got \(dengeliPick)")
    }
    let pratikWeek = MealRecommender.pick(
        candidates: tempoPool, evenings: 3, maxCookMinutes: 90, dislikedIngredientIds: [], wizard: WeekWizardOptions(evenings: 3, tempo: .pratik, prioritizePantry: false), now: now, dictionary: dictionary
    )
    if pratikWeek.contains("long") {
        fail("pratik week included a 70 minute recipe \(pratikWeek)")
    }

    let yogurt = candidate("yogurt", minutes: 25, score: 70, ingredients: ["yogurt"])
    let tomato = candidate("tomato", minutes: 25, score: 70, ingredients: ["tomatoes"])
    let flour = candidate("flour", minutes: 25, score: 70, ingredients: ["flour"])
    let pantryPool = [flour, tomato, yogurt]
    let stock = [
        PantryPlanningStock(ingredientId: "yogurt", quantity: 1, unit: "piece", dateType: .useBy, dateValue: "2026-10-08"),
        PantryPlanningStock(ingredientId: "tomato", quantity: 2, unit: "piece"),
    ]
    let pantryOn = WeekWizardOptions(evenings: 3, tempo: .dengeli, prioritizePantry: true)
    let pantryOff = WeekWizardOptions(evenings: 3, tempo: .dengeli, prioritizePantry: false)
    let ranked = MealRecommender.pick(
        candidates: pantryPool, evenings: 3, maxCookMinutes: 90, dislikedIngredientIds: [], pantryStock: stock, wizard: pantryOn, now: now, calendar: calendar, dictionary: dictionary
    )
    if ranked != ["yogurt", "tomato", "flour"] {
        fail("prioritizePantry order \(ranked)")
    }
    let unranked = MealRecommender.pick(
        candidates: pantryPool, evenings: 3, maxCookMinutes: 90, dislikedIngredientIds: [], pantryStock: stock, wizard: pantryOff, now: now, calendar: calendar, dictionary: dictionary
    )
    if unranked != ["flour", "tomato", "yogurt"] {
        fail("pantry off should ignore stock, got \(unranked)")
    }
    let omitted = MealRecommender.pick(
        candidates: pantryPool, evenings: 3, maxCookMinutes: 90, dislikedIngredientIds: [], pantryStock: stock, now: now, calendar: calendar, dictionary: dictionary
    )
    let explicitNil = MealRecommender.pick(
        candidates: pantryPool, evenings: 3, maxCookMinutes: 90, dislikedIngredientIds: [], pantryStock: stock, wizard: nil, now: now, calendar: calendar, dictionary: dictionary
    )
    if omitted != explicitNil {
        fail("nil wizard changed the legacy pantry rank \(omitted) vs \(explicitNil)")
    }

    let blocked = MealRecommender.pick(
        candidates: pantryPool, evenings: 2, maxCookMinutes: 90, dislikedIngredientIds: ["tomatoes"], pantryStock: stock,
        wizard: WeekWizardOptions(evenings: 2, tempo: .pratik, prioritizePantry: true), now: now, calendar: calendar, dictionary: dictionary
    )
    if blocked.contains("tomato") || blocked.first != "yogurt" {
        fail("disliked tomato stayed eligible \(blocked)")
    }

    let preferences = PlanningPreferences.standard(maxCookMinutes: 90, dislikedIngredientIds: ["tomatoes"])
    let selected = PersonalizedScoringService.select(
        candidates: pantryPool, evenings: 2, preferences: preferences, memories: [:], pantryStock: stock,
        wizard: WeekWizardOptions(evenings: 2, tempo: .pratik, prioritizePantry: true), now: now, calendar: calendar, dictionary: dictionary
    ).slugs
    if selected.contains("tomato") {
        fail("scoring service kept a disliked pantry match \(selected)")
    }
    let tempoSelected = PersonalizedScoringService.select(
        candidates: tempoPool, evenings: 1, preferences: PlanningPreferences.standard(maxCookMinutes: 90), memories: [:],
        wizard: pratik, now: now
    ).slugs
    if tempoSelected != ["fast"] {
        fail("scoring service pratik \(tempoSelected)")
    }
    let dengeliSelected = PersonalizedScoringService.select(
        candidates: tempoPool, evenings: 1, preferences: PlanningPreferences.standard(maxCookMinutes: 90), memories: [:],
        wizard: dengeli, now: now
    ).slugs
    if dengeliSelected != ["long"] {
        fail("scoring service dengeli \(dengeliSelected)")
    }

    let household = HouseholdPlanner.slugs(
        candidates: [tomato, flour],
        evenings: 1,
        dayOffsets: [0],
        maxCookMinutes: 90,
        weekdayCap: nil,
        tastes: [],
        memory: [],
        vetoSlugs: [],
        householdAvoided: ["tomatoes"],
        wizard: WeekWizardOptions(evenings: 1, tempo: .pratik, prioritizePantry: true),
        pantryStock: stock,
        now: now,
        calendar: calendar,
        dictionary: dictionary
    )
    if household.contains("tomato") || household != ["flour"] {
        fail("household avoided leaked through pantry priority \(household)")
    }

    let swapped = WeekWizardDraft.replacing(
        slots: [
            WeekDraftSlot(dayOffset: 0, slug: "fast", isLocked: false),
            WeekDraftSlot(dayOffset: 1, slug: "mid", isLocked: true),
        ],
        dayOffset: 1,
        with: "long"
    )
    if swapped.map(\.slug) != ["fast", "mid"] {
        fail("locked evening changed")
    }
}

private func checkSyncDrainer() async {
    func fail(_ message: String) -> Never {
        fputs("sync drainer: \(message)\n", stderr)
        exit(1)
    }
    let now = Date(timeIntervalSince1970: 1_700_000_000)
    func item(_ name: String) -> SyncWorkItem {
        SyncWorkItem(id: UUID(), entityType: "meal", entityId: name, operationType: "replace", payload: Data(name.utf8), createdAt: now, retryCount: 0, status: .pending)
    }
    let refused = item("refused")
    let busy = item("busy")
    let after = item("after")
    var sent: [String] = []
    let drained = await SyncDrainer.drain(items: [refused, busy, after], online: true, now: now) { work in
        sent.append(work.entityId)
        return work.entityId == "refused" ? .discard : .deferred
    }
    if sent != ["refused", "busy"] { fail("a deferral must stop the rest of the queue, sent \(sent)") }
    if drained.map(\.id) != [refused.id, busy.id, after.id] { fail("order changed") }
    if drained[0].status != .discarded { fail("4xx edit is discarded") }
    if drained[1].status != .pending || drained[1].retryCount != 0 || drained[1].lastAttemptAt != now { fail("deferred edit keeps its budget") }
    if drained[2] != after { fail("untouched edit changed") }

    let pantry = await SyncDrainer.drain(items: [item("pantry")], online: true, now: now) { _ in .rejected }
    if pantry.first?.status != .failed { fail("pantry refusals stay failed for the pantry screen") }

    let retried = await SyncDrainer.drain(items: [item("retry")], online: true, now: now) { _ in .retry }
    if retried.first?.lastAttemptAt != now || retried.first?.retryCount != 1 { fail("retry is stamped with the drain time") }
}

@main
struct HouseholdChecks {
    static func main() async {
        checkPlanKeys()
        checkCookingStepText()
        checkWeekWizard()
        await checkSyncDrainer()
        let failures = HouseholdLogicChecks.runAll()
        if failures.isEmpty {
            print("household checks passed")
        } else {
            for failure in failures {
                fputs("\(failure)\n", stderr)
            }
            exit(1)
        }
    }
}
