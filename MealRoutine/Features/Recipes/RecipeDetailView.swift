import SwiftData
import SwiftUI
import UIKit

/// A neighbor from the warmed catalog index. Detail fetches only its own recipe.
private struct SimilarRecipeLink: Identifiable {
    var slug: String
    var name: String
    var minutes: Int
    var timeIsUnknown: Bool
    var id: String { slug }
}

private struct SimilarRecipeCard: View {
    var name: String
    var minutes: Int
    var timeIsUnknown: Bool
    var servings: Int?
    var photoURL: String
    var localImagePath: String
    var author: String
    var license: String
    @State private var isPhotoShown = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            RecipePhotoView(
                urlString: photoURL,
                author: author,
                license: license,
                layout: .thumbnail,
                localImagePath: localImagePath,
                isPhotoShown: $isPhotoShown
            )
            .frame(maxWidth: .infinity)
            .frame(height: 96)
            .clipped()
            VStack(alignment: .leading, spacing: 4) {
                Text(name)
                    .themeText(.titleMd)
                    .foregroundStyle(Theme.onSurface)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                Text(meta)
                    .themeText(.monoSm)
                    .foregroundStyle(Theme.onSurfaceVariant)
                    .lineLimit(1)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(Theme.surfaceContainerLowest)
        .clipShape(RoundedRectangle(cornerRadius: Theme.radiusXl, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: Theme.radiusXl, style: .continuous)
                .strokeBorder(Theme.outlineVariant.opacity(0.8), lineWidth: 1)
        }
    }

    private var meta: String {
        var parts: [String] = []
        if !timeIsUnknown, minutes > 0 { parts.append("\(minutes) dk") }
        if let servings, servings > 0 { parts.append("\(servings) kişilik") }
        return parts.isEmpty ? " " : parts.joined(separator: " · ")
    }
}

private enum RecipeDetailPanel: Hashable {
    case ingredients
    case steps
}

/// Who the portion stepper on recipe detail writes to.
private struct PortionContext: Equatable {
    var contextID: String
    var persisted: Int
    var mealUUID: UUID?
}

struct RecipeDetailView: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var recipes: [Recipe]
    @Query private var feedback: [RecipeFeedback]
    @Query private var prefs: [UserPrefs]
    @Query private var plannedMeals: [PlannedMeal]
    @Query private var ingredientChecks: [IngredientCheck]
    @Query private var memories: [MealMemory]
    @Query private var pantryItems: [PantryItem]
    @State private var showsImportEditor = false
    @State private var showsDeleteConfirm = false
    @State private var placeMessage: String?

    let route: RecipeRoute
    /// Only Bu Hafta passes true. Tarifler and Profil leave this false, so the cook bar is never built.
    var allowsCookBar = false

    init(route: RecipeRoute, allowsCookBar: Bool = false) {
        self.route = route
        self.allowsCookBar = allowsCookBar
        let slug = route.slug
        _recipes = Query(filter: #Predicate<Recipe> { $0.slug == slug })
        _feedback = Query(filter: #Predicate<RecipeFeedback> { $0.recipeSlug == slug })
        _plannedMeals = Query(filter: #Predicate<PlannedMeal> { $0.recipeSlug == slug })
        _ingredientChecks = Query(filter: #Predicate<IngredientCheck> { $0.recipeSlug == slug })
        _memories = Query(filter: #Predicate<MealMemory> { $0.recipeSlug == slug })
    }

    @State private var viewModel = RecipeDetailViewModel()
    /// Unsaved stepper value. Nil follows the stored count for this context.
    @State private var portionDraft: Int?
    @State private var portionDraftContext: String?
    /// Last count this screen successfully wrote, so a later household save can replace it.
    @State private var lastWrittenServings: Int?
    @State private var lastWrittenContext: String?
    @State private var isHeroPhotoShown = false
    /// Filled after the push animation. Computing these in `body` scans the catalog on the transition.
    @State private var memoryFit: String?
    @State private var similarLinks: [SimilarRecipeLink] = []
    @State private var detailPanel: RecipeDetailPanel = .ingredients
    @State private var showsCookingMode = false
    /// Set by cooking mode's last step. Applied after the cover dismisses so the rating prompt is visible.
    @State private var cookAfterMode = false

    private var recipe: Recipe? {
        recipes.first { $0.slug == route.slug }
    }

    private var currentRating: MealRating? {
        guard let recipe else { return nil }
        return FeedbackIndex.latestRatings(in: feedback)[recipe.slug]
    }

    var body: some View {
        attachAlerts(noticeBehavior(navigationChrome(detailRoot)))
    }

    @ViewBuilder
    private var detailRoot: some View {
        if let recipe {
            content(recipe)
        } else {
            ContentUnavailableView(
                "Tarif bulunamadı",
                systemImage: "questionmark.circle",
                description: Text(route.slug)
            )
        }
    }

    private func navigationChrome<Content: View>(_ root: Content) -> some View {
        root
            .mrLeadingTitle(recipe?.displayName ?? "")
            .toolbar(content: favoriteToolbar)
            .overlay { ratingOverlay }
    }

    @ToolbarContentBuilder
    private func favoriteToolbar() -> some ToolbarContent {
        ToolbarItemGroup(placement: .topBarTrailing) {
            if let recipe, !recipe.isBundledCatalog {
                Menu {
                    if recipe.collectionState == .savedToTry {
                        Button("Tarifi tamamla") { showsImportEditor = true }
                        Button("Sil", role: .destructive) { deletePersonalRecipe() }
                    } else {
                        Button("Düzenle") { showsImportEditor = true }
                        Button("Bu haftaya ekle") { placeOnCurrentWeek(recipe) }
                        Button("Sil", role: .destructive) { showsDeleteConfirm = true }
                    }
                    if RecipeSourceService.publicURL(recipe.sourceURL) != nil {
                        Button("Orijinali aç") { openOriginal(recipe) }
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
                .accessibilityLabel("Tarif işlemleri")
            }
            if recipe != nil {
                dislikeControl(isDisliked: currentRating == .never)
                favoriteHeart(isLoved: currentRating == .loved)
            }
        }
    }

    private var cookSheetIsPresented: Binding<Bool> {
        Binding(
            get: { viewModel.cookStockMealID != nil },
            set: { isPresented in
                if !isPresented { viewModel.declineCookStock() }
            }
        )
    }

    private func cookNeeds(_ recipe: Recipe) -> [PantryCookNeed] {
        let meal = viewModel.cookStockMealID.flatMap { id in plannedMeals.first { $0.uuid == id } } ?? currentWeekCookMeal
        let servings = ActiveServings.resolve(mealServings: meal?.servings, householdSize: prefs.first?.householdSize ?? 1)
        return recipe.ingredients.sorted { $0.sortIndex < $1.sortIndex }.compactMap { line in
            guard let quantity = PortionScaler.scale(
                quantity: line.quantity,
                scaling: line.scaling,
                baseServings: recipe.baseServings,
                householdSize: servings
            ), quantity > 0 else { return nil }
            return PantryCookNeed(ingredientId: line.ingredientId, displayName: line.displayName, quantity: quantity, unit: line.unit)
        }
    }

    private func cookStock(for recipe: Recipe) -> [PantryCookStock] {
        let householdID = HouseholdSession.shared.snapshot.household?.id
        return pantryItems.filter { $0.householdID == householdID }.map { item in
            PantryCookStock(
                id: item.uuid.uuidString.lowercased(),
                ingredientId: item.ingredientID,
                displayName: item.displayName,
                quantity: item.quantity,
                unit: item.unit,
                minimumQuantity: item.minimumQuantity,
                autoAddToGrocery: item.autoAddToGrocery,
                version: item.revision,
                dateType: item.dateType,
                dateValue: item.dateValue,
                location: item.location
            )
        }
    }

    private var ratingOverlay: some View {
        Group {
            if viewModel.isShowingRatingPrompt {
                CookRatingPrompt(
                    currentRating: currentRating,
                    onSave: { rating, reasons in
                        viewModel.saveRating(
                            rating: rating,
                            reasons: reasons,
                            slug: route.slug,
                            in: modelContext
                        )
                    },
                    onCancel: viewModel.cancelRating
                )
                .transition(.opacity.combined(with: .scale(scale: 0.96)))
            }
        }
        .animation(.easeInOut(duration: 0.2), value: viewModel.isShowingRatingPrompt)
        .allowsHitTesting(viewModel.isShowingRatingPrompt)
    }

    private func noticeBehavior<Content: View>(_ root: Content) -> some View {
        root
            .sensoryFeedback(.success, trigger: viewModel.savedNotice?.id) { _, newValue in
                newValue != nil
            }
            .onChange(of: viewModel.savedNotice?.id) { _, newID in
                announceSavedNotice(newID)
            }
            .onChange(of: viewModel.cookNotice) { _, notice in
                if let notice {
                    AccessibilityNotification.Announcement(notice).post()
                }
            }
            .task(id: viewModel.savedNotice?.id) {
                await dismissSavedNoticeAfterDelay()
            }
            .task(id: viewModel.cookNotice) {
                await dismissCookNoticeAfterDelay()
            }
            .onAppear {
                Analytics.track(.recipeOpened)
            }
            .sheet(isPresented: $showsImportEditor) {
                if let recipe {
                    RecipeEditorView(launch: .recipe(recipe.slug))
                }
            }
            .fullScreenCover(isPresented: $showsCookingMode, onDismiss: completeCookingMode) {
                if let recipe {
                    CookingModeView(
                        title: recipe.displayName,
                        steps: cookingSteps(recipe),
                        ingredients: cookingIngredients(recipe),
                        onFinished: { cookAfterMode = true }
                    )
                    .mealAppearance()
                }
            }
            .onChange(of: viewModel.groceryNotice) { _, notice in
                if let notice {
                    AccessibilityNotification.Announcement(notice).post()
                }
            }
            .task(id: viewModel.groceryNotice) {
                guard viewModel.groceryNotice != nil else { return }
                try? await Task.sleep(for: .seconds(3.2))
                guard !Task.isCancelled else { return }
                viewModel.dismissGroceryNotice()
            }
            .sheet(isPresented: cookSheetIsPresented) {
                if let recipe {
                    PantryCookConfirmSheet(
                        needs: cookNeeds(recipe),
                        stock: cookStock(for: recipe),
                        onConfirm: { needs, excluded, splits in
                            viewModel.confirmCookStock(needs: needs, excluded: excluded, splits: splits, in: modelContext)
                        },
                        onDecline: viewModel.declineCookStock,
                        onAddMissing: { shortage in
                            viewModel.addCookShortage(shortage, in: modelContext)
                        }
                    )
                }
            }
            .alert("Tarif silinsin mi?", isPresented: $showsDeleteConfirm) {
                Button("Sil", role: .destructive) { deletePersonalRecipe() }
                Button("Vazgeç", role: .cancel) {}
            } message: {
                Text(deleteMessage)
            }
            .alert("Plan", isPresented: placeMessageIsPresented) {
                Button("Tamam", role: .cancel) {}
            } message: {
                Text(placeMessage ?? "")
            }
            .task(id: recipe?.slug) {
                guard let recipe else { return }
                await Task.yield()
                guard !Task.isCancelled else { return }
                memoryFit = fitReason(recipe)
                similarLinks = similarRecipes(to: recipe)
            }
            .modifier(DiscoverySelectionTracker(sectionID: route.discoverySectionID))
            .onChange(of: portionContext) { _, newContext in
                clearPortionDraftIfSaved(newContext)
            }
    }

    private func attachAlerts<Content: View>(_ root: Content) -> some View {
        root
            .alert("Kaydedilemedi", isPresented: alertIsPresented) {
                Button("Tamam", role: .cancel) {}
            } message: {
                Text(viewModel.errorMessage ?? "")
            }
            .alert("Kaydedildi", isPresented: portionStatusIsPresented) {
                Button("Tamam", role: .cancel) {}
            } message: {
                Text(viewModel.portionStatusMessage ?? "")
            }
    }

    private func announceSavedNotice(_ newID: UUID?) {
        guard newID != nil, let notice = viewModel.savedNotice else { return }
        AccessibilityNotification.Announcement(notice.message).post()
    }

    private func dismissSavedNoticeAfterDelay() async {
        guard viewModel.savedNotice != nil else { return }
        try? await Task.sleep(for: .seconds(3.2))
        guard !Task.isCancelled else { return }
        viewModel.dismissSavedNotice()
    }

    private func dismissCookNoticeAfterDelay() async {
        guard viewModel.cookNotice != nil else { return }
        try? await Task.sleep(for: .seconds(3.2))
        guard !Task.isCancelled else { return }
        viewModel.dismissCookNotice()
    }

    private func clearPortionDraftIfSaved(_ newContext: PortionContext) {
        let draftMatchesWrite = portionDraft == lastWrittenServings || portionDraft == newContext.persisted
        guard portionDraftContext == newContext.contextID,
              lastWrittenContext == newContext.contextID,
              draftMatchesWrite
        else { return }
        portionDraft = nil
        portionDraftContext = nil
    }

    private var householdSize: Int {
        let stored = prefs.min { $0.createdAt < $1.createdAt }?.householdSize ?? 2
        return HouseholdSizeLimits.clamped(stored)
    }

    private var portionContext: PortionContext {
        if let mealUUID = route.plannedMealUUID,
           let meal = plannedMeals.first(where: { $0.uuid == mealUUID }) {
            return PortionContext(
                contextID: mealUUID.uuidString,
                persisted: ActiveServings.resolve(
                    mealServings: meal.servings,
                    householdSize: householdSize
                ),
                mealUUID: mealUUID
            )
        }
        return PortionContext(
            contextID: "household",
            persisted: householdSize,
            mealUUID: nil
        )
    }

    /// Servings the ingredient list is showing. The stepper can move this before save.
    private var activeServings: Int {
        if portionDraftContext == portionContext.contextID, let portionDraft {
            return portionDraft
        }
        return portionContext.persisted
    }

    private var servingsBinding: Binding<Int> {
        Binding(
            get: { activeServings },
            set: { newValue in
                portionDraftContext = portionContext.contextID
                portionDraft = HouseholdSizeLimits.clamped(newValue)
            }
        )
    }

    private var alertIsPresented: Binding<Bool> {
        Binding(
            get: { viewModel.errorMessage != nil },
            set: { isPresented in
                if !isPresented { viewModel.errorMessage = nil }
            }
        )
    }

    private var portionStatusIsPresented: Binding<Bool> {
        Binding(
            get: { viewModel.portionStatusMessage != nil },
            set: { isPresented in
                if !isPresented { viewModel.portionStatusMessage = nil }
            }
        )
    }

    /// The evening opened from Bu Hafta, and only if it still belongs to this week.
    /// A previous week's cooked copy of the same recipe does not count.
    private var currentWeekCookMeal: PlannedMeal? {
        let now = Date.now
        return plannedMeals.first { meal in
            meal.uuid == route.plannedMealUUID
                && CookBarGate.showsCookBar(
                    allowsCookBar: allowsCookBar,
                    plannedMealID: route.plannedMealUUID,
                    mealWeekStart: meal.week?.weekStart,
                    now: now
                )
        }
    }

    private var showsCookAction: Bool {
        currentWeekCookMeal != nil
    }

    @ViewBuilder
    private func content(_ recipe: Recipe) -> some View {
        if !recipe.isBundledCatalog && recipe.collectionState == .savedToTry {
            savedToTryContent(recipe)
        } else {
            VStack(spacing: 0) {
                ScrollView {
                    detailStack(recipe)
                        .padding(.bottom, Theme.gutterXL)
                }
                .scrollDismissesKeyboard(.interactively)
                actionBar(recipe)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background(Theme.background)
        }
    }

    private func savedToTryContent(_ recipe: Recipe) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                recipeHero(recipe)
                MRCard {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Kaynak")
                            .themeText(.titleMd)
                            .foregroundStyle(Theme.onSurface)
                        Text(RecipeSourceService.displayName(
                            platform: recipe.sourcePlatform ?? .unknown,
                            sourceTitle: recipe.sourceTitle,
                            url: recipe.sourceURL
                        ))
                        .themeText(.bodyMd)
                        .foregroundStyle(Theme.onSurface)
                        if let savedAt = recipe.savedAt {
                            Text(savedAt.formatted(date: .abbreviated, time: .omitted))
                                .themeText(.bodySm)
                                .foregroundStyle(Theme.onSurfaceVariant)
                        }
                        Text(recipe.collectionState.title)
                            .themeText(.labelLg)
                            .foregroundStyle(Theme.primary)
                        if let url = RecipeSourceService.publicURL(recipe.sourceURL) {
                            Link("Orijinali aç", destination: url)
                                .simultaneousGesture(TapGesture().onEnded { trackOriginal(recipe) })
                        }
                    }
                }
                Button("Tarifi tamamla") { showsImportEditor = true }
                    .buttonStyle(.mr(.primary, expands: true))
                Button("Sil", role: .destructive) { deletePersonalRecipe() }
                    .buttonStyle(.mr(.destructive, expands: true))
            }
            .padding(Theme.pageMargin)
            .padding(.bottom, Theme.gutterXL)
        }
        .background(Theme.background)
    }

    private func detailStack(_ recipe: Recipe) -> some View {
        let pantry = pantrySummary(recipe)
        let steps = recipe.steps.sorted { $0.sortIndex < $1.sortIndex }
        return VStack(alignment: .leading, spacing: 20) {
            recipeHero(recipe)
            summaryCard(recipe, pantry: pantry.match)
            if !recipe.userNotes.isEmpty {
                notesCard(recipe.userNotes)
            }
            sourceCard(recipe)
            memoryCard(recipe)
            portionCard(recipe)
            MRSegmentedControl(
                items: [RecipeDetailPanel.ingredients, .steps],
                selection: $detailPanel,
                accessibilityLabel: "Tarif bölümü"
            ) { panel in
                switch panel {
                case .ingredients: "Malzemeler (\(recipe.ingredients.count))"
                case .steps: "Adımlar (\(steps.count))"
                }
            }
            .padding(.horizontal, Theme.pageMargin)
            switch detailPanel {
            case .ingredients:
                ingredientPanel(recipe, pantry: pantry)
            case .steps:
                stepsPanel(steps)
            }
            if !similarLinks.isEmpty {
                similarSection
            }
        }
    }

    private func placeOnCurrentWeek(_ recipe: Recipe) {
        do {
            try WeekPlanService.placeImportedRecipe(slug: recipe.slug, in: modelContext)
            placeMessage = "Bu haftanın bir akşamına eklendi."
        } catch {
            placeMessage = error.localizedDescription
        }
    }

    private func deletePersonalRecipe() {
        guard let recipe else { return }
        do {
            try RecipeCollectionService.delete(recipe, in: modelContext)
        } catch {
            viewModel.errorMessage = error.localizedDescription
        }
    }

    private func openOriginal(_ recipe: Recipe) {
        trackOriginal(recipe)
        if let url = RecipeSourceService.publicURL(recipe.sourceURL) {
            UIApplication.shared.open(url)
        }
    }

    private func trackOriginal(_ recipe: Recipe) {
        Analytics.track(.recipeOpenedOriginal, properties: [
            "origin": recipe.origin.rawValue,
            "platform": recipe.sourcePlatform?.rawValue ?? "unknown",
            "state": recipe.collectionState.rawValue,
        ])
    }

    private var deleteMessage: String {
        let cooked = (memories.first?.timesCooked ?? 0) > 0
        if cooked {
            return "Pişirme geçmişi durur. Gelecek plan ve market listesinden çıkar. Eski haftalarda adı görünmeye devam eder."
        }
        return "Tarif koleksiyondan silinir. Gelecek plan ve market listesine girmez."
    }

    private var placeMessageIsPresented: Binding<Bool> {
        Binding(
            get: { placeMessage != nil },
            set: { isPresented in
                if !isPresented { placeMessage = nil }
            }
        )
    }

    private func fitReason(_ recipe: Recipe) -> String? {
        guard let index = CatalogIndexCache.cachedIndex() else { return nil }
        guard let candidate = index.bySlug[recipe.slug] else { return nil }
        let map = Dictionary(memories.map { ($0.recipeSlug, $0.snapshot) }, uniquingKeysWith: { first, _ in first })
        let taste = PersonalizedScoringService.profile(memories: map, bySlug: index.bySlug)
        guard taste.dataPointCount > 0 else { return nil }
        return RecommendationReasonService.personalReason(
            for: candidate,
            memory: map[recipe.slug],
            profile: taste,
            catalogBySlug: index.bySlug
        )
    }

    private func similarRecipes(to recipe: Recipe) -> [SimilarRecipeLink] {
        guard let index = CatalogIndexCache.cachedIndex() else { return [] }
        guard let current = index.bySlug[recipe.slug] else { return [] }
        let catalog = index.candidates
        let disliked = Set(prefs.min { $0.createdAt < $1.createdAt }?.dislikedIngredientIds ?? [])
        let map = Dictionary(memories.map { ($0.recipeSlug, $0.snapshot) }, uniquingKeysWith: { first, _ in first })
        return catalog.filter { candidate in
            candidate.slug != current.slug
                && candidate.rating != .never
                && map[candidate.slug]?.neverAgain != true
                && candidate.ingredientIds.isDisjoint(with: disliked)
                && sharesKitchen(candidate, current)
        }
        .sorted { $0.slug < $1.slug }
        .prefix(4)
        .map { item in
            SimilarRecipeLink(
                slug: item.slug,
                name: index.displayNames[item.slug] ?? item.slug,
                minutes: item.totalMinutes,
                timeIsUnknown: item.timeIsUnknown
            )
        }
    }

    private func sharesKitchen(_ lhs: PickerCandidate, _ rhs: PickerCandidate) -> Bool {
        if !lhs.protein.isEmpty, lhs.protein == rhs.protein { return true }
        let left = lhs.category.trimmingCharacters(in: .whitespacesAndNewlines)
        let right = rhs.category.trimmingCharacters(in: .whitespacesAndNewlines)
        if !left.isEmpty, left.caseInsensitiveCompare(right) == .orderedSame { return true }
        return !lhs.tags.isEmpty && !lhs.tags.isDisjoint(with: rhs.tags)
    }

    private func memoryDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "tr_TR")
        formatter.dateStyle = .medium
        formatter.timeStyle = .none
        return formatter.string(from: date)
    }

    private var portionStepper: some View {
        Stepper(value: servingsBinding, in: HouseholdSizeLimits.range) {
            Text(portionContext.mealUUID == nil
                 ? "Ev halkı: \(activeServings) kişi"
                 : "Bu akşam: \(activeServings) kişi")
        }
        .accessibilityLabel("Porsiyon \(activeServings) kişi")
        .recipeDetailRow()
    }

    private var savePortionButton: some View {
        Button("Porsiyonu kaydet", action: savePortionDraft)
            .buttonStyle(.bordered)
            .tint(Theme.accent)
            .accessibilityHint(portionContext.mealUUID == nil
                ? "Ev halkını kaydeder, bu haftanın akşamlarını aynı sayıya çeker ve market listesini günceller"
                : "Bu akşamın porsiyonunu kaydeder ve market listesini günceller")
            .recipeDetailRow()
    }

    private func savePortionDraft() {
        let saved = activeServings
        let contextID = portionContext.contextID
        viewModel.savePortions(
            servings: saved,
            mealUUID: portionContext.mealUUID,
            in: modelContext
        )
        guard viewModel.errorMessage == nil else { return }
        lastWrittenContext = contextID
        lastWrittenServings = saved
        portionDraftContext = contextID
        portionDraft = saved
    }

    /// Evening this screen cooks and shops for. A route without a meal still
    /// finds the current week's copy of the recipe, so checks reach Market.
    private var cookTarget: PlannedMeal? {
        if let mealUUID = route.plannedMealUUID {
            return plannedMeals.first { $0.uuid == mealUUID }
        }
        let start = WeekCalendar.weekStart(containing: AppClock.now)
        return plannedMeals.first { meal in
            meal.recipeSlug == route.slug
                && meal.week.map { WeekCalendar.isSameDay($0.weekStart, start) } == true
        }
    }

    private var isCurrentMealCooked: Bool {
        currentWeekCookMeal?.cookedAt != nil
    }

    private func storedCheck(for line: IngredientLine) -> IngredientCheck? {
        let mealID = cookTarget?.uuid
        return ingredientChecks.first { check in
            check.ingredientId == line.ingredientId
                && check.sortIndex == line.sortIndex
                && check.recipeSlug == route.slug
                && check.mealUUID == mealID
        }
    }

    private func ingredientRow(
        _ line: IngredientLine,
        baseServings: Int,
        onHand: Set<String> = [],
        showsPantry: Bool = false
    ) -> some View {
        let quantity = PortionScaler.scale(
            quantity: line.quantity,
            scaling: line.scaling,
            baseServings: baseServings,
            householdSize: activeServings
        )
        let stored = storedCheck(for: line)
        let isChecked = GroceryCoverage.stillCovers(
            isChecked: stored?.isChecked == true,
            coveredQuantity: stored?.coveredQuantity,
            coveredUnit: stored?.unit ?? line.unit,
            quantity: quantity,
            unit: line.unit
        )
        let amount = KitchenQuantity.format(quantity: quantity, unit: line.unit, purpose: .cooking)
        let inPantry = showsPantry && PantryCatalogMatch.holds(line.ingredientId, onHand: onHand)
        let missing = showsPantry && !inPantry && IngredientDictionary.shared.canonicalId(line.ingredientId) != nil
        return Button {
            viewModel.setIngredientChecked(
                isChecked: !isChecked,
                mealUUID: cookTarget?.uuid,
                recipeSlug: route.slug,
                ingredientId: line.ingredientId,
                sortIndex: line.sortIndex,
                quantity: quantity,
                unit: line.unit,
                in: modelContext
            )
        } label: {
            HStack(alignment: .center, spacing: 12) {
                MealCheckBox(isChecked: isChecked)
                    .frame(minWidth: 44, minHeight: 44)
                VStack(alignment: .leading, spacing: 2) {
                    Text(line.displayName)
                        .themeText(.bodyMd)
                        .strikethrough(isChecked)
                        .foregroundStyle(isChecked ? Theme.onSurfaceVariant : Theme.onSurface)
                    if !line.displayNote.isEmpty {
                        Text(line.displayNote)
                            .themeText(.bodySm)
                            .foregroundStyle(Theme.onSurfaceVariant)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Text(amount)
                    .themeText(.monoMd)
                    .foregroundStyle(missing ? Theme.primary : Theme.onSurfaceVariant)
                if inPantry {
                    Circle()
                        .fill(Theme.success)
                        .frame(width: 8, height: 8)
                        .accessibilityLabel("Kilerde var")
                } else if missing {
                    Text("Eksik")
                        .themeText(.labelSm)
                        .foregroundStyle(Theme.onPrimaryContainer)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2)
                        .background(Theme.primaryContainer, in: Capsule())
                }
            }
            .padding(.horizontal, Theme.gutterSM)
            .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .sensoryFeedback(.selection, trigger: isChecked)
        .accessibilityLabel("\(line.displayName), \(amount)")
        .accessibilityAddTraits(isChecked ? .isSelected : [])
        .accessibilityHint(isChecked ? "İşareti kaldırır" : "Malzemeyi işaretler")
    }

    private func portionFootnote(baseServings: Int) -> String {
        let base = max(baseServings, 1)
        let amounts = "Tarif \(base) kişilik yazılmış. Miktarlar \(activeServings) kişiye göre."
        let scope = portionContext.mealUUID == nil
            ? "Market, Porsiyonu kaydet deyince bu haftanın her akşamıyla birlikte güncellenir."
            : "Market, Porsiyonu kaydet deyince bu akşam için güncellenir. Ev halkı aynı kalır."
        return "\(amounts) \(scope)"
    }

    /// Full-bleed photo, then the credit, then the title card. The credit stays under the photo.
    private func recipeHero(_ recipe: Recipe) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            ZStack(alignment: .bottomLeading) {
                RecipePhotoView(
                    urlString: recipe.photoURL,
                    author: recipe.photoAuthor,
                    license: recipe.photoLicense,
                    layout: .hero,
                    localImagePath: recipe.sourceImagePath,
                    isPhotoShown: $isHeroPhotoShown
                )
                Text("\(CategoryLabel.turkish(recipe.unitoolsCategory)) · \(RegionLabel.turkish(recipe.country))")
                    .themeText(.labelSm)
                    .foregroundStyle(Theme.onSurface)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Theme.surfaceContainerLowest.opacity(0.95), in: Capsule())
                    .padding(Theme.pageMargin)
            }
            heroCredit(recipe)
                .padding(.horizontal, Theme.pageMargin)
        }
    }

    private func heroCredit(_ recipe: Recipe) -> some View {
        let photoCredit: String? = {
            guard isHeroPhotoShown,
                  let credit = RecipePhoto.visibleCredit(urlString: recipe.photoURL, author: recipe.photoAuthor, license: recipe.photoLicense),
                  credit != RecipePhoto.bundledCredit else { return nil }
            return credit
        }()
        let recipeLine = Attribution.recipeLine(provider: recipe.sourceProvider, attribution: recipe.sourceAttribution)
        let showsRecipeLine = recipeLine != Attribution.mealRoutine
        return VStack(alignment: .leading, spacing: 2) {
            if let photoCredit {
                Text(photoCredit)
            }
            if showsRecipeLine {
                Text(recipeLine)
            }
        }
        .themeText(.bodySm)
        .foregroundStyle(Theme.onSurfaceVariant)
        .multilineTextAlignment(.leading)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .textSelection(.enabled)
        .accessibilityElement(children: .combine)
    }

    private func summaryCard(_ recipe: Recipe, pantry: PantryCatalogMatch) -> some View {
        MRCard {
            VStack(alignment: .leading, spacing: Theme.gutterMD) {
                HStack(alignment: .top, spacing: Theme.gutterMD) {
                    Text(recipe.displayName)
                        .themeText(.displayLgMobile)
                        .foregroundStyle(Theme.onSurface)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityAddTraits(.isHeader)
                    if let currentRating {
                        ratingBadge(currentRating)
                    }
                }
                metaPills(recipe)
                if let pantryTitle = pantry.title {
                    MRBadge(title: pantryTitle, tone: .pantryMatch)
                        .accessibilityIdentifier("recipe.pantry.match")
                }
                if !recipe.displaySummary.isEmpty {
                    Text(recipe.displaySummary)
                        .themeText(.bodyMd)
                        .foregroundStyle(Theme.onSurfaceVariant)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if !recipe.diets.isEmpty {
                    Text(recipe.diets.map(DietLabel.turkish).joined(separator: " · "))
                        .themeText(.bodySm)
                        .foregroundStyle(Theme.onSurfaceVariant)
                }
                if currentRating != nil {
                    Button("Puanı değiştir", action: viewModel.presentRatingChange)
                        .themeText(.labelSm)
                        .foregroundStyle(Theme.primary)
                        .accessibilityHint("Puan penceresini açar")
                }
            }
        }
        .padding(.horizontal, Theme.pageMargin)
    }

    private func ratingBadge(_ rating: MealRating) -> some View {
        let background: Color
        let foreground: Color
        switch rating {
        case .loved:
            background = Theme.secondaryContainer
            foreground = Theme.onSecondaryContainer
        case .okay:
            background = Theme.primaryContainer
            foreground = Theme.onPrimaryContainer
        case .never:
            background = Theme.errorContainer
            foreground = Theme.onErrorContainer
        }
        return Label(rating.title, systemImage: rating.systemImage)
            .themeText(.labelSm)
            .foregroundStyle(foreground)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(background, in: Capsule())
            .accessibilityLabel("Mevcut puan: \(rating.title)")
    }

    private func metaPills(_ recipe: Recipe) -> some View {
        FlowLayout(spacing: 8) {
            if recipe.timeIsUnknown {
                metaPill(symbol: "clock", text: "Süre yok", mono: true)
            } else if recipe.prepMinutes <= 0 && recipe.cookMinutes <= 0 {
                metaPill(
                    symbol: "clock",
                    text: recipe.totalMinutes > 0 ? "\(recipe.totalMinutes) dk" : "Süre yok",
                    mono: true
                )
            } else {
                if recipe.prepMinutes > 0 {
                    metaPill(symbol: "clock", text: "Hazırlık \(recipe.prepMinutes) dk", mono: true)
                }
                if recipe.cookMinutes > 0 {
                    metaPill(symbol: "flame", text: "Pişirme \(recipe.cookMinutes) dk", mono: true)
                }
            }
            metaPill(
                symbol: "person.2",
                text: recipe.servingsUnspecified ? "Porsiyon yok" : "\(activeServings) kişilik",
                mono: true
            )
            if !recipe.difficulty.isEmpty {
                metaPill(symbol: "chart.bar", text: DifficultyLabel.turkish(recipe.difficulty), mono: false)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func metaPill(symbol: String, text: String, mono: Bool) -> some View {
        HStack(spacing: 6) {
            Image(systemName: symbol)
                .font(.system(size: 14, weight: .semibold))
                .accessibilityHidden(true)
            Text(text)
                .themeText(mono ? .monoSm : .labelSm)
                .lineLimit(1)
        }
        .foregroundStyle(Theme.onPrimaryContainer)
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(Theme.primaryContainer, in: Capsule())
    }

    private func notesCard(_ notes: String) -> some View {
        MRCard {
            VStack(alignment: .leading, spacing: 6) {
                Text("Notun")
                    .themeText(.labelSm)
                    .foregroundStyle(Theme.onSurfaceVariant)
                Text(notes)
                    .themeText(.bodyMd)
                    .foregroundStyle(Theme.onSurface)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.horizontal, Theme.pageMargin)
    }

    @ViewBuilder
    private func sourceCard(_ recipe: Recipe) -> some View {
        if !recipe.isBundledCatalog {
            let badges = RecipeCollectionLabels.badges(for: recipe)
            let recipeLine = Attribution.recipeLine(provider: recipe.sourceProvider, attribution: recipe.sourceAttribution)
            let showsRecipeLine = recipeLine != Attribution.mealRoutine
            if !badges.isEmpty || showsRecipeLine || RecipeSourceService.publicURL(recipe.sourceURL) != nil {
                MRCard {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Kaynak")
                            .themeText(.titleMd)
                            .foregroundStyle(Theme.onSurface)
                        if !badges.isEmpty {
                            Text(badges.joined(separator: " · "))
                                .themeText(.labelLg)
                                .foregroundStyle(Theme.primary)
                        }
                        if showsRecipeLine {
                            Text(recipeLine)
                                .themeText(.bodySm)
                                .foregroundStyle(Theme.onSurfaceVariant)
                        }
                        if let url = RecipeSourceService.publicURL(recipe.sourceURL) {
                            Link("Orijinali aç", destination: url)
                                .simultaneousGesture(TapGesture().onEnded { trackOriginal(recipe) })
                        }
                    }
                }
                .padding(.horizontal, Theme.pageMargin)
            }
        }
    }

    @ViewBuilder
    private func memoryCard(_ recipe: Recipe) -> some View {
        let snapshot = memories.first { $0.recipeSlug == recipe.slug }?.snapshot
        let cooked = snapshot?.timesCooked ?? 0
        let reason = memoryFit
        if cooked > 0 || snapshot?.lastCookedAt != nil || reason != nil {
            MRCard {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Yemek hafızan")
                        .themeText(.titleMd)
                        .foregroundStyle(Theme.onSurface)
                    if cooked > 0 {
                        Text(cooked == 1 ? "1 kez pişirdin" : "\(cooked) kez pişirdin")
                            .themeText(.bodyMd)
                            .foregroundStyle(Theme.onSurface)
                    }
                    if let last = snapshot?.lastCookedAt {
                        Text("Son pişirme: \(memoryDate(last))")
                            .themeText(.bodySm)
                            .foregroundStyle(Theme.onSurfaceVariant)
                    }
                    if let reason {
                        Text(reason)
                            .themeText(.bodyMd)
                            .foregroundStyle(Theme.onSurface)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .padding(.horizontal, Theme.pageMargin)
        }
    }

    private func portionCard(_ recipe: Recipe) -> some View {
        MRCard {
            VStack(alignment: .leading, spacing: Theme.gutterMD) {
                Text("Porsiyon")
                    .themeText(.titleMd)
                    .foregroundStyle(Theme.onSurface)
                portionStepper
                Text(portionFootnote(baseServings: recipe.baseServings))
                    .themeText(.bodySm)
                    .foregroundStyle(Theme.onSurfaceVariant)
                    .fixedSize(horizontal: false, vertical: true)
                savePortionButton
            }
        }
        .padding(.horizontal, Theme.pageMargin)
    }

    private func ingredientPanel(_ recipe: Recipe, pantry: (match: PantryCatalogMatch, onHand: Set<String>, have: Int, missing: Int)) -> some View {
        let lines = recipe.ingredients.sorted { $0.sortIndex < $1.sortIndex }
        return VStack(alignment: .leading, spacing: 0) {
            if pantry.match != .hidden {
                HStack(alignment: .center, spacing: 8) {
                    Text(pantryHeader(pantry))
                        .themeText(.labelSm)
                        .foregroundStyle(Theme.onSurfaceVariant)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    if pantry.missing > 0 {
                        Button {
                            addMissingIngredients(recipe, onHand: pantry.onHand)
                        } label: {
                            Label("Eksikleri ekle", systemImage: "cart.badge.plus")
                                .themeText(.labelSm)
                                .foregroundStyle(Theme.primary)
                        }
                        .buttonStyle(.plain)
                        .accessibilityHint("Eksik malzemeleri market listesine yazar")
                    }
                }
                .padding(.horizontal, Theme.gutterLG)
                .padding(.vertical, Theme.gutterMD)
                .background(Theme.surfaceContainerLow)
            }
            ForEach(lines) { line in
                ingredientRow(line, baseServings: recipe.baseServings, onHand: pantry.onHand, showsPantry: pantry.match != .hidden)
                if line.id != lines.last?.id {
                    Rectangle()
                        .fill(Theme.outlineVariant.opacity(0.5))
                        .frame(height: 1)
                        .padding(.leading, Theme.gutterLG)
                }
            }
        }
        .background(Theme.surfaceContainerLowest)
        .clipShape(RoundedRectangle(cornerRadius: Theme.radiusXl, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: Theme.radiusXl, style: .continuous)
                .strokeBorder(Theme.outlineVariant.opacity(0.8), lineWidth: 1)
        }
        .padding(.horizontal, Theme.pageMargin)
    }

    private func pantryHeader(_ pantry: (match: PantryCatalogMatch, onHand: Set<String>, have: Int, missing: Int)) -> String {
        switch pantry.match {
        case .ready:
            return "Kilerde hazır"
        case .missing:
            return "\(pantry.have) kilerde var · \(pantry.missing) eksik"
        case .hidden:
            return ""
        }
    }

    private func stepsPanel(_ steps: [RecipeStep]) -> some View {
        VStack(alignment: .leading, spacing: Theme.gutterMD) {
            if steps.isEmpty {
                Text("Bu tarifte adım yok.")
                    .themeText(.bodyMd)
                    .foregroundStyle(Theme.onSurfaceVariant)
            }
            ForEach(steps) { step in
                MRCard {
                    HStack(alignment: .top, spacing: Theme.gutterMD) {
                        Text("\(step.sortIndex + 1)")
                            .themeText(.monoSm)
                            .foregroundStyle(Theme.onPrimaryContainer)
                            .frame(width: 28, height: 28)
                            .background(Theme.primaryContainer, in: Circle())
                        VStack(alignment: .leading, spacing: 4) {
                            Text(step.displayText)
                                .themeText(.bodyMd)
                                .foregroundStyle(Theme.onSurface)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .fixedSize(horizontal: false, vertical: true)
                            if let minutes = step.minutes {
                                Text("\(minutes) dk")
                                    .themeText(.monoSm)
                                    .foregroundStyle(Theme.onSurfaceVariant)
                            }
                        }
                    }
                }
            }
        }
        .padding(.horizontal, Theme.pageMargin)
    }

    private var similarSection: some View {
        VStack(alignment: .leading, spacing: Theme.gutterMD) {
            Text("Benzer tarifler")
                .themeText(.headlineMd)
                .foregroundStyle(Theme.onSurface)
            if similarLinks.count > 2 {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(alignment: .top, spacing: 12) {
                        ForEach(similarLinks) { item in
                            similarCard(item)
                                .frame(width: 168)
                        }
                    }
                }
            } else {
                LazyVGrid(
                    columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)],
                    spacing: 12
                ) {
                    ForEach(similarLinks) { item in
                        similarCard(item)
                    }
                }
            }
        }
        .padding(.horizontal, Theme.pageMargin)
    }

    private func similarCard(_ item: SimilarRecipeLink) -> some View {
        let recipe = recipes.first { $0.slug == item.slug }
        let servings = recipe?.servingsUnspecified == true ? nil : recipe?.baseServings
        return NavigationLink(value: RecipeRoute(slug: item.slug)) {
            SimilarRecipeCard(
                name: item.name,
                minutes: item.minutes,
                timeIsUnknown: item.timeIsUnknown,
                servings: servings,
                photoURL: recipe?.photoURL ?? "",
                localImagePath: recipe?.sourceImagePath ?? "",
                author: recipe?.photoAuthor ?? "",
                license: recipe?.photoLicense ?? ""
            )
        }
        .buttonStyle(.plain)
    }

    private func actionBar(_ recipe: Recipe) -> some View {
        let steps = recipe.steps
        let cooked = isCurrentMealCooked
        return VStack(spacing: 8) {
            if let notice = viewModel.savedNotice {
                SavedRatingToast(notice: notice, onDismiss: viewModel.dismissSavedNotice)
                    .frame(maxWidth: .infinity, alignment: .center)
            }
            if let notice = viewModel.cookNotice {
                CookResultToast(message: notice, onDismiss: viewModel.dismissCookNotice)
                    .frame(maxWidth: .infinity, alignment: .center)
            }
            if let notice = viewModel.groceryNotice {
                CookResultToast(message: notice, onDismiss: viewModel.dismissGroceryNotice)
                    .frame(maxWidth: .infinity, alignment: .center)
            }
            HStack(spacing: 10) {
                if showsCookAction {
                    Button {
                        viewModel.markCooked(plannedMealUUID: currentWeekCookMeal?.uuid)
                    } label: {
                        Label(cooked ? "Pişirildi" : "Bunu pişirdim", systemImage: "checkmark.circle")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.mr(.primary, expands: true))
                    .disabled(cooked || viewModel.isShowingRatingPrompt)
                    .accessibilityIdentifier("cook.mark")
                    .accessibilityHint(cooked ? "Bu akşam zaten pişirildi" : "Pişirme puanını sorar")
                }
                Button {
                    showsCookingMode = true
                } label: {
                    Label("Adım adım", systemImage: "play.circle")
                        .frame(maxWidth: showsCookAction ? nil : .infinity)
                }
                .buttonStyle(.mr(showsCookAction ? .outline : .primary, expands: !showsCookAction))
                .disabled(steps.isEmpty)
                .accessibilityIdentifier("cooking.mode")
                .accessibilityHint(steps.isEmpty ? "Bu tarifte adım yok" : "Pişirme modunu açar")
            }
        }
        .padding(.horizontal, Theme.pageMargin)
        .padding(.top, 12)
        .padding(.bottom, 12)
        .frame(maxWidth: .infinity)
        .background(Theme.background.opacity(0.95))
        .overlay(alignment: .top) {
            Rectangle()
                .fill(Theme.outlineVariant.opacity(0.7))
                .frame(height: 1)
        }
        .animation(Theme.stateChange, value: viewModel.savedNotice?.id)
        .animation(Theme.stateChange, value: viewModel.cookNotice)
        .animation(Theme.stateChange, value: viewModel.groceryNotice)
    }

    private func pantrySummary(_ recipe: Recipe) -> (match: PantryCatalogMatch, onHand: Set<String>, have: Int, missing: Int) {
        let stock = pantryStock
        let match = PantryCatalogMatch.make(needed: recipe.ingredientIDs, stock: stock)
        let onHand = PantryCatalogMatch.onHandKeys(stock: stock)
        let required = Set(recipe.ingredients.compactMap { IngredientDictionary.shared.canonicalId($0.ingredientId) })
        let have = required.intersection(onHand).count
        let missing = required.subtracting(onHand).count
        return (match, onHand, have, missing)
    }

    private var pantryStock: [PantryPlanningStock] {
        let householdID = HouseholdSession.shared.snapshot.household?.id
        return pantryItems.filter { $0.householdID == householdID && $0.quantity > 0 }.map(\.planningStock)
    }

    private func addMissingIngredients(_ recipe: Recipe, onHand: Set<String>) {
        let dictionary = IngredientDictionary.shared
        var seen: Set<String> = []
        var needs: [PantryCookNeed] = []
        for line in recipe.ingredients.sorted(by: { $0.sortIndex < $1.sortIndex }) {
            guard let key = dictionary.canonicalId(line.ingredientId), !onHand.contains(key) else { continue }
            guard seen.insert(key).inserted else { continue }
            let scaled = PortionScaler.scale(
                quantity: line.quantity,
                scaling: line.scaling,
                baseServings: recipe.baseServings,
                householdSize: activeServings
            )
            let quantity = (scaled ?? 0) > 0 ? (scaled ?? 1) : 1
            needs.append(PantryCookNeed(
                ingredientId: line.ingredientId,
                displayName: line.displayName,
                quantity: quantity,
                unit: line.unit
            ))
        }
        viewModel.addMissingIngredients(needs, in: modelContext)
    }

    private func cookingSteps(_ recipe: Recipe) -> [CookingModeStep] {
        recipe.steps.sorted { $0.sortIndex < $1.sortIndex }.enumerated().map { offset, step in
            CookingModeStep(id: offset, text: step.displayText, minutes: step.minutes)
        }
    }

    private func cookingIngredients(_ recipe: Recipe) -> [CookingModeIngredient] {
        recipe.ingredients.sorted { $0.sortIndex < $1.sortIndex }.map { line in
            let quantity = PortionScaler.scale(
                quantity: line.quantity,
                scaling: line.scaling,
                baseServings: recipe.baseServings,
                householdSize: activeServings
            )
            return CookingModeIngredient(
                id: "\(line.ingredientId)#\(line.sortIndex)",
                name: line.displayName,
                amount: KitchenQuantity.format(quantity: quantity, unit: line.unit, purpose: .cooking)
            )
        }
    }

    private func completeCookingMode() {
        guard cookAfterMode else { return }
        cookAfterMode = false
        if showsCookAction, !isCurrentMealCooked {
            viewModel.markCooked(plannedMealUUID: currentWeekCookMeal?.uuid)
        } else {
            viewModel.presentRatingChange()
        }
    }

    private func dislikeControl(isDisliked: Bool) -> some View {
        Button {
            viewModel.toggleDislike(isDisliked: isDisliked, slug: route.slug, in: modelContext)
        } label: {
            Image(systemName: isDisliked ? "hand.thumbsdown.fill" : "hand.thumbsdown")
                .font(.body.weight(.semibold))
                .foregroundStyle(isDisliked ? Theme.tertiary : Theme.onSurface)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isDisliked ? "Bir daha asla" : "Beğenmedim")
        .accessibilityAddTraits(isDisliked ? .isSelected : [])
        .accessibilityHint(isDisliked ? "Bu işareti kaldırır" : "Bir daha asla diye işaretler")
    }

    private func favoriteHeart(isLoved: Bool) -> some View {
        Button {
            viewModel.toggleFavorite(isLoved: isLoved, slug: route.slug, in: modelContext)
        } label: {
            Image(systemName: isLoved ? "heart.fill" : "heart")
                .font(.body.weight(.semibold))
                .foregroundStyle(isLoved ? Theme.accent : Theme.textCharcoal)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isLoved ? "Favorilerde" : "Favorilere ekle")
        .accessibilityAddTraits(isLoved ? .isSelected : [])
        .accessibilityHint(isLoved ? "Sevdiklerim listesinden çıkarır" : "Pişirmeden Sevdiklerime ekler")
    }

}

/// Fires once per detail appearance. A row gesture would shrink the list hit target.
private struct DiscoverySelectionTracker: ViewModifier {
    var sectionID: String?
    @State private var didTrack = false

    func body(content: Content) -> some View {
        content.onAppear {
            guard let sectionID, !didTrack else { return }
            didTrack = true
            Analytics.track(
                .personalizedRecommendationSelected,
                properties: ["section": sectionID]
            )
        }
    }
}

private struct PantryCookConfirmSheet: View {
    var needs: [PantryCookNeed]
    var stock: [PantryCookStock]
    var onConfirm: ([PantryCookNeed], Set<Int>, [Int: [String: Double]]) -> Void
    var onDecline: () -> Void
    var onAddMissing: (PantryCookShortage) -> Void

    @State private var excluded: Set<Int> = []
    @State private var added: Set<Int> = []
    /// Per-need takes. Missing means the documented default split. A value is written only when the cook taps −/+.
    @State private var selections: [Int: [String: Double]] = [:]
    @ScaledMetric(relativeTo: .body) private var stepHit: CGFloat = 44

    private var rows: [PantryCookSheetRow] {
        PantryCookConsumption.classify(needs: needs, stock: stock, excludedNeedIndexes: excluded, splits: selections)
    }

    private var matched: [PantryCookSheetRow] { rows.filter { $0.kind == .matched } }
    private var insufficient: [PantryCookSheetRow] { rows.filter { $0.kind == .insufficient } }
    private var missing: [PantryCookSheetRow] { rows.filter { $0.kind == .missing } }
    private var mismatched: [PantryCookSheetRow] { rows.filter { $0.kind == .unitMismatch } }

    private var pendingShortages: [PantryCookSheetRow] {
        insufficient.filter { $0.offerAddMissing && !added.contains($0.needIndex) }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Text(PantryCopy.cookConfirmMessage)
                        .font(.subheadline)
                        .foregroundStyle(Theme.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                        .listRowBackground(Theme.cardSurface)
                }
                if !matched.isEmpty {
                    Section(PantryCopy.cookSectionDeduct) {
                        ForEach(matched) { row in
                            matchedRow(row)
                        }
                    }
                }
                if !insufficient.isEmpty {
                    Section {
                        ForEach(insufficient) { row in
                            insufficientRow(row)
                        }
                    } header: {
                        Text(PantryCopy.cookSectionShort)
                    } footer: {
                        if pendingShortages.count > 1 {
                            Button(PantryCopy.cookAddAll) { addAllPending() }
                                .font(.subheadline.weight(.semibold))
                                .accessibilityHint("Yetersiz stoktaki eksikleri markete yazar")
                        }
                    }
                }
                if !missing.isEmpty {
                    Section(PantryCopy.cookSectionMissing) {
                        ForEach(missing) { row in
                            Text(row.displayName)
                                .font(.body)
                                .foregroundStyle(Theme.textCharcoal)
                                .fixedSize(horizontal: false, vertical: true)
                                .accessibilityLabel(row.displayName)
                                .listRowBackground(Theme.cardSurface)
                        }
                    }
                }
                if !mismatched.isEmpty {
                    Section(PantryCopy.cookSectionMismatch) {
                        ForEach(mismatched) { row in
                            VStack(alignment: .leading, spacing: 2) {
                                Text(row.displayName)
                                    .font(.body.weight(.semibold))
                                    .foregroundStyle(Theme.textCharcoal)
                                    .fixedSize(horizontal: false, vertical: true)
                                Text(row.reason ?? PantryCopy.unitMismatch)
                                    .font(.subheadline)
                                    .foregroundStyle(Theme.secondaryText)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .accessibilityElement(children: .combine)
                            .listRowBackground(Theme.cardSurface)
                        }
                    }
                }
            }
            .accessibilityIdentifier("cook.sheet")
            .scrollContentBackground(.hidden)
            .background(Theme.bgCream)
            .mrLeadingTitle(PantryCopy.cookConfirmTitle)
            .toolbarBackground(Theme.bgCream, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(PantryCopy.cookDecline, action: onDecline)
                        .accessibilityHint(PantryCopy.cookCancelHint)
                        .accessibilityIdentifier("cook.cancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(PantryCopy.cookConfirm) { confirm() }
                        .fontWeight(.semibold)
                        .accessibilityHint(PantryCopy.cookDeductHint)
                        .accessibilityIdentifier("cook.deduct")
                }
            }
        }
        .tint(Theme.accent)
        .presentationDragIndicator(.visible)
        .presentationBackground(Theme.bgCream)
    }

    private func matchedRow(_ row: PantryCookSheetRow) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Toggle(isOn: includedBinding(row)) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(row.displayName)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(Theme.textCharcoal)
                        .fixedSize(horizontal: false, vertical: true)
                    amountLine(row)
                }
            }
            .tint(Theme.accent)
            .accessibilityLabel(amountAccessibility(row))
            .accessibilityHint(PantryCopy.cookExcludeHint)
            .accessibilityIdentifier("cook.include.\(row.needIndex)")
            if row.locations.count > 1 {
                locationControls(row)
            }
            cookSummary(row)
        }
        .listRowBackground(Theme.cardSurface)
    }

    private func insufficientRow(_ row: PantryCookSheetRow) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            if row.canExclude {
                Toggle(isOn: includedBinding(row)) {
                    insufficientTitle(row)
                }
                .tint(Theme.accent)
                .accessibilityLabel(amountAccessibility(row))
                .accessibilityHint(PantryCopy.cookExcludeHint)
                .accessibilityIdentifier("cook.include.\(row.needIndex)")
            } else {
                insufficientTitle(row)
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel(amountAccessibility(row))
                    .accessibilityValue(row.summary)
            }
            if row.locations.count > 1 {
                locationControls(row)
            }
            cookSummary(row)
            if row.offerAddMissing {
                let already = added.contains(row.needIndex)
                Button {
                    onAddMissing(shortage(for: row))
                    added.insert(row.needIndex)
                } label: {
                    Text(already ? PantryCopy.cookAdded : PantryCopy.cookAddNamed(row.displayName))
                        .font(.subheadline.weight(.semibold))
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(.bordered)
                .disabled(already)
                .accessibilityLabel(already ? "\(row.displayName), \(PantryCopy.cookAdded)" : PantryCopy.cookAddNamed(row.displayName))
            }
        }
        .listRowBackground(Theme.cardSurface)
    }

    private func insufficientTitle(_ row: PantryCookSheetRow) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(row.displayName)
                .font(.body.weight(.semibold))
                .foregroundStyle(Theme.textCharcoal)
                .fixedSize(horizontal: false, vertical: true)
            amountLine(row)
        }
    }

    /// The sentence the cook reads (“Bu onayda düşülmez”, “1 adet düşülür…”).
    /// It sits beside the switch, not inside it, so the toggle does not swallow the identifier.
    /// `accessibilityValue` is that sentence and nothing else.
    private func cookSummary(_ row: PantryCookSheetRow) -> some View {
        Text(row.summary)
            .font(.subheadline)
            .foregroundStyle(row.willDeduct ? Theme.textCharcoal : Theme.secondaryText)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityElement(children: .ignore)
            .accessibilityIdentifier("cook.summary.\(row.needIndex)")
            .accessibilityLabel(Text(row.summary))
            .accessibilityValue(Text(row.summary))
    }

    @ViewBuilder
    private func amountLine(_ row: PantryCookSheetRow) -> some View {
        if let inventory = row.inventoryLine {
            Text(inventory)
                .font(.subheadline)
                .foregroundStyle(Theme.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
            Text("Tarif \(row.recipeAmount)")
                .font(.subheadline)
                .foregroundStyle(Theme.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
        } else {
            Text("Tarif \(row.recipeAmount) · Evdekiler \(row.stockAmount ?? "")")
                .font(.subheadline)
                .foregroundStyle(Theme.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// One List row holds every location. SwiftUI's Stepper adopts the list style there,
    /// stacks the −/+ controls on the same trailing edge, and can write the lower bound
    /// back into `selections`. That write is an override, so the default split becomes 0
    /// and the row is classified insufficient. These buttons write only on a tap.
    @ViewBuilder
    private func locationControls(_ row: PantryCookSheetRow) -> some View {
        if row.locations.count > 1 {
            VStack(alignment: .leading, spacing: 4) {
                ForEach(row.locations) { line in
                    locationRow(row, line: line)
                }
            }
            Text(PantryCopy.cookLocationHint)
                .font(.footnote)
                .foregroundStyle(Theme.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func locationRow(_ row: PantryCookSheetRow, line: PantryCookLocationLine) -> some View {
        let amount = PantryCookConsumption.formatAmount(line.selected, unit: line.unit)
        let label = Text("\(line.locationTitle): \(amount)")
            .font(.subheadline)
            .foregroundStyle(Theme.textCharcoal)
            .fixedSize(horizontal: false, vertical: true)
            .multilineTextAlignment(.leading)
        return ViewThatFits(in: .horizontal) {
            HStack(alignment: .center, spacing: 12) {
                label
                splitControls(row, line: line)
            }
            VStack(alignment: .leading, spacing: 4) {
                label.frame(maxWidth: .infinity, alignment: .leading)
                splitControls(row, line: line)
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
        }
        .frame(maxWidth: .infinity, minHeight: stepHit, alignment: .leading)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(row.displayName), \(line.locationTitle), elde \(line.availableText)")
        .accessibilityValue(amount)
        .accessibilityHint(PantryCopy.cookLocationHint)
        .accessibilityAdjustableAction { direction in
            guard splitsAreEditable(row) else { return }
            let step = PantryCookSplit.step(for: line.unit)
            switch direction {
            case .increment where canIncrease(row, line: line):
                adjust(row, line: line, by: step)
            case .decrement where line.selected > 0.0005:
                adjust(row, line: line, by: -step)
            default:
                break
            }
        }
        .accessibilityIdentifier("cook.split.\(row.needIndex).\(line.location.rawValue)")
    }

    private func splitControls(_ row: PantryCookSheetRow, line: PantryCookLocationLine) -> some View {
        let step = PantryCookSplit.step(for: line.unit)
        let editable = splitsAreEditable(row)
        return HStack(spacing: 0) {
            splitButton(
                systemName: "minus",
                enabled: editable && line.selected > 0.0005,
                identifier: "cook.split.minus.\(row.needIndex).\(line.location.rawValue)"
            ) {
                adjust(row, line: line, by: -step)
            }
            Rectangle()
                .fill(Theme.secondaryText.opacity(0.35))
                .frame(width: 1, height: max(CGFloat(16), stepHit * 0.45))
            splitButton(
                systemName: "plus",
                enabled: editable && canIncrease(row, line: line),
                identifier: "cook.split.plus.\(row.needIndex).\(line.location.rawValue)"
            ) {
                adjust(row, line: line, by: step)
            }
        }
        .fixedSize(horizontal: true, vertical: false)
        .background(Theme.secondaryText.opacity(0.12), in: Capsule())
    }

    private func splitButton(systemName: String, enabled: Bool, identifier: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.body.weight(.semibold))
                .frame(minWidth: stepHit, minHeight: stepHit)
                .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .disabled(!enabled)
        .foregroundStyle(enabled ? Theme.accent : Theme.secondaryText.opacity(0.35))
        .accessibilityLabel(systemName == "minus" ? "Azalt" : "Artır")
        .accessibilityIdentifier(identifier)
    }

    private func splitsAreEditable(_ row: PantryCookSheetRow) -> Bool {
        !excluded.contains(row.needIndex)
    }

    /// Plus stays available while this place still has stock and either the recipe is short
    /// or another place can give up some of its take.
    private func canIncrease(_ row: PantryCookSheetRow, line: PantryCookLocationLine) -> Bool {
        guard line.selected + 0.0005 < line.available else { return false }
        if row.shortfallQuantity > 0.0005 { return true }
        return row.locations.contains { $0.id != line.id && $0.selected > 0.0005 }
    }

    /// Applies one step, then clamps so the total stays inside the recipe need and each place's stock.
    /// The stepped place is pinned, so increasing Buzdolabı can move the take off Kiler.
    private func adjust(_ row: PantryCookSheetRow, line: PantryCookLocationLine, by delta: Double) {
        guard splitsAreEditable(row), needs.indices.contains(row.needIndex) else { return }
        var current: [String: Double] = [:]
        for item in row.locations {
            current[item.id] = item.selected
        }
        let base = current[line.id] ?? line.selected
        current[line.id] = PantryUnitPolicy.snap(min(line.available, max(0, base + delta)))
        let stock = row.locations.map { item in
            PantryCookStock(
                id: item.id,
                ingredientId: row.ingredientId,
                displayName: row.displayName,
                quantity: item.available,
                unit: item.unit,
                minimumQuantity: nil,
                autoAddToGrocery: false,
                version: 0,
                dateValue: item.dateValue,
                location: item.location
            )
        }
        let allocation = PantryCookSplit.allocate(
            need: needs[row.needIndex],
            rows: stock,
            override: current,
            pinnedId: line.id
        )
        selections[row.needIndex] = allocation.takes
    }

    private func amountAccessibility(_ row: PantryCookSheetRow) -> String {
        if let inventory = row.inventoryLine {
            return "\(row.displayName), tarif \(row.recipeAmount), \(inventory)"
        }
        return "\(row.displayName), tarif \(row.recipeAmount), evdekiler \(row.stockAmount ?? "")"
    }

    private func includedBinding(_ row: PantryCookSheetRow) -> Binding<Bool> {
        Binding(
            get: { !excluded.contains(row.needIndex) },
            set: { included in
                if included {
                    excluded.remove(row.needIndex)
                } else {
                    excluded.insert(row.needIndex)
                }
            }
        )
    }

    private func shortage(for row: PantryCookSheetRow) -> PantryCookShortage {
        PantryCookShortage(
            ingredientId: row.ingredientId,
            displayName: row.displayName,
            missingQuantity: row.shortfallQuantity,
            unit: row.shortfallUnit,
            autoAddToGrocery: false,
            offerAddMissing: true
        )
    }

    private func addAllPending() {
        for row in pendingShortages {
            onAddMissing(shortage(for: row))
            added.insert(row.needIndex)
        }
    }

    private func confirm() {
        onConfirm(needs, excluded, selections)
    }
}

private struct CookResultToast: View {
    var message: String
    var onDismiss: () -> Void

    var body: some View {
        Button(action: onDismiss) {
            Text(message)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.ink)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .frame(maxWidth: 340)
                .background(Theme.card, in: Capsule())
                .overlay {
                    Capsule().strokeBorder(Theme.secondaryText.opacity(0.35), lineWidth: 1)
                }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(message)
        .accessibilityHint("Kapatmak için dokun")
    }
}

private extension View {
    /// Body row on the cream page. The hero does not use this, so the photo stays full width.
    func recipeDetailRow() -> some View {
        listRowInsets(EdgeInsets(top: 8, leading: 20, bottom: 8, trailing: 20))
            .listRowBackground(Theme.cardSurface)
            .listRowSeparator(.hidden)
    }
}
