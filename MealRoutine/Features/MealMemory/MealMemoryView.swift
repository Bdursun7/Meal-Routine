import SwiftData
import SwiftUI

enum MealMemoryScreen: String, CaseIterable, Identifiable {
    case memory
    case history

    var id: String { rawValue }

    var title: String {
        switch self {
        case .memory: "Yemek hafızan"
        case .history: "Pişirme geçmişi"
        }
    }
}

enum MealMemoryBucket: String, CaseIterable, Identifiable {
    case loved
    case okay
    case never

    var id: String { rawValue }

    var title: String {
        switch self {
        case .loved: "Sevdiklerim"
        case .okay: "İdare eder"
        case .never: "Asla"
        }
    }

    var rating: MealRating {
        switch self {
        case .loved: .loved
        case .okay: .okay
        case .never: .never
        }
    }
}

private struct MealMemoryEntry: Identifiable {
    var slug: String
    var name: String
    var timesCooked: Int
    var rating: MealRating
    var bucket: MealMemoryBucket
    var recipe: Recipe?

    var id: String { slug }
}

struct MealMemoryView: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var recipes: [Recipe]
    @Query private var feedback: [RecipeFeedback]
    @Query private var memories: [MealMemory]
    @Query private var prefs: [UserPrefs]
    @State private var viewModel = MealMemoryViewModel()
    @State private var bucket: MealMemoryBucket
    @State private var screen: MealMemoryScreen = .memory

    init(initialBucket: MealMemoryBucket = .loved) {
        _bucket = State(initialValue: initialBucket)
    }

    var body: some View {
        let stored = prefs.min { $0.createdAt < $1.createdAt }
        let summary = viewModel.summary(
            recipes: recipes,
            feedback: feedback,
            memories: memories,
            prefs: stored
        )
        let entries = memoryEntries
        VStack(alignment: .leading, spacing: Theme.gutterMD) {
            MRSegmentedControl(
                items: MealMemoryScreen.allCases,
                selection: $screen,
                accessibilityLabel: "Yemek hafızası ekranı"
            ) { $0.title }
            .padding(.horizontal, Theme.pageMargin)
            .padding(.top, Theme.gutterSM)
            if screen == .history {
                CookingHistoryView()
            } else {
                memoryScroll(summary: summary, entries: entries)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(Theme.background.ignoresSafeArea())
        .mrLeadingTitle("Yemek Hafızam")
        .mealDismissKeyboardOnScroll()
        .alert("Yemek hafızasını sıfırla?", isPresented: $viewModel.isConfirmingReset) {
            Button("Sıfırla", role: .destructive) {
                viewModel.reset(in: modelContext)
            }
            Button("Vazgeç", role: .cancel) {}
        } message: {
            Text("Öğrenilen kayıtlar silinir. Kurulum tercihlerin kalır.")
        }
        .alert("Kaydedilemedi", isPresented: errorIsPresented) {
            Button("Tamam", role: .cancel) {}
        } message: {
            Text(viewModel.errorMessage ?? "")
        }
        .onAppear {
            if !summary.patterns.isEmpty {
                Analytics.trackOnce(.mealPatternViewed)
            }
        }
    }

    private func memoryScroll(summary: MealMemorySummary, entries: [MealMemoryEntry]) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.gutterXL) {
                Text("Pişirdiğin ve puanladığın akşamlar burada toplanır.")
                    .themeText(.bodyMd)
                    .foregroundStyle(Theme.onSurfaceVariant)
                    .fixedSize(horizontal: false, vertical: true)
                if let message = viewModel.statusMessage {
                    InlineSaveFeedback(notice: .success(message))
                }
                if !summary.hasHistory {
                    WarmEmptyState(
                        title: "Hafızan burada birikecek",
                        message: "Birkaç akşam pişirince sevdiklerin, idare edenler ve asla demediklerin burada belirir.",
                        symbolName: "fork.knife",
                        accentSymbolName: "heart",
                        isCompact: true
                    )
                    historyLink
                } else {
                    if let pattern = summary.patterns.first {
                        habitBanner(pattern)
                    }
                    MRSegmentedControl(
                        items: MealMemoryBucket.allCases,
                        selection: $bucket,
                        accessibilityLabel: "Yemek hafızası"
                    ) { item in
                        let count = entries.filter { $0.bucket == item }.count
                        return count > 0 ? "\(item.title) (\(count))" : item.title
                    }
                    let visible = entries.filter { $0.bucket == bucket }
                    if visible.isEmpty {
                        WarmEmptyState(
                            title: emptyTitle,
                            message: emptyMessage,
                            symbolName: bucket.rating.systemImage,
                            isCompact: true
                        )
                    } else {
                        ForEach(visible) { entry in
                            memoryCard(entry)
                        }
                    }
                    noteCard("En çok pişirilenler", rows: summary.mostCooked)
                    noteCard("Kaçındığın malzemeler", rows: summary.avoidedIngredients)
                    noteCard("Süresi ağır gelenler", rows: summary.timeConcerns)
                    noteCard("Denediğin yeni tarifler", rows: summary.explored)
                    noteCard("İlk kez giren kategoriler", rows: summary.firstCategories)
                    if summary.patterns.count > 1 {
                        VStack(alignment: .leading, spacing: Theme.gutterSM) {
                            Text("Alışkanlıklar")
                                .themeText(.titleMd)
                                .foregroundStyle(Theme.onSurface)
                            ForEach(Array(summary.patterns.dropFirst())) { pattern in
                                MealPatternCard(pattern: pattern) {
                                    viewModel.dismiss(pattern.id, in: modelContext)
                                }
                            }
                        }
                    }
                    historyLink
                }
                resetBlock
            }
            .padding(Theme.pageMargin)
            .padding(.bottom, Theme.sectionSpacing)
        }
    }

    private var memoryEntries: [MealMemoryEntry] {
        let bySlug = Dictionary(recipes.map { ($0.slug, $0) }, uniquingKeysWith: { first, _ in first })
        return memories.compactMap { memory in
            guard let bucket = Self.bucket(for: memory.snapshot) else { return nil }
            let recipe = bySlug[memory.recipeSlug]
            let name = recipe?.displayName ?? memory.recipeSlug
            return MealMemoryEntry(
                slug: memory.recipeSlug,
                name: name,
                timesCooked: memory.timesCooked,
                rating: bucket.rating,
                bucket: bucket,
                recipe: recipe
            )
        }
        .sorted { lhs, rhs in
            if lhs.timesCooked != rhs.timesCooked { return lhs.timesCooked > rhs.timesCooked }
            return lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
        }
    }

    /// The three filters follow the stored rating. A cook with no rating stays out of them.
    private static func bucket(for snapshot: MealMemorySnapshot) -> MealMemoryBucket? {
        switch snapshot.latestRating {
        case .loved: return .loved
        case .okay: return .okay
        case .never: return .never
        case nil:
            if snapshot.neverAgain { return .never }
            if snapshot.isFavorite { return .loved }
            return nil
        }
    }

    private var emptyTitle: String {
        switch bucket {
        case .loved: "Sevdiğin tarif yok"
        case .okay: "İdare eder listen boş"
        case .never: "Asla listen boş"
        }
    }

    private var emptyMessage: String {
        switch bucket {
        case .loved: "Bir tarife Sevdim dersen burada durur."
        case .okay: "Bir tarife İdare eder dersen burada durur."
        case .never: "Bir tarife Bir daha asla dersen sonraki planlarda çıkmaz ve burada durur."
        }
    }

    private func habitBanner(_ pattern: MealPattern) -> some View {
        HStack(alignment: .top, spacing: Theme.gutterMD) {
            Image(systemName: "sparkles")
                .font(.system(.body, weight: .semibold))
                .foregroundStyle(Theme.primary)
                .frame(width: 40, height: 40)
                .background(Theme.surfaceContainerLowest, in: RoundedRectangle(cornerRadius: Theme.radiusLg, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text("Alışkanlık")
                    .themeText(.titleMd)
                    .foregroundStyle(Theme.onPrimaryContainer)
                Text(pattern.message)
                    .themeText(.bodySm)
                    .foregroundStyle(Theme.onPrimaryContainer)
                    .fixedSize(horizontal: false, vertical: true)
                Button("Bunu gizle") {
                    viewModel.dismiss(pattern.id, in: modelContext)
                }
                .themeText(.labelSm)
                .foregroundStyle(Theme.primary)
                .accessibilityHint("Bu alışkanlığı gizler")
            }
        }
        .padding(Theme.gutterLG)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.primaryContainer.opacity(0.6))
        .clipShape(RoundedRectangle(cornerRadius: Theme.radiusXl, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: Theme.radiusXl, style: .continuous)
                .strokeBorder(Theme.primary.opacity(0.15), lineWidth: 1)
        }
    }

    private func memoryCard(_ entry: MealMemoryEntry) -> some View {
        MRCard(padding: Theme.gutterMD) {
            HStack(alignment: .center, spacing: Theme.gutterMD) {
                NavigationLink {
                    RecipeDetailView(route: RecipeRoute(slug: entry.slug), allowsCookBar: false)
                } label: {
                    HStack(alignment: .center, spacing: Theme.gutterMD) {
                        MemoryPhoto(recipe: entry.recipe, name: entry.name)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(entry.name)
                                .themeText(.titleMd)
                                .foregroundStyle(Theme.onSurface)
                                .lineLimit(2)
                                .multilineTextAlignment(.leading)
                            Text(cookLine(entry.timesCooked))
                                .themeText(.monoSm)
                                .foregroundStyle(Theme.onSurfaceVariant)
                            ratingBadge(entry.rating)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .buttonStyle(.plain)
                .accessibilityHint("Tarifi açar")
                Spacer(minLength: 0)
                Menu {
                    ForEach(MealRating.allCases) { rating in
                        Button {
                            apply(rating, slug: entry.slug)
                        } label: {
                            if entry.rating == rating {
                                Label(rating.title, systemImage: "checkmark")
                            } else {
                                Text(rating.title)
                            }
                        }
                    }
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.system(.body, weight: .semibold))
                        .foregroundStyle(Theme.onSurfaceVariant)
                        .frame(width: 44, height: 44)
                }
                .accessibilityLabel("\(entry.name) puanını değiştir")
            }
        }
    }

    private func cookLine(_ count: Int) -> String {
        if count == 0 { return "Henüz pişirilmedi" }
        if count == 1 { return "1 kez pişirildi" }
        return "\(count) kez pişirildi"
    }

    private func ratingBadge(_ rating: MealRating) -> some View {
        HStack(spacing: 4) {
            Image(systemName: rating.systemImage)
                .accessibilityHidden(true)
            Text(rating.title)
        }
        .themeText(.labelSm)
        .foregroundStyle(rating == .never ? Theme.onErrorContainer : Theme.onSecondaryContainer)
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(rating == .never ? Theme.errorContainer : Theme.secondaryContainer, in: Capsule())
    }

    private func apply(_ rating: MealRating, slug: String) {
        do {
            try WeekPlanService.recordFeedback(slug: slug, rating: rating, cooked: false, in: modelContext)
            viewModel.statusMessage = "Puan güncellendi: \(rating.title)."
        } catch {
            viewModel.errorMessage = error.localizedDescription
        }
    }

    @ViewBuilder
    private func noteCard(_ title: String, rows: [String]) -> some View {
        if !rows.isEmpty {
            VStack(alignment: .leading, spacing: Theme.gutterSM) {
                Text(title)
                    .themeText(.titleMd)
                    .foregroundStyle(Theme.onSurface)
                MRCard {
                    VStack(alignment: .leading, spacing: Theme.gutterSM) {
                        ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                            Text(row)
                                .themeText(.bodyMd)
                                .foregroundStyle(Theme.onSurface)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            }
        }
    }

    private var historyLink: some View {
        NavigationLink {
            MealHistoryView()
        } label: {
            HStack {
                Text("Hafıza günlüğü")
                    .themeText(.titleMd)
                    .foregroundStyle(Theme.onSurface)
                Spacer()
                Image(systemName: "chevron.right")
                    .foregroundStyle(Theme.onSurfaceVariant)
                    .accessibilityHidden(true)
            }
            .padding(Theme.gutterLG)
            .background(Theme.surfaceContainerLowest)
            .clipShape(RoundedRectangle(cornerRadius: Theme.radiusXl, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private var resetBlock: some View {
        VStack(alignment: .leading, spacing: Theme.gutterSM) {
            Button("Yemek hafızasını sıfırla", role: .destructive) {
                viewModel.isConfirmingReset = true
            }
            .buttonStyle(.mr(.destructive, expands: true))
            Text("Pişirme geçmişi, puanlar ve öğrenilen sinyaller silinir. Ev halkı, süre ve sevmediğin malzemeler kalır. Bu haftanın planı durur.")
                .themeText(.bodySm)
                .foregroundStyle(Theme.onSurfaceVariant)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var errorIsPresented: Binding<Bool> {
        Binding(
            get: { viewModel.errorMessage != nil },
            set: { isPresented in
                if !isPresented { viewModel.errorMessage = nil }
            }
        )
    }
}

private struct MemoryPhoto: View {
    var recipe: Recipe?
    var name: String
    @State private var isPhotoShown = false

    var body: some View {
        Group {
            if let recipe {
                RecipePhotoView(
                    urlString: recipe.photoURL,
                    author: recipe.photoAuthor,
                    license: recipe.photoLicense,
                    layout: .thumbnail,
                    loadsPhoto: true,
                    localImagePath: recipe.sourceImagePath,
                    isPhotoShown: $isPhotoShown
                )
            } else {
                Text(String(name.prefix(1)).uppercased(with: Locale(identifier: "tr_TR")))
                    .themeText(.titleMd)
                    .foregroundStyle(Theme.onPrimaryContainer)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Theme.primaryContainer)
            }
        }
        .frame(width: 72, height: 72)
        .clipShape(RoundedRectangle(cornerRadius: Theme.radiusLg, style: .continuous))
        .accessibilityHidden(true)
    }
}
