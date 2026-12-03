import SwiftData
import SwiftUI

struct RecipeListView: View {
    var isTabSelected: Bool
    @Environment(\.modelContext) private var modelContext
    @Query private var recipes: [Recipe]
    @Query private var feedback: [RecipeFeedback]
    @Query private var memories: [MealMemory]
    @Query private var prefs: [UserPrefs]
    @State private var viewModel = RecipeListViewModel()
    @State private var household = HouseholdSession.shared
    @State private var discovery = DiscoveryViewModel()
    @State private var allowsPhotos = false
    @State private var showsCatalog = false
    @State private var scrolledSlug: String?
    @State private var router = CollectionRouter.shared

    var body: some View {
        NavigationStack {
            Group {
                if isTabSelected && showsCatalog {
                    selectedCatalog
                } else {
                    Theme.canvas
                }
            }
            .navigationTitle("Tarifler")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Picker("Sıralama", selection: sortBinding) {
                            ForEach(RecipeLibrarySort.allCases) { item in
                                Text(item.title).tag(item)
                            }
                        }
                    } label: {
                        Image(systemName: "arrow.up.arrow.down")
                    }
                    .accessibilityLabel("Sıralama")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        router.editor = .newRecipe
                    } label: {
                        Image(systemName: "plus")
                    }
                    .accessibilityLabel("Yeni tarif")
                }
            }
            .navigationDestination(for: RecipeRoute.self) { route in
                RecipeDetailView(route: route, allowsCookBar: false)
            }
            .navigationDestination(isPresented: openSlugIsPresented) {
                if let slug = router.openSlug {
                    RecipeDetailView(route: RecipeRoute(slug: slug), allowsCookBar: false)
                }
            }
            .alert("Kaydedilemedi", isPresented: alertIsPresented) {
                Button("Tamam", role: .cancel) {}
            } message: {
                Text(viewModel.errorMessage ?? "")
            }
        }
        .task(id: isTabSelected) {
            if !isTabSelected {
                showsCatalog = false
                allowsPhotos = false
                return
            }
            await Task.yield()
            guard !Task.isCancelled else { return }
            showsCatalog = true
            try? await Task.sleep(for: TabSwitchTiming.settle)
            guard !Task.isCancelled else { return }
            allowsPhotos = true
            if !discoverySections.isEmpty {
                Analytics.trackOnce(.personalizedRecommendationViewed)
            }
        }
    }

    @ViewBuilder
    private var selectedCatalog: some View {
        @Bindable var viewModel = self.viewModel
        let ratings = FeedbackIndex.latestRatings(in: feedback)
        let visible = viewModel.filtered(recipes, ratings: ratings, memories: memories)
        let memoryBySlug = Dictionary(memories.map { ($0.recipeSlug, $0) }, uniquingKeysWith: { first, _ in first })
        Group {
            if recipes.isEmpty {
                    WarmEmptyState(
                        title: "Tarifler yolda",
                        message: "Katalog açılınca akşam yemekleri burada listelenir.",
                        symbolName: "book.closed",
                        accentSymbolName: "fork.knife"
                    )
                } else {
                    List {
                        Section {
                            RecipeFilterBar(
                                category: $viewModel.category,
                                cookTime: $viewModel.cookTime,
                                lovedOnly: $viewModel.lovedOnly,
                                library: $viewModel.library,
                                showsClear: viewModel.hasActiveFilters,
                                onClear: viewModel.clearFilters
                            )
                        }
                        if !viewModel.hasActiveFilters {
                            PersonalizedDiscoveryView(sections: discoverySections, loadsPhoto: allowsPhotos) { slug in
                                recipes.first { $0.slug == slug }
                            }
                        }
                        if visible.isEmpty {
                            Section {
                                recipeSearchEmpty
                            }
                        } else {
                            recipeSections(visible, ratings: ratings, memoryBySlug: memoryBySlug)
                        }
                    }
                    .mealCanvas()
                    .searchable(
                        text: $viewModel.searchText,
                        placement: .navigationBarDrawer(displayMode: .always),
                        prompt: "Tarif ara"
                    )
                    .scrollPosition(id: $scrolledSlug)
                }
        }
    }

    private var discoverySections: [DiscoverySection] {
        discovery.sections(
            recipes: recipes,
            feedback: feedback,
            memories: memories,
            prefs: prefs.min { $0.createdAt < $1.createdAt }
        )
    }

    @ViewBuilder
    private func recipeSections(
        _ visible: [Recipe],
        ratings: [String: MealRating],
        memoryBySlug: [String: MealMemory]
    ) -> some View {
        let showGroups = viewModel.library == .all && !viewModel.hasSearchText && viewModel.category == .all
        if showGroups {
            let trying = visible.filter { !$0.isBundledCatalog && $0.collectionState == .savedToTry }
            let ready = visible.filter { !$0.isBundledCatalog && $0.collectionState == .readyToCook }
            let bundled = visible.filter(\.isBundledCatalog)
            let shared = household.isHouseholdMode ? household.snapshot.recipeProjections.filter { projection in
                HouseholdRecipeAccess.visibleForPlanning([projection]).count == 1
                    && projection.ownerUserId != household.account?.id
                    && !visible.contains { $0.slug == projection.slug && !$0.isBundledCatalog }
            } : []
            if !shared.isEmpty {
                Section("Evde planlanabilir") {
                    ForEach(shared) { projection in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(projection.title)
                                .font(.body.weight(.semibold))
                            Text("Planlamada kullanılabilir. Sahiplik eşinde kalır.")
                                .font(.footnote)
                                .foregroundStyle(Theme.secondaryText)
                        }
                        .accessibilityElement(children: .combine)
                        .accessibilityLabel("\(projection.title). Ev planında görünür. Kişisel koleksiyonuna kopyalanmaz.")
                    }
                }
            }
            if !trying.isEmpty {
                Section("Denenecek · \(trying.count)") {
                    recipeRows(trying, ratings: ratings, memoryBySlug: memoryBySlug)
                }
            }
            if !ready.isEmpty {
                Section("Pişirmeye hazır") {
                    recipeRows(ready, ratings: ratings, memoryBySlug: memoryBySlug)
                }
            }
            if !bundled.isEmpty {
                Section(viewModel.hasChipFilters ? "Sonuçlar" : "Katalog") {
                    recipeRows(bundled, ratings: ratings, memoryBySlug: memoryBySlug)
                }
            }
        } else {
            Section(viewModel.hasActiveFilters ? "Sonuçlar" : "Tüm tarifler") {
                recipeRows(visible, ratings: ratings, memoryBySlug: memoryBySlug)
            }
        }
    }

    @ViewBuilder
    private func recipeRows(
        _ recipes: [Recipe],
        ratings: [String: MealRating],
        memoryBySlug: [String: MealMemory]
    ) -> some View {
        ForEach(recipes, id: \.slug) { recipe in
            let memory = memoryBySlug[recipe.slug]
            RecipeListRow(
                recipe: recipe,
                isLoved: ratings[recipe.slug] == .loved,
                badges: RecipeCollectionLabels.badges(for: recipe),
                loadsPhoto: allowsPhotos,
                onToggleFavorite: {
                    viewModel.toggleFavorite(
                        slug: recipe.slug,
                        isLoved: ratings[recipe.slug] == .loved,
                        in: modelContext
                    )
                }
            )
        }
    }

    private var recipeSearchEmpty: some View {
        let searching = viewModel.hasSearchText
        let filtering = viewModel.hasChipFilters
        let title = viewModel.library == .savedToTry && !searching ? "Denenecek tarif yok" : (searching ? "Sonuç yok" : "Bu süzgeçte tarif yok")
        let message: String
        if viewModel.library == .savedToTry && !searching {
            message = "Paylaş menüsünden bir tarifi Deneyeceğim diye kaydedebilirsin."
        } else if searching && filtering {
            message = "Bu arama ve süzgeçle eşleşen tarif yok."
        } else if searching {
            message = "Bu aramayla eşleşen tarif yok."
        } else {
            message = "Filtreleri temizleyince bütün katalog geri gelir."
        }
        let actionTitle = searching && !filtering ? "Aramayı temizle" : "Filtreleri temizle"
        return WarmEmptyState(
            title: title,
            message: message,
            symbolName: searching ? "magnifyingglass" : "line.3.horizontal.decrease.circle",
            accentSymbolName: "book.closed",
            actionTitle: actionTitle,
            action: { viewModel.clearFilters() },
            isCompact: true
        )
        .listRowBackground(Theme.cardSurface)
    }

    private var sortBinding: Binding<RecipeLibrarySort> {
        Binding(
            get: { viewModel.sort },
            set: { viewModel.sort = $0 }
        )
    }

    private var openSlugIsPresented: Binding<Bool> {
        Binding(
            get: { router.openSlug != nil },
            set: { isPresented in
                if !isPresented { router.openSlug = nil }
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
}

private struct RecipeFilterBar: View {
    @Binding var category: RecipeBrowseCategory
    @Binding var cookTime: RecipeCookTimeFilter
    @Binding var lovedOnly: Bool
    @Binding var library: RecipeLibraryScope
    var showsClear: Bool
    var onClear: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Kategori")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            HorizontalChipRow {
                ForEach(RecipeBrowseCategory.allCases) { item in
                    FilterChip(
                        title: item.title,
                        isSelected: category == item,
                        hint: "Kategoriye göre süzer"
                    ) {
                        category = item
                    }
                }
            }

            Text("Koleksiyon")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            HorizontalChipRow {
                ForEach(RecipeLibraryScope.allCases) { item in
                    FilterChip(title: item.title, isSelected: library == item, hint: "Koleksiyona göre süzer") {
                        library = item
                    }
                }
            }

            Text("Süre ve favoriler")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            HorizontalChipRow {
                ForEach(RecipeCookTimeFilter.allCases) { item in
                    FilterChip(
                        title: item.title,
                        isSelected: cookTime == item,
                        accessibilityTitle: item.accessibilityTitle,
                        hint: "Pişirme süresine göre süzer"
                    ) {
                        cookTime = item
                    }
                }
                FilterChip(
                    title: "Sevdiklerim",
                    isSelected: lovedOnly,
                    hint: "Yalnızca sevdiğin tarifleri gösterir"
                ) {
                    lovedOnly.toggle()
                }
            }

            if showsClear {
                Button("Filtreleri temizle", action: onClear)
                    .font(.subheadline.weight(.semibold))
                    .frame(minHeight: 44)
                    .accessibilityHint("Aramayı, kategoriyi, süreyi ve favori filtresini sıfırlar")
            }
        }
        .padding(.vertical, 4)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct RecipeListRow: View {
    var recipe: Recipe
    var isLoved: Bool
    var badges: [String] = []
    var loadsPhoto: Bool
    var onToggleFavorite: () -> Void
    @State private var isPhotoShown = false

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            NavigationLink(value: RecipeRoute(slug: recipe.slug)) {
                HStack(alignment: .top, spacing: 12) {
                    RecipePhotoView(
                        urlString: recipe.photoURL,
                        author: recipe.photoAuthor,
                        license: recipe.photoLicense,
                        layout: .thumbnail,
                        loadsPhoto: loadsPhoto,
                        localImagePath: recipe.sourceImagePath,
                        isPhotoShown: $isPhotoShown
                    )
                    VStack(alignment: .leading, spacing: 4) {
                        Text(recipe.displayName)
                            .font(.headline)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(rowSubtitle(recipe))
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                        if !badges.isEmpty {
                            Text(badges.joined(separator: " · "))
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(Theme.accent)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        if isPhotoShown {
                            RecipePhotoCreditText(
                                urlString: recipe.photoURL,
                                author: recipe.photoAuthor,
                                license: recipe.photoLicense,
                                style: .compact,
                                omitBundledCredit: true
                            )
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 2)
                }
                .contentShape(Rectangle())
            }
            .accessibilityIdentifier("recipe.row.\(recipe.slug)")
            .accessibilityHint("Tarif detayını açar")

            Button(action: onToggleFavorite) {
                Image(systemName: isLoved ? "heart.fill" : "heart")
                    .font(.title3)
                    .foregroundStyle(isLoved ? Theme.accent : Color.secondary)
                    .frame(minWidth: 44, minHeight: 44)
            }
            .buttonStyle(.borderless)
            .accessibilityLabel(isLoved ? "Favorilerde" : "Favorilere ekle")
            .accessibilityHint(isLoved ? "Sevdiklerim listesinden çıkarır" : "Pişirmeden Sevdiklerime ekler")
        }
        .padding(.vertical, 4)
        .listRowBackground(Theme.card)
    }

    private func rowSubtitle(_ recipe: Recipe) -> String {
        if !recipe.isBundledCatalog && recipe.collectionState == .savedToTry {
            let source = RecipeSourceService.displayName(
                platform: recipe.sourcePlatform ?? .unknown,
                sourceTitle: recipe.sourceTitle,
                url: recipe.sourceURL
            )
            if let savedAt = recipe.savedAt {
                return "\(source) · \(savedAt.formatted(date: .abbreviated, time: .omitted))"
            }
            return source
        }
        let time = recipe.timeIsUnknown ? "Süre yok" : "\(recipe.totalMinutes) dk"
        return "\(time) · \(DifficultyLabel.turkish(recipe.difficulty)) · \(RegionLabel.turkish(recipe.country))"
    }
}
