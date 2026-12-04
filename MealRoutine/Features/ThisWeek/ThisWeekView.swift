import SwiftData
import SwiftUI

struct ThisWeekView: View {
    var isTabSelected: Bool
    var onOpenGrocery: () -> Void
    @Environment(\.modelContext) private var modelContext
    @Query private var weeks: [PlanWeek]
    @Query private var recipes: [Recipe]
    @Query private var feedback: [RecipeFeedback]
    @Query private var prefs: [UserPrefs]
    @Query private var memories: [MealMemory]
    @Query private var pantryItems: [PantryItem]
    @State private var viewModel = ThisWeekViewModel()
    @State private var household = HouseholdSession.shared
    @State private var notifications = NotificationRouter.shared
    @State private var testMode = HouseholdTestMode.shared
    @State private var replacingMeal: ReplacingMeal?
    @State private var allowsPhotos = false
    /// True on the landing tab so the first screen is not a blank frame.
    /// Cleared when the tab is left, so a later return waits one turn.
    @State private var showsWeek = true
    @State private var reactionPulse = 0
    @State private var skipPulse = 0
    @State private var planPulse = 0
    @State private var focusedMealID: UUID?
    @State private var showsWeekWizard = false
    @State private var confirmsWeekRebuild = false

    private var pantryStock: [PantryPlanningStock] {
        let householdID = household.snapshot.household?.id
        return pantryItems.filter { $0.householdID == householdID && $0.quantity > 0 }.map { $0.planningStock }
    }

    private var hasReplaceableWeek: Bool {
        let start = WeekCalendar.weekStart(containing: .now)
        if household.isHouseholdMode {
            guard let plan = household.snapshot.plan, WeekCalendar.isSameDay(plan.weekStart, start) else { return false }
            return !plan.meals.isEmpty
        }
        return weeks.contains { WeekCalendar.isSameDay($0.weekStart, start) && !$0.meals.isEmpty }
    }

    private var householdSize: Int {
        if household.isHouseholdMode {
            return SharedWeekRules.servings(memberCount: household.snapshot.members.count)
        }
        let stored = prefs.min { $0.createdAt < $1.createdAt }?.householdSize ?? 2
        return HouseholdSizeLimits.clamped(stored)
    }

    /// Members see the shared week; only the owner builds or rebuilds it.
    private var canBuildWeek: Bool {
        !household.isHouseholdMode || household.isHouseholdOwner
    }

    var body: some View {
        NavigationStack {
            Group {
                if isTabSelected && showsWeek {
                    selectedWeek
                } else {
                    Theme.canvas
                }
            }
            .navigationTitle("Bu Hafta")
            .toolbar {
                if hasReplaceableWeek && canBuildWeek {
                    ToolbarItem(placement: .topBarTrailing) {
                        Menu {
                            Button("Bu haftayı yeniden kur", role: .destructive) {
                                confirmsWeekRebuild = true
                            }
                        } label: {
                            Image(systemName: "ellipsis.circle")
                        }
                        .accessibilityLabel("Hafta menüsü")
                        .accessibilityIdentifier("week.rebuildMenu")
                    }
                }
            }
            .background(Theme.canvas)
            .navigationDestination(for: RecipeRoute.self) { route in
                RecipeDetailView(route: route, allowsCookBar: true)
            }
            .sheet(item: $replacingMeal) { meal in
                SmartReplacementView(mealID: meal.id)
            }
            .sensoryFeedback(.selection, trigger: reactionPulse)
            .sensoryFeedback(.impact(weight: .light), trigger: skipPulse)
            .sensoryFeedback(.success, trigger: planPulse)
            .alert(
                "İşlem tamamlanamadı",
                isPresented: alertIsPresented
            ) {
                Button("Tamam", role: .cancel) {}
            } message: {
                Text(viewModel.alertMessage ?? "")
            }
            .alert("Bu haftayı yeniden kur?", isPresented: $confirmsWeekRebuild) {
                Button("Yeniden kur", role: .destructive) {
                    showsWeekWizard = true
                }
                Button("Vazgeç", role: .cancel) {}
            } message: {
                Text("Bu haftanın yemekleri ve market listesi baştan yazılır. Az önce planlanan tarifler bir sonraki kurulumda geride kalır. Önce taslağı görürsün.")
            }
            .sheet(isPresented: $showsWeekWizard) {
                WeekWizardView()
                    .presentationDragIndicator(.visible)
                    .presentationBackground(Theme.background)
            }
        }
        .task(id: isTabSelected) {
            if !isTabSelected {
                showsWeek = false
                allowsPhotos = false
                return
            }
            if !showsWeek {
                await Task.yield()
                guard !Task.isCancelled else { return }
                showsWeek = true
            }
            try? await Task.sleep(for: TabSwitchTiming.settle)
            guard !Task.isCancelled else { return }
            if household.isHouseholdMode {
                await household.refresh(in: modelContext)
                await household.drainPending(in: modelContext)
            } else {
                viewModel.ensureWeek(in: modelContext)
            }
            allowsPhotos = true
            Analytics.track(.planViewed)
            if !viewModel.explanation(weeks: weeks).isEmpty {
                Analytics.trackOnce(.recommendationReasonViewed)
            }
        }
    }

    private var emptyWeekMessage: String {
        guard household.isHouseholdMode else {
            return "Akşamlarını birlikte seçelim. Süre sınırını yükseltmek veya sevmediğin malzemeleri azaltmak yeni tarifler açar."
        }
        return canBuildWeek
            ? "Herkesin ev tercihleriyle ortak bir plan kuralım. Kişisel hafızanız yerinde kalır."
            : "Ortak haftayı ev yöneticisi kurar. Kurulunca burada görünür. Ev tercihlerini Ev Halkı'ndan güncelleyebilirsin."
    }

    @ViewBuilder
    private var selectedWeek: some View {
        let storedPrefs = prefs.min { $0.createdAt < $1.createdAt }
        let personalMeals = viewModel.meals(
            weeks: weeks,
            recipes: recipes,
            feedback: feedback,
            householdSize: householdSize,
            memories: memories,
            pantryStock: pantryStock
        )
        let meals = householdMeals(from: personalMeals)
        let planExplanation = viewModel.explanation(weeks: weeks)
        let summary = viewModel.summary(meals: meals)
        let featured = viewModel.featuredEvening(in: meals)

        Group {
            if meals.isEmpty {
                    // A scroll view, so pull-to-refresh can fetch a partner's new week.
                    GeometryReader { proxy in
                        ScrollView {
                            VStack(alignment: .leading, spacing: Theme.cardGap) {
                                syncBanner
                                WarmEmptyState(
                                title: household.isHouseholdMode ? "Ortak hafta henüz yok" : "Bu hafta henüz kurulmadı",
                                message: emptyWeekMessage,
                                symbolName: "calendar",
                                accentSymbolName: "fork.knife",
                                actionTitle: canBuildWeek ? "Yeni haftayı kur" : nil,
                                action: canBuildWeek ? {
                                    planPulse += 1
                                    showsWeekWizard = true
                                } : nil
                            )
                            }
                            .frame(maxWidth: .infinity, minHeight: proxy.size.height)
                        }
                    }
                } else {
                    let focused = focusedMeal(in: meals, featured: featured)
                    ScrollView {
                        VStack(alignment: .leading, spacing: Theme.gutterXL) {
                            weekStatus()
                            syncBanner
                            if let featured {
                                TonightDinnerCard(
                                    meal: featured,
                                    recipe: recipes.first { $0.slug == featured.slug },
                                    title: viewModel.featuredEveningTitle(for: featured),
                                    pantryTitle: pantryMatch(for: featured.slug).title,
                                    isWorking: viewModel.isWorking,
                                    loadsPhoto: allowsPhotos,
                                    onReplace: { replacingMeal = ReplacingMeal(id: featured.id) }
                                )
                            }
                            if let pattern = memoryPattern(storedPrefs) {
                                patternCard(pattern)
                            } else if !planExplanation.isEmpty {
                                explanationCard(planExplanation)
                            } else if let insight = viewModel.preferenceInsight(recipes: recipes, feedback: feedback) {
                                insightCard(insight)
                            }
                            weekPlan(
                                meals: meals,
                                focused: focused,
                                summary: summary
                            )
                        }
                        .padding(Theme.pageMargin)
                    }
                    .mealDismissKeyboardOnScroll()
                    .background(Theme.canvas)
                }
        }
        .refreshable {
            if household.isHouseholdMode {
                await household.syncNow(in: modelContext)
            } else {
                await household.refresh(in: modelContext)
                await household.drainPending(in: modelContext)
            }
        }
    }

    @ViewBuilder
    private var syncBanner: some View {
        if household.isHouseholdMode {
            HouseholdSyncStatusLine(
                status: household.syncStatus,
                onRetry: {
                    Task { await household.syncNow(in: modelContext) }
                }
            )
        }
        if let message = household.statusMessage, BoardSyncCopy.isBoardNotice(message) {
            Text(message)
                .font(.footnote)
                .foregroundStyle(Theme.secondaryText)
                .accessibilityIdentifier("household.syncNotice")
        }
    }

    @ViewBuilder
    private func weekStatus() -> some View {
        VStack(alignment: .leading, spacing: Theme.gutterSM) {
        if household.isHouseholdMode {
            let names = HouseholdWeekCopy.headline(
                members: household.snapshot.members,
                selfUserId: household.account?.id ?? ""
            )
            let status = household.snapshot.plan?.status.title
            let label = [names, status].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
            if !label.isEmpty {
                HStack(spacing: Theme.gutterSM) {
                    MRBadge(
                        title: label,
                        tone: .status,
                        showsStatusDot: household.syncStatus.phase == .connected && household.pendingOutboxCount == 0
                    )
                    .accessibilityIdentifier("household.planStatus")
                    if HouseholdTestLaunch.showsTestModeControls, testMode.isEnabled {
                        HouseholdTestBadge()
                    }
                }
            }
            if household.snapshot.plan?.status == .ready, household.snapshot.plan?.isFinalized != true {
                Button("Planı netleştir") {
                    household.finalize(in: modelContext)
                }
                .buttonStyle(.mr(.primary, expands: true))
                .accessibilityHint("Veto kalmadığında haftayı hazır sayar ve partneri bilgilendirir")
            }
            NavigationLink {
                HouseholdSettingsView()
            } label: {
                Text("Ev halkı ayarları")
                    .themeText(.labelLg)
                    .foregroundStyle(Theme.primary)
            }
            .accessibilityIdentifier("household.settings")
            .accessibilityHint("Ev halkı, davet ve ortak hafta ayarlarını açar")
        }
        Button {
            onOpenGrocery()
        } label: {
            Label("Market listesi", systemImage: "cart")
        }
        .buttonStyle(.mr(.tertiary, shape: .pill))
        .accessibilityHint("Market sekmesini açar")
        }
    }

    private func focusedMeal(
        in meals: [WeekMealPresentation],
        featured: WeekMealPresentation?
    ) -> WeekMealPresentation? {
        if let focusedMealID, let match = meals.first(where: { $0.id == focusedMealID }) {
            return match
        }
        return featured ?? meals.first
    }

    private func pantryMatch(for slug: String) -> PantryCatalogMatch {
        guard let recipe = recipes.first(where: { $0.slug == slug }) else { return .hidden }
        return PantryCatalogMatch.make(needed: recipe.ingredientIDs, stock: pantryStock)
    }

    private func approvalLabel(meals: [WeekMealPresentation], summary: WeekSummaryPresentation) -> String {
        if household.isHouseholdMode {
            let agreed = meals.filter { meal in
                meal.household?.label == .greatMatch || meal.household?.label == .goodMatch
            }.count
            return "\(agreed)/\(meals.count) onaylı"
        }
        return "\(summary.cooked)/\(summary.planned) pişirildi"
    }

    private func dayAbbrev(_ title: String) -> String {
        switch title {
        case "Pazartesi": "Pzt"
        case "Salı": "Sal"
        case "Çarşamba": "Çar"
        case "Perşembe": "Per"
        case "Cuma": "Cum"
        case "Cumartesi": "Cmt"
        case "Pazar": "Paz"
        default: String(title.prefix(3))
        }
    }

    @ViewBuilder
    private func weekPlan(
        meals: [WeekMealPresentation],
        focused: WeekMealPresentation?,
        summary: WeekSummaryPresentation
    ) -> some View {
        VStack(alignment: .leading, spacing: Theme.gutterMD) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Haftanın akşamları")
                        .themeText(.headlineMd)
                        .foregroundStyle(Theme.onSurface)
                    Text("Gün seçip ev halkıyla hızlıca oyla")
                        .themeText(.bodySm)
                        .foregroundStyle(Theme.onSurfaceVariant)
                }
                Spacer(minLength: Theme.gutterSM)
                Text(approvalLabel(meals: meals, summary: summary))
                    .themeText(.monoSm)
                    .foregroundStyle(Theme.onSurfaceVariant)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(Theme.surfaceContainer, in: Capsule())
            }
            .accessibilityElement(children: .combine)

            HStack(spacing: 6) {
                ForEach(meals) { meal in
                    dayPill(meal, isSelected: meal.id == focused?.id)
                }
            }

            if let focused {
                VStack(alignment: .leading, spacing: Theme.gutterSM) {
                    mealCard(focused, highlighted: true)
                    if household.showsPartnerControls {
                        HouseholdPartnerMealControls(mealID: focused.id, session: household)
                    }
                }
            }

            let others = meals.filter { $0.id != focused?.id }
            if !others.isEmpty {
                VStack(spacing: 0) {
                    ForEach(others) { meal in
                        compactMealRow(meal)
                        if household.showsPartnerControls {
                            HouseholdPartnerMealControls(mealID: meal.id, session: household)
                        }
                    }
                }
                .background(Theme.surfaceContainerLowest)
                .clipShape(RoundedRectangle(cornerRadius: Theme.radiusXl, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: Theme.radiusXl, style: .continuous)
                        .strokeBorder(Theme.outlineVariant.opacity(0.8), lineWidth: 1)
                }
            }
        }
    }

    private func dayPill(_ meal: WeekMealPresentation, isSelected: Bool) -> some View {
        Button {
            focusedMealID = meal.id
        } label: {
            VStack(spacing: 2) {
                Text(dayAbbrev(meal.dayTitle))
                    .themeText(.labelSm)
                Text(meal.dayNumber > 0 ? "\(meal.dayNumber)" : "·")
                    .themeText(.monoSm)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, Theme.gutterSM)
            .foregroundStyle(isSelected ? Theme.onPrimary : Theme.onSurfaceVariant)
            .background(isSelected ? Theme.primary : Theme.surfaceContainerLowest)
            .clipShape(RoundedRectangle(cornerRadius: Theme.radiusLg, style: .continuous))
            .overlay {
                if !isSelected {
                    RoundedRectangle(cornerRadius: Theme.radiusLg, style: .continuous)
                        .strokeBorder(Theme.outlineVariant, lineWidth: 1)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(meal.dayTitle), \(meal.recipeName)")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func mealCard(_ meal: WeekMealPresentation, highlighted: Bool) -> some View {
        WeekMealCard(
            meal: meal,
            recipe: recipes.first { $0.slug == meal.slug },
            pantryTitle: pantryMatch(for: meal.slug).title,
            isWorking: viewModel.isWorking,
            loadsPhoto: allowsPhotos,
            onReplace: { replacingMeal = ReplacingMeal(id: meal.id) },
            onSkip: {
                skipPulse += 1
                viewModel.skip(uuid: meal.id, in: modelContext)
            },
            onReact: { kind in
                reactionPulse += 1
                household.setReaction(kind, mealID: meal.id, in: modelContext)
            }
        )
        .overlay {
            if highlighted, notifications.highlightedMealID?.lowercased() == meal.id.uuidString.lowercased() {
                RoundedRectangle(cornerRadius: Theme.radiusXl, style: .continuous)
                    .stroke(Theme.primary, lineWidth: 2)
                    .accessibilityIdentifier("notification.meal")
            }
        }
    }

    private func compactMealRow(_ meal: WeekMealPresentation) -> some View {
        Button {
            focusedMealID = meal.id
        } label: {
            HStack(spacing: Theme.gutterMD) {
                RecipePhotoView(
                    urlString: recipes.first { $0.slug == meal.slug }?.photoURL ?? "",
                    author: "",
                    license: "",
                    layout: .thumbnail,
                    loadsPhoto: allowsPhotos,
                    localImagePath: recipes.first { $0.slug == meal.slug }?.sourceImagePath ?? "",
                    isPhotoShown: .constant(false)
                )
                .frame(width: 40, height: 40)
                .clipShape(RoundedRectangle(cornerRadius: Theme.radiusSm, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text(meal.recipeName)
                        .themeText(.labelLg)
                        .foregroundStyle(Theme.onSurface)
                        .lineLimit(1)
                    Text("\(meal.dayTitle) · \(meal.minutes) dk")
                        .themeText(.bodySm)
                        .foregroundStyle(Theme.onSurfaceVariant)
                }
                Spacer(minLength: Theme.gutterSM)
                if let badge = compactStatus(meal) {
                    MRBadge(title: badge.title, tone: badge.tone)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(meal.dayTitle), \(meal.recipeName)")
        .overlay {
            if notifications.highlightedMealID?.lowercased() == meal.id.uuidString.lowercased() {
                RoundedRectangle(cornerRadius: Theme.radiusSm, style: .continuous)
                    .stroke(Theme.primary, lineWidth: 2)
                    .accessibilityIdentifier("notification.meal")
            }
        }
    }

    private func compactStatus(_ meal: WeekMealPresentation) -> (title: String, tone: MRBadgeTone)? {
        if meal.isCooked { return ("Pişti", .pantryMatch) }
        if meal.showsSkippedChrome { return ("Atlandı", .warning) }
        if let label = meal.household?.label {
            switch label {
            case .greatMatch, .goodMatch:
                return ("Onaylı", .pantryMatch)
            case .unsure:
                return ("Oy bekliyor", .fresh)
            case .needsDecision:
                return (label.title, .warning)
            }
        }
        if let badge = meal.badgeTitle {
            return (badge, badge == FamiliarityBadge.new.title ? .fresh : .familiar)
        }
        return nil
    }

    private func householdMeals(from personal: [WeekMealPresentation]) -> [WeekMealPresentation] {
        guard household.isHouseholdMode else { return personal }
        guard household.snapshot.plan != nil else { return [] }
        return personal.map { meal in
            var copy = meal
            copy.household = HouseholdWeekPresenter.chrome(
                mealID: meal.id,
                snapshot: household.snapshot,
                userId: household.account?.id
            )
            return copy
        }
    }

    private var alertIsPresented: Binding<Bool> {
        Binding(
            get: { viewModel.alertMessage != nil },
            set: { isPresented in
                if !isPresented { viewModel.alertMessage = nil }
            }
        )
    }

    private func memoryPattern(_ prefs: UserPrefs?) -> MealPattern? {
        let ratings = FeedbackIndex.latestRatings(in: feedback)
        let index = CatalogIndexCache.warm(recipes: recipes, ratings: ratings)
        let map = Dictionary(memories.map { ($0.recipeSlug, $0.snapshot) }, uniquingKeysWith: { first, _ in first })
        let dismissed = Set(prefs?.dismissedPatternIDs ?? [])
        return MealPatternService.patterns(memories: map, bySlug: index.bySlug, dismissed: dismissed).first
    }

    private func explanationCard(_ text: String) -> some View {
        insightPill(text, label: "Bu haftanın notu")
    }

    private func patternCard(_ pattern: MealPattern) -> some View {
        VStack(alignment: .leading, spacing: Theme.gutterSM) {
            insightPill(pattern.message, label: "Yemek hafızan")
            Button("Bunu gizle") {
                viewModel.dismissPattern(pattern.id, in: modelContext)
            }
            .themeText(.labelSm)
            .foregroundStyle(Theme.onSurfaceVariant)
            .accessibilityHint("Bu çıkarımı bir sonraki plana kadar gizler")
        }
        .onAppear {
            Analytics.trackOnce(.mealPatternViewed)
        }
    }

    private func insightCard(_ insight: PreferenceInsight) -> some View {
        insightPill(insight.message, label: insight.title)
    }

    private func insightPill(_ text: String, label: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "sparkles")
                .font(.body.weight(.semibold))
                .foregroundStyle(Theme.primary)
                .accessibilityHidden(true)
            Text(text)
                .themeText(.bodySm)
                .foregroundStyle(Theme.onPrimaryContainer)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.primaryContainer.opacity(0.6))
        .clipShape(RoundedRectangle(cornerRadius: Theme.radiusLg, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: Theme.radiusLg, style: .continuous)
                .strokeBorder(Theme.primary.opacity(0.15), lineWidth: 1)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(label). \(text)")
    }

}

private struct ReplacingMeal: Identifiable {
    var id: UUID
}

private struct AdaptiveActions<First: View, Second: View>: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ViewBuilder var first: () -> First
    @ViewBuilder var second: () -> Second

    var body: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(spacing: 8) {
                first()
                second()
            }
        } else {
            HStack(spacing: 8) {
                first()
                second()
            }
        }
    }
}

private struct WeekMealCard: View {
    var meal: WeekMealPresentation
    var recipe: Recipe?
    var pantryTitle: String?
    var isWorking: Bool
    var loadsPhoto: Bool
    var onReplace: () -> Void
    var onSkip: () -> Void
    var onReact: (MealReactionKind) -> Void
    @State private var isPhotoShown = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: Theme.gutterMD) {
                RecipePhotoView(
                    urlString: recipe?.photoURL ?? "",
                    author: recipe?.photoAuthor ?? "",
                    license: recipe?.photoLicense ?? "",
                    layout: .thumbnail,
                    loadsPhoto: loadsPhoto,
                    localImagePath: recipe?.sourceImagePath ?? "",
                    isPhotoShown: $isPhotoShown
                )
                .frame(width: 96, height: 96)
                .clipShape(RoundedRectangle(cornerRadius: Theme.radiusLg, style: .continuous))

                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .firstTextBaseline) {
                        Text("\(meal.dayTitle) · \(meal.dateTitle)")
                            .themeText(.labelSm)
                            .foregroundStyle(Theme.primary)
                            .lineLimit(1)
                        Spacer(minLength: 6)
                        if let badge = meal.badgeTitle {
                            FamiliarityBadgeLabel(title: badge)
                        }
                    }
                    NavigationLink(value: RecipeRoute(slug: meal.slug, plannedMealUUID: meal.id)) {
                        Text(meal.recipeName)
                            .themeText(.headlineMd)
                            .foregroundStyle(Theme.onSurface)
                            .multilineTextAlignment(.leading)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("Tarif detayını açar")
                    Text("\(meal.minutes) dk · \(meal.servings) kişilik")
                        .themeText(.monoSm)
                        .foregroundStyle(Theme.onSurfaceVariant)
                    if !meal.reason.isEmpty {
                        Text(meal.reason)
                            .themeText(.bodySm)
                            .foregroundStyle(Theme.onSurfaceVariant)
                            .lineLimit(2)
                    }
                    if let pantryTitle {
                        MRBadge(title: pantryTitle, tone: .pantryMatch)
                    }
                    if meal.isCooked {
                        MRBadge(title: "Pişti", tone: .pantryMatch, systemImage: "checkmark")
                    }
                    if meal.showsSkippedChrome {
                        MRBadge(title: SkipControl.title(isSkipped: true), tone: .warning)
                    }
                }
            }
            .padding(14)

            if let chrome = meal.household {
                HouseholdReactionBar(chrome: chrome, isWorking: isWorking, onReact: onReact)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(Theme.surfaceContainerLow)
            }

            HStack(spacing: Theme.gutterSM) {
                replaceButton
                if meal.showsSkip {
                    skipButton
                }
                if !meal.isCooked {
                    NavigationLink(value: RecipeRoute(slug: meal.slug, plannedMealUUID: meal.id)) {
                        Text("Pişirdim")
                            .themeText(.labelSm)
                            .foregroundStyle(Theme.onPrimaryContainer)
                            .frame(minHeight: Theme.touchCompact)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Pişirdim")
                    .accessibilityHint("Pişirme onayını açar")
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
        }
        .background(Theme.surfaceContainerLowest)
        .clipShape(RoundedRectangle(cornerRadius: Theme.radiusXl, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: Theme.radiusXl, style: .continuous)
                .strokeBorder(meal.showsSkippedChrome ? Theme.primary : Theme.outlineVariant.opacity(0.8), lineWidth: meal.showsSkippedChrome ? 2 : 1)
        }
    }

    private var replaceTitle: String { "Başka yemek seç" }

    private var replaceButton: some View {
        Button(replaceTitle, action: onReplace)
            .buttonStyle(.mr(.tertiary, shape: .pill))
            .disabled(isWorking)
            .accessibilityLabel(replaceTitle)
            .accessibilityHint("Bu akşam için alternatif tarifleri açar")
    }

    private var skipButton: some View {
        let skip = SkipControl.appearance(
            isSkipped: meal.isSkipped,
            isCooked: meal.isCooked,
            isWorking: isWorking
        )
        return Button(action: onSkip) {
            Text(SkipControl.title(isSkipped: meal.isSkipped))
                .themeText(.labelSm)
                .foregroundStyle(skip == .selected ? Theme.onPrimaryContainer : Theme.onSurfaceVariant)
                .frame(minHeight: Theme.touchCompact)
        }
        .buttonStyle(.plain)
        .disabled(skip == .unavailable)
        .allowsHitTesting(skip == .idle)
        .accessibilityLabel(SkipControl.title(isSkipped: meal.isSkipped))
        .accessibilityHint(
            skip == .selected
                ? "Bu akşam atlandı. Tarif ve market listesi duruyor"
                : "Tarifi ve market listesini değiştirmeden bu akşamı atlanmış sayar"
        )
        .accessibilityAddTraits(skip == .selected ? .isSelected : [])
    }
}

private struct TonightDinnerCard: View {
    var meal: WeekMealPresentation
    var recipe: Recipe?
    var title: String
    var pantryTitle: String?
    var isWorking: Bool
    var loadsPhoto: Bool
    var onReplace: () -> Void
    @State private var isPhotoShown = false

    private var hasPhoto: Bool {
        RecipePhoto.hasCardPhoto(
            urlString: recipe?.photoURL ?? "",
            localImagePath: recipe?.sourceImagePath ?? ""
        )
    }

    /// White copy sits on the photo scrim. A peach fill uses onPrimary, including in dark mode.
    private var captionColor: Color { hasPhoto ? Color.white : Theme.onPrimary }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.gutterMD) {
            if !hasPhoto {
                HStack(alignment: .center, spacing: 14) {
                    symbolStack
                    tonightCopy
                }
            } else {
                tonightCopy
            }
            AdaptiveActions {
                NavigationLink(value: RecipeRoute(slug: meal.slug, plannedMealUUID: meal.id)) {
                    Label("Tarifi aç", systemImage: "book.closed")
                        .themeText(.labelLg)
                        .foregroundStyle(Theme.primary)
                        .frame(maxWidth: .infinity, minHeight: Theme.touchComfortable)
                        .background(Theme.surfaceContainerLowest)
                        .clipShape(RoundedRectangle(cornerRadius: Theme.radiusLg, style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("week.open.\(meal.slug)")
                .accessibilityLabel("Tarifi aç")
                .accessibilityHint("\(meal.recipeName) tarifini açar")
            } second: {
                Button(action: onReplace) {
                    Label("Başka yemek seç", systemImage: "arrow.left.arrow.right")
                        .themeText(.labelLg)
                        .foregroundStyle(captionColor)
                        .padding(.horizontal, 12)
                        .frame(minHeight: Theme.touchComfortable)
                        .overlay {
                            RoundedRectangle(cornerRadius: Theme.radiusLg, style: .continuous)
                                .strokeBorder(captionColor.opacity(0.85), lineWidth: 1.5)
                        }
                }
                .buttonStyle(.plain)
                .disabled(isWorking)
                .accessibilityLabel("Başka yemek seç")
                .accessibilityHint("Bu akşam için alternatif tarifleri açar")
            }
            if !meal.isCooked {
                NavigationLink(value: RecipeRoute(slug: meal.slug, plannedMealUUID: meal.id)) {
                    Text("Pişirdim")
                        .themeText(.labelLg)
                        .foregroundStyle(captionColor)
                        .frame(maxWidth: .infinity, minHeight: Theme.touchRegular)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Pişirdim")
                .accessibilityHint("Pişirme onayını açar")
            }
        }
        .padding(Theme.pageMargin)
        .padding(.top, 44)
        .frame(maxWidth: .infinity, minHeight: 180, alignment: .bottomLeading)
        .background { heroBackground }
        .overlay(alignment: .topLeading) {
            if isPhotoShown, let credit = RecipePhoto.visibleCredit(
                urlString: recipe?.photoURL ?? "",
                author: recipe?.photoAuthor ?? "",
                license: recipe?.photoLicense ?? ""
            ), credit != RecipePhoto.bundledCredit {
                Text(credit)
                    .font(.caption2)
                    .foregroundStyle(Color.white.opacity(0.85))
                    .lineLimit(2)
                    .padding(14)
                    .padding(.trailing, 24)
            }
        }
        .overlay(alignment: .top) {
            HStack {
                MRBadge(title: title, tone: .status, systemImage: "fork.knife")
                Spacer(minLength: 8)
                if let badge = meal.badgeTitle {
                    FamiliarityBadgeLabel(title: badge)
                } else if let pantryTitle {
                    MRBadge(title: pantryTitle, tone: .pantryMatch)
                }
            }
            .padding(12)
        }
        .clipShape(RoundedRectangle(cornerRadius: Theme.radiusXl, style: .continuous))
        .shadow(color: Theme.elevatedShadow, radius: 12, y: 6)
        .accessibilityElement(children: .contain)
    }

    private var heroBackground: some View {
        ZStack {
            if hasPhoto {
                RecipePhotoView(
                    urlString: recipe?.photoURL ?? "",
                    author: recipe?.photoAuthor ?? "",
                    license: recipe?.photoLicense ?? "",
                    layout: .backdrop,
                    loadsPhoto: loadsPhoto,
                    localImagePath: recipe?.sourceImagePath ?? "",
                    isPhotoShown: $isPhotoShown
                )
                Theme.scrimTop
                Theme.scrimBottom
            } else {
                Theme.primary
            }
        }
        .allowsHitTesting(false)
    }

    private var symbolStack: some View {
        Image(systemName: "fork.knife")
            .font(.system(size: 28, weight: .semibold))
            .foregroundStyle(Theme.onPrimary)
            .frame(width: 64, height: 64)
            .background(Theme.onPrimary.opacity(0.12), in: Circle())
            .accessibilityHidden(true)
    }

    private var tonightCopy: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(meal.recipeName)
                .themeText(.displayLgMobile)
                .foregroundStyle(captionColor)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 8) {
                Label("\(meal.minutes) dk", systemImage: "clock")
                Text("\(meal.servings) kişilik")
                if meal.isCooked {
                    Text("Pişti")
                }
            }
            .themeText(.monoSm)
            .foregroundStyle(captionColor)
            if !meal.reason.isEmpty {
                Text(meal.reason)
                    .themeText(.bodySm)
                    .foregroundStyle(captionColor.opacity(0.92))
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let pantryTitle, meal.badgeTitle != nil {
                Text(pantryTitle)
                    .themeText(.labelSm)
                    .foregroundStyle(captionColor)
            }
            if meal.showsSkippedChrome {
                Text(SkipControl.title(isSkipped: true))
                    .themeText(.labelSm)
                    .foregroundStyle(hasPhoto ? Theme.primary : Theme.onPrimary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(hasPhoto ? Theme.surfaceContainerLowest : Theme.onPrimary.opacity(0.16), in: Capsule())
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(
            "\(title). \(meal.recipeName). \(meal.minutes) dakika. \(meal.servings) kişilik\(meal.showsSkippedChrome ? ". Atlandı" : "")"
        )
    }
}
