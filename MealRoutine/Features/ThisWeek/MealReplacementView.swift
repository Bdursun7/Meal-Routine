import SwiftData
import SwiftUI

struct MealReplacementSheet: View {
    var mealID: UUID
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Query private var weeks: [PlanWeek]
    @Query private var recipes: [Recipe]
    @Query private var feedback: [RecipeFeedback]
    @Query private var prefs: [UserPrefs]
    @Query private var memories: [MealMemory]
    @State private var chips: Set<ReplacementChip> = []
    @State private var householdIntent: HouseholdReplacementIntent = .bothWillLike
    @State private var household = HouseholdSession.shared
    @State private var errorMessage: String?
    @State private var isWorking = false

    var body: some View {
        let board = ReplacementPresenter.board(
            mealID: mealID,
            chips: chips,
            weeks: weeks,
            recipes: recipes,
            feedback: feedback,
            prefs: prefs,
            memories: memories
        )
        let sharedChoices = householdChoices()
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.cardGap) {
                    Text("Bunun yerine ne istersin?")
                        .font(.title3.bold())
                        .foregroundStyle(Theme.textCharcoal)
                        .fixedSize(horizontal: false, vertical: true)
                    if !board.currentName.isEmpty {
                        Text(board.currentName)
                            .font(.subheadline)
                            .foregroundStyle(Theme.secondaryText)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if household.isHouseholdMode {
                        householdFilters
                        choiceList(sharedChoices)
                    } else {
                        soloFilters
                        choiceList(board.choices)
                    }
                }
                .padding(Theme.screenPadding)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .background(Theme.bgCream)
            .navigationTitle("Değiştir")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Kapat") { dismiss() }
                        .accessibilityHint("Değiştirme listesini kapatır")
                }
            }
            .alert("Değiştirilemedi", isPresented: alertIsPresented) {
                Button("Tamam", role: .cancel) {}
            } message: {
                Text(errorMessage ?? "")
            }
        }
        .tint(Theme.accent)
        .mealAppearance()
        .presentationDetents([.medium, .large])
        .presentationBackground(Theme.canvas)
    }

    private var alertIsPresented: Binding<Bool> {
        Binding(
            get: { errorMessage != nil },
            set: { isPresented in
                if !isPresented { errorMessage = nil }
            }
        )
    }

    private var householdFilters: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(HouseholdReplacementIntent.allCases) { intent in
                    FilterChip(
                        title: intent.title,
                        isSelected: householdIntent == intent,
                        hint: "Ev halkı için alternatifleri süzer"
                    ) {
                        householdIntent = intent
                    }
                }
            }
            .padding(.vertical, 4)
        }
    }

    private var soloFilters: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(ReplacementChip.allCases) { chip in
                    FilterChip(
                        title: chip.title,
                        isSelected: chips.contains(chip),
                        hint: "Bu akşamın alternatiflerini süzer"
                    ) {
                        chips = MealReplacement.toggled(chips, chip)
                    }
                }
            }
            .padding(.vertical, 4)
        }
    }

    private func choiceList(_ choices: [ReplacementChoicePresentation]) -> some View {
        Group {
            if choices.isEmpty {
                Text("Bu filtreye uyan tarif kalmadı. Çipleri gevşet.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 8)
            } else {
                VStack(spacing: 12) {
                    ForEach(choices) { choice in
                        Button {
                            commit(choice.slug)
                        } label: {
                            ReplacementChoiceRow(choice: choice)
                        }
                        .buttonStyle(.plain)
                        .disabled(isWorking)
                        .accessibilityLabel("\(choice.name), \(choice.minutes) dakika. \(choice.reason)")
                        .accessibilityHint("Yalnızca bu akşamın tarifini bununla değiştirir")
                    }
                }
                .padding(.top, 4)
            }
        }
    }

    private func householdChoices() -> [ReplacementChoicePresentation] {
        guard household.isHouseholdMode, let current = currentCandidate() else { return [] }
        let ratings = FeedbackIndex.latestRatings(in: feedback)
        let catalog = HouseholdPlanBridge.candidates(
            recipes: recipes,
            ratings: ratings,
            projections: household.snapshot.recipeProjections
        )
        let memoryMap = Dictionary(memories.map { ($0.recipeSlug, $0.snapshot) }, uniquingKeysWith: { first, _ in first })
        let storedPrefs = prefs.min { $0.createdAt < $1.createdAt }
        let userId = household.account?.id ?? ""
        var tastes = [
            MemberTaste(
                userId: userId,
                displayName: household.account.map(HouseholdReducer.displayName) ?? "Sen",
                memories: memoryMap,
                dislikedIngredientIds: Set(storedPrefs?.dislikedIngredientIds ?? [])
            ),
        ]
        tastes.append(contentsOf: household.snapshot.tasteProjections.filter { $0.userId != userId }.map(MemberTasteProjectionBuilder.taste(from:)))
        let vetoes = Set((household.snapshot.plan?.meals ?? []).filter { HouseholdConflict.needsDecision($0.reactions) }.map(\.recipeSlug))
        let names = Dictionary(recipes.map { ($0.slug, $0) }, uniquingKeysWith: { first, _ in first })
        return HouseholdReplacement.choices(
            catalog: catalog,
            current: current,
            tastes: tastes,
            memory: household.snapshot.memory,
            vetoSlugs: vetoes,
            householdAvoided: Set(household.snapshot.preference?.avoidedIngredients ?? []),
            maxCookMinutes: storedPrefs?.maxCookMinutes ?? 60,
            intent: householdIntent,
            currentUserId: userId,
            blockedSlugs: Set(
                (weeks.first { WeekCalendar.isSameDay($0.weekStart, WeekCalendar.weekStart(containing: .now)) }?.meals ?? [])
                    .map(\.recipeSlug)
            )
        ).map { choice in
            let recipe = names[choice.slug]
            let title = recipe?.displayName ?? household.snapshot.recipeProjections.first { $0.slug == choice.slug }?.title ?? choice.slug
            return ReplacementChoicePresentation(
                slug: choice.slug,
                name: title,
                minutes: choice.minutes,
                difficultyTitle: DifficultyLabel.turkish(recipe?.difficulty ?? ""),
                categoryTitle: "",
                reason: choice.reason,
                photoURL: recipe?.photoURL ?? "",
                photoAuthor: recipe?.photoAuthor ?? "",
                photoLicense: recipe?.photoLicense ?? "",
                localImagePath: recipe?.sourceImagePath ?? ""
            )
        }
    }

    private func currentCandidate() -> PickerCandidate? {
        let week = weeks.first { week in
            week.meals.contains { $0.uuid == mealID }
        }
        guard let meal = week?.meals.first(where: { $0.uuid == mealID }) else { return nil }
        let ratings = FeedbackIndex.latestRatings(in: feedback)
        return HouseholdPlanBridge.candidates(
            recipes: recipes,
            ratings: ratings,
            projections: household.snapshot.recipeProjections
        ).first { $0.slug == meal.recipeSlug }
    }

    private func commit(_ slug: String) {
        guard !isWorking else { return }
        isWorking = true
        defer { isWorking = false }
        do {
            let reason = household.isHouseholdMode ? householdIntent.title : chips.map(\.title).sorted().joined(separator: ", ")
            do {
                try WeekPlanService.replaceMeal(uuid: mealID, with: slug, reason: reason, in: modelContext)
            } catch {
                guard household.isHouseholdMode, let projection = household.snapshot.recipeProjections.first(where: { $0.slug == slug }) else {
                    throw error
                }
                try HouseholdPlanBridge.assignSharedSlug(
                    mealID: mealID,
                    slug: slug,
                    title: projection.title,
                    in: modelContext
                )
            }
            household.noteReplacement(mealID: mealID, slug: slug, in: modelContext)
            try GroceryListService.rebuild(in: modelContext)
            try HouseholdPlanBridge.applyGrocery(household.snapshot, in: modelContext)
            let intent = chips.count == 1 ? (chips.first?.rawValue ?? "open") : (chips.isEmpty ? "open" : "mixed")
            Analytics.track(.smartReplacementUsed, properties: ["intent": intent])
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

private struct ReplacementChoiceRow: View {
    var choice: ReplacementChoicePresentation
    @State private var isPhotoShown = false

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            RecipePhotoView(
                urlString: choice.photoURL,
                author: choice.photoAuthor,
                license: choice.photoLicense,
                layout: .plate,
                localImagePath: choice.localImagePath,
                isPhotoShown: $isPhotoShown
            )
            VStack(alignment: .leading, spacing: 4) {
                Text(choice.name)
                    .font(.headline)
                    .foregroundStyle(Theme.textCharcoal)
                    .fixedSize(horizontal: false, vertical: true)
                Label("\(choice.minutes) dk", systemImage: "clock")
                    .font(.footnote)
                    .foregroundStyle(Theme.secondaryText)
                if !choice.reason.isEmpty {
                    Text(choice.reason)
                        .font(.footnote)
                        .foregroundStyle(Theme.accent)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if isPhotoShown {
                    RecipePhotoCreditText(
                        urlString: choice.photoURL,
                        author: choice.photoAuthor,
                        license: choice.photoLicense,
                        style: .compact,
                        omitBundledCredit: true
                    )
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Theme.secondaryText)
                .accessibilityHidden(true)
        }
        .padding(12)
        .background(Theme.cardSurface)
        .clipShape(RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
        .shadow(color: Theme.cardShadow, radius: 8, y: 3)
    }
}
