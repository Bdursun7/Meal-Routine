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
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var pantryStock: [PantryPlanningStock] {
        let householdID = household.snapshot.household?.id
        return pantryItems.filter { $0.householdID == householdID && $0.quantity > 0 }.map { $0.planningStock }
    }

    private var householdSize: Int {
        let stored = prefs.min { $0.createdAt < $1.createdAt }?.householdSize ?? 2
        return HouseholdSizeLimits.clamped(stored)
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
            .background(Theme.canvas)
            .navigationDestination(for: RecipeRoute.self) { route in
                RecipeDetailView(route: route, allowsCookBar: true)
            }
            .sheet(item: $replacingMeal) { meal in
                SmartReplacementView(mealID: meal.id)
            }
            .alert(
                "İşlem tamamlanamadı",
                isPresented: alertIsPresented
            ) {
                Button("Tamam", role: .cancel) {}
            } message: {
                Text(viewModel.alertMessage ?? "")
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
                    VStack(alignment: .leading, spacing: Theme.cardGap) {
                        syncBanner
                        WarmEmptyState(
                        title: household.isHouseholdMode ? "Ortak hafta henüz yok" : "Bu hafta henüz kurulmadı",
                        message: household.isHouseholdMode
                            ? "İkiniz de bakabileceğiniz bir plan kuralım. Kişisel hafızanız yerinde kalır."
                            : "Akşamlarını birlikte seçelim. Süre sınırını yükseltmek veya sevmediğin malzemeleri azaltmak yeni tarifler açar.",
                        symbolName: "calendar",
                        accentSymbolName: "fork.knife",
                        actionTitle: household.isHouseholdMode ? "Ortak planı kur" : "Planı yeniden kur",
                        action: {
                            if household.isHouseholdMode {
                                household.generateSharedWeek(in: modelContext)
                            } else {
                                viewModel.regenerate(in: modelContext)
                            }
                        }
                    )
                    }
                } else {
                    ScrollView {
                        VStack(alignment: .leading, spacing: Theme.sectionGap) {
                            syncBanner
                            VStack(alignment: .leading, spacing: Theme.cardGap) {
                                if household.isHouseholdMode {
                                    householdHeader
                                }
                                progressCard(summary)
                                if !planExplanation.isEmpty {
                                    explanationCard(planExplanation)
                                }
                                if let featured {
                                    TonightDinnerCard(
                                        meal: featured,
                                        recipe: recipes.first { $0.slug == featured.slug },
                                        title: viewModel.featuredEveningTitle(for: featured),
                                        isWorking: viewModel.isWorking,
                                        loadsPhoto: allowsPhotos,
                                        onReplace: { replacingMeal = ReplacingMeal(id: featured.id) }
                                    )
                                }
                                if let pattern = memoryPattern(storedPrefs) {
                                    patternCard(pattern)
                                } else if let insight = viewModel.preferenceInsight(recipes: recipes, feedback: feedback) {
                                    insightCard(insight)
                                }
                            }
                            VStack(alignment: .leading, spacing: Theme.cardGap) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Haftanın akşamları")
                                        .font(.title3.weight(.semibold))
                                        .foregroundStyle(Theme.textCharcoal)
                                    Text("Her akşam kendi kartında")
                                        .font(.footnote)
                                        .foregroundStyle(Theme.secondaryText)
                                }
                                .accessibilityElement(children: .combine)
                                ForEach(meals) { meal in
                                    WeekMealCard(
                                        meal: meal,
                                        recipe: recipes.first { $0.slug == meal.slug },
                                        isWorking: viewModel.isWorking,
                                        loadsPhoto: allowsPhotos,
                                        onReplace: { replacingMeal = ReplacingMeal(id: meal.id) },
                                        onSkip: { viewModel.skip(uuid: meal.id, in: modelContext) },
                                        onReact: { kind in
                                            household.setReaction(kind, mealID: meal.id, in: modelContext)
                                        }
                                    )
                                    .overlay {
                                        if notifications.highlightedMealID?.lowercased() == meal.id.uuidString.lowercased() {
                                            RoundedRectangle(cornerRadius: 16)
                                                .stroke(Theme.accent, lineWidth: 2)
                                                .accessibilityIdentifier("notification.meal")
                                        }
                                    }
                                    if household.showsPartnerControls {
                                        HouseholdPartnerMealControls(mealID: meal.id, session: household)
                                    }
                                }
                            }
                        }
                        .padding(Theme.screenPadding)
                    }
                    .background(Theme.canvas)
                }
        }
        .refreshable {
            await household.refresh(in: modelContext)
            await household.drainPending(in: modelContext)
        }
    }

    @ViewBuilder
    private var syncBanner: some View {
        if household.isHouseholdMode {
            HouseholdSyncStatusLine(
                state: household.syncState,
                lastSyncedAt: household.lastSyncedAt,
                pendingCount: household.pendingOutboxCount,
                onRetry: {
                    Task { await household.refresh(in: modelContext) }
                }
            )
        }
        if let message = household.statusMessage, message == SharedConflictNotice.mealUpdated {
            Text(message)
                .font(.footnote)
                .foregroundStyle(Theme.secondaryText)
                .accessibilityIdentifier("household.syncNotice")
        }
    }

    private var householdHeader: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(HouseholdWeekCopy.headline(members: household.snapshot.members, selfUserId: household.account?.id ?? ""))
                .font(.title3.weight(.semibold))
                .foregroundStyle(Theme.textCharcoal)
            HStack {
                Text("Bu hafta")
                    .font(.subheadline)
                    .foregroundStyle(Theme.secondaryText)
                if HouseholdTestLaunch.showsTestModeControls, testMode.isEnabled {
                    HouseholdTestBadge()
                }
                if let status = household.snapshot.plan?.status {
                    Text(status.title)
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Theme.accent.opacity(0.15), in: Capsule())
                        .accessibilityIdentifier("household.planStatus")
                }
            }
            if household.snapshot.plan?.status == .ready, household.snapshot.plan?.isFinalized != true {
                Button("Planı netleştir") {
                    household.finalize(in: modelContext)
                }
                .buttonStyle(.borderedProminent)
                .tint(Theme.accent)
                .accessibilityHint("Veto kalmadığında haftayı hazır sayar ve partneri bilgilendirir")
            }
            NavigationLink {
                HouseholdSettingsView()
            } label: {
                Text("Ev halkı ayarları")
                    .font(.subheadline.weight(.semibold))
            }
            .accessibilityIdentifier("household.settings")
            .accessibilityHint("Ev halkı, davet ve ortak hafta ayarlarını açar")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .mealCardSurface()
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

    private func progressCard(_ summary: WeekSummaryPresentation) -> some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 12) {
                    WeekProgressRing(cooked: summary.cooked, planned: summary.planned)
                    progressCopy(summary)
                }
            } else {
                HStack(alignment: .center, spacing: 16) {
                    WeekProgressRing(cooked: summary.cooked, planned: summary.planned)
                    progressCopy(summary)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .mealCardSurface(fill: Theme.cardSurface)
        .accessibilityElement(children: .contain)
    }

    private func progressCopy(_ summary: WeekSummaryPresentation) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Haftalık ilerleme")
                .font(.headline)
                .foregroundStyle(Theme.textCharcoal)
            Text("\(summary.cooked)/\(summary.planned) yemek pişirildi")
                .font(.title3.weight(.semibold))
                .foregroundStyle(Theme.textCharcoal)
                .fixedSize(horizontal: false, vertical: true)
            Text("Pişen akşamlar burada birikir.")
                .font(.footnote)
                .foregroundStyle(Theme.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
            ThinSageProgress(value: Double(summary.cooked), total: Double(max(summary.planned, 1)), height: 8)
            if summary.loved > 0 {
                Text("\(summary.loved) sevildi")
                    .font(.footnote)
                    .foregroundStyle(Theme.secondaryText)
            }
            Button {
                onOpenGrocery()
            } label: {
                Label("Market listesi", systemImage: "cart")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(.bordered)
            .tint(Theme.accent)
            .accessibilityHint("Market sekmesini açar")
        }
    }

    private func memoryPattern(_ prefs: UserPrefs?) -> MealPattern? {
        let ratings = FeedbackIndex.latestRatings(in: feedback)
        let index = CatalogIndexCache.warm(recipes: recipes, ratings: ratings)
        let map = Dictionary(memories.map { ($0.recipeSlug, $0.snapshot) }, uniquingKeysWith: { first, _ in first })
        let dismissed = Set(prefs?.dismissedPatternIDs ?? [])
        return MealPatternService.patterns(memories: map, bySlug: index.bySlug, dismissed: dismissed).first
    }

    private func explanationCard(_ text: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Label("Bu haftanın notu", systemImage: "text.quote")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.accent)
            Text(text)
                .font(.body)
                .foregroundStyle(Theme.textCharcoal)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .mealCardSurface()
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Bu haftanın notu. \(text)")
    }

    private func patternCard(_ pattern: MealPattern) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Yemek hafızan", systemImage: "sparkles")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.accent)
            Text(pattern.message)
                .font(.body)
                .foregroundStyle(Theme.textCharcoal)
                .fixedSize(horizontal: false, vertical: true)
            Button("Bunu gizle") {
                viewModel.dismissPattern(pattern.id, in: modelContext)
            }
            .font(.footnote.weight(.semibold))
            .foregroundStyle(Theme.secondaryText)
            .accessibilityHint("Bu çıkarımı bir sonraki plana kadar gizler")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .mealCardSurface()
        .accessibilityElement(children: .combine)
        .onAppear {
            Analytics.trackOnce(.mealPatternViewed)
        }
    }

    private func insightCard(_ insight: PreferenceInsight) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Label(insight.title, systemImage: "sparkles")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.accent)
            Text(insight.message)
                .font(.body)
                .foregroundStyle(Theme.textCharcoal)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .mealCardSurface()
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(insight.title). \(insight.message)")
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
    var isWorking: Bool
    var loadsPhoto: Bool
    var onReplace: () -> Void
    var onSkip: () -> Void
    var onReact: (MealReactionKind) -> Void
    @State private var isPhotoShown = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            NavigationLink(value: RecipeRoute(slug: meal.slug, plannedMealUUID: meal.id)) {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(alignment: .center, spacing: 10) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(meal.dayTitle)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(Theme.accent)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 4)
                                .background(Theme.accent.opacity(0.15), in: Capsule())
                            Text(meal.dateTitle)
                                .font(.footnote)
                                .foregroundStyle(Theme.secondaryText)
                        }
                        Spacer(minLength: 8)
                        if let badge = meal.badgeTitle {
                            FamiliarityBadgeLabel(title: badge)
                        }
                        if meal.isCooked {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.title)
                                .foregroundStyle(Theme.sage)
                                .accessibilityLabel("Pişti")
                        }
                        Image(systemName: "chevron.right")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(Theme.secondaryText)
                            .accessibilityHidden(true)
                    }

                    HStack(alignment: .top, spacing: 12) {
                        RecipePhotoView(
                            urlString: recipe?.photoURL ?? "",
                            author: recipe?.photoAuthor ?? "",
                            license: recipe?.photoLicense ?? "",
                            layout: .thumbnail,
                            loadsPhoto: loadsPhoto,
                            localImagePath: recipe?.sourceImagePath ?? "",
                            isPhotoShown: $isPhotoShown
                        )
                        VStack(alignment: .leading, spacing: 4) {
                            Text(meal.recipeName)
                                .font(.body.weight(.semibold))
                                .foregroundStyle(Theme.textCharcoal)
                            Text("\(meal.minutes) dk · \(meal.servings) kişilik")
                                .font(.footnote)
                                .foregroundStyle(Theme.secondaryText)
                            if let rating = meal.rating {
                                Label(rating.title, systemImage: rating.systemImage)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            if !meal.reason.isEmpty {
                                Text(meal.reason)
                                    .font(.footnote)
                                    .foregroundStyle(Theme.accent)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            if meal.showsSkippedChrome {
                                Text(SkipControl.title(isSkipped: true))
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(Theme.onAccent)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .background(Theme.accent, in: Capsule())
                            }
                            if isPhotoShown {
                                RecipePhotoCreditText(
                                    urlString: recipe?.photoURL ?? "",
                                    author: recipe?.photoAuthor ?? "",
                                    license: recipe?.photoLicense ?? "",
                                    style: .compact,
                                    omitBundledCredit: true
                                )
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint("Tarif detayını açar")

            if let chrome = meal.household {
                HouseholdReactionBar(chrome: chrome, isWorking: isWorking, onReact: onReact)
            }

            if meal.showsSkip {
                AdaptiveActions {
                    replaceButton
                } second: {
                    skipButton
                }
            } else {
                replaceButton
            }
        }
        .padding(16)
        .mealCardSurface()
        .overlay {
            if meal.showsSkippedChrome {
                RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous)
                    .strokeBorder(Theme.accent, lineWidth: 2)
            }
        }
    }

    private var replaceButton: some View {
        Button(meal.household?.needsDecision == true ? "Başka yemek seç" : "Değiştir") {
            onReplace()
        }
        .font(.subheadline.weight(.semibold))
        .buttonStyle(.bordered)
        .buttonBorderShape(.roundedRectangle(radius: Theme.chipRadius))
        .tint(Theme.accent)
        .frame(maxWidth: .infinity, minHeight: 44)
        .disabled(isWorking)
        .accessibilityLabel("Değiştir")
        .accessibilityHint("Bu akşam için alternatif tarifleri açar")
    }

    private var skipButton: some View {
        let skip = SkipControl.appearance(
            isSkipped: meal.isSkipped,
            isCooked: meal.isCooked,
            isWorking: isWorking
        )
        let filled = SkipControl.usesFilledAccent(skip)
        return Button(action: onSkip) {
            Text(SkipControl.title(isSkipped: meal.isSkipped))
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(filled ? Theme.onAccent : Theme.accent)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(
                    filled ? Theme.accent : Color.clear,
                    in: RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
                )
                .overlay {
                    if !filled {
                        RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
                            .strokeBorder(Theme.accent, lineWidth: 1.5)
                    }
                }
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

private struct WeekProgressRing: View {
    var cooked: Int
    var planned: Int
    @ScaledMetric(relativeTo: .headline) private var side: CGFloat = 76

    private var fraction: Double {
        guard planned > 0 else { return 0 }
        return min(1, Double(cooked) / Double(planned))
    }

    var body: some View {
        ZStack {
            Circle()
                .stroke(Theme.sage.opacity(0.22), lineWidth: 10)
            Circle()
                .trim(from: 0, to: fraction)
                .stroke(Theme.sage, style: StrokeStyle(lineWidth: 10, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Text("\(cooked)/\(planned)")
                .font(.headline)
                .foregroundStyle(Theme.ink)
                .minimumScaleFactor(0.6)
                .lineLimit(1)
                .padding(.horizontal, 6)
        }
        .frame(width: min(side, 112), height: min(side, 112))
        .accessibilityHidden(true)
    }
}

private struct TonightDinnerCard: View {
    var meal: WeekMealPresentation
    var recipe: Recipe?
    var title: String
    var isWorking: Bool
    var loadsPhoto: Bool
    var onReplace: () -> Void
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var isPhotoShown = false

    private var hasPhoto: Bool {
        RecipePhoto.hasCardPhoto(
            urlString: recipe?.photoURL ?? "",
            localImagePath: recipe?.sourceImagePath ?? ""
        )
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
                if dynamicTypeSize.isAccessibilitySize || !hasPhoto {
                    HStack(alignment: .center, spacing: 14) {
                        if !hasPhoto { symbolStack }
                        tonightCopy
                    }
                } else {
                    tonightCopy
                }
                AdaptiveActions {
                    NavigationLink(value: RecipeRoute(slug: meal.slug, plannedMealUUID: meal.id)) {
                        Text("Tarifi aç")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Theme.accent)
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .background(Color.white)
                            .clipShape(RoundedRectangle(cornerRadius: Theme.buttonRadius, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("week.open.\(meal.slug)")
                    .accessibilityLabel("Tarifi aç")
                    .accessibilityHint("\(meal.recipeName) tarifini açar")
                } second: {
                    Button("Değiştir", action: onReplace)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.white)
                        .padding(.horizontal, 16)
                        .frame(minHeight: 44)
                        .background(Color.clear)
                        .buttonStyle(.plain)
                        .overlay {
                            RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
                                .strokeBorder(Color.white.opacity(0.9), lineWidth: 1.5)
                        }
                        .disabled(isWorking)
                        .accessibilityLabel("Değiştir")
                        .accessibilityHint("Bu akşam için alternatif tarifleri açar")
                }
            }
            .padding(Theme.screenPadding)
            .padding(.top, hasPhoto ? 28 : 0)
        .frame(maxWidth: .infinity, minHeight: 180, alignment: .bottomLeading)
        .background {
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
                    LinearGradient(
                        colors: [Theme.accent, Theme.accent.opacity(0.82)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                }
            }
            .allowsHitTesting(false)
        }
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
        .clipShape(RoundedRectangle(cornerRadius: Theme.heroCorner, style: .continuous))
        .shadow(color: Theme.elevatedShadow, radius: 12, y: 6)
        .accessibilityElement(children: .contain)
    }

    private var symbolStack: some View {
        ZStack {
            Circle()
                .fill(Color.white.opacity(0.18))
                .frame(width: 88, height: 88)
            Circle()
                .fill(Theme.sage.opacity(0.55))
                .frame(width: 36, height: 36)
                .offset(x: 28, y: -22)
            Image(systemName: "fork.knife")
                .font(.system(size: 32, weight: .semibold))
                .foregroundStyle(Color.white)
            Image(systemName: "leaf.fill")
                .font(.body.weight(.bold))
                .foregroundStyle(Color.white.opacity(0.95))
                .offset(x: 28, y: -22)
        }
        .accessibilityHidden(true)
    }

    private var tonightCopy: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.white.opacity(0.9))
            Text(meal.recipeName)
                .font(.title2.bold())
                .foregroundStyle(Color.white)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 8) {
                Label("\(meal.minutes) dk", systemImage: "clock")
                Text("\(meal.servings) kişilik")
            }
            .font(.footnote.weight(.semibold))
            .foregroundStyle(Color.white)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(Color.white.opacity(0.16), in: Capsule())
            if let badge = meal.badgeTitle {
                FamiliarityBadgeLabel(title: badge, onDarkBackground: true)
            }
            if !meal.reason.isEmpty {
                Text(meal.reason)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Color.white.opacity(0.92))
                    .fixedSize(horizontal: false, vertical: true)
            }
            if meal.isCooked {
                Label("Pişti", systemImage: "checkmark.circle.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.white)
            }
            if meal.showsSkippedChrome {
                Text(SkipControl.title(isSkipped: true))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.accent)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Color.white, in: Capsule())
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(
            "\(title). \(meal.recipeName). \(meal.minutes) dakika. \(meal.servings) kişilik\(meal.showsSkippedChrome ? ". Atlandı" : "")"
        )
    }
}
