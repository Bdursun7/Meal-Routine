import SwiftData
import SwiftUI

/// Recent behavior rows. Cook bar stays off; this is history, not Bu Hafta.
struct MealHistoryView: View {
    @Query(sort: \MealBehaviorEvent.createdAt, order: .reverse) private var events: [MealBehaviorEvent]
    @Query private var recipes: [Recipe]

    var body: some View {
        Group {
            if events.isEmpty {
                ContentUnavailableView {
                    Label("Henüz kayıt yok", systemImage: "clock")
                } description: {
                    Text("Pişirme, değiştirme ve puanlar burada birikir.")
                }
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: Theme.gutterMD) {
                        ForEach(Array(events.prefix(40)), id: \.uuid) { event in
                            NavigationLink {
                                RecipeDetailView(route: RecipeRoute(slug: event.recipeSlug), allowsCookBar: false)
                            } label: {
                                MRCard {
                                    HStack(spacing: Theme.gutterSM) {
                                        VStack(alignment: .leading, spacing: 4) {
                                            Text(name(event.recipeSlug))
                                                .themeText(.titleMd)
                                                .foregroundStyle(Theme.onSurface)
                                            Text("\(title(event.eventType)) · \(Self.mediumDate(event.createdAt))")
                                                .themeText(.bodySm)
                                                .foregroundStyle(Theme.onSurfaceVariant)
                                        }
                                        Spacer(minLength: Theme.gutterSM)
                                        Image(systemName: "chevron.right")
                                            .font(.system(size: 13, weight: .semibold))
                                            .foregroundStyle(Theme.onSurfaceVariant)
                                    }
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(Theme.pageMargin)
                }
            }
        }
        .mrLeadingTitle("Hafıza günlüğü")
        .navigationBarTitleDisplayMode(.inline)
        .mealCanvas()
    }

    private func name(_ slug: String) -> String {
        recipes.first { $0.slug == slug }?.displayName ?? slug
    }

    private static func mediumDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "tr_TR")
        formatter.dateStyle = .medium
        formatter.timeStyle = .none
        return formatter.string(from: date)
    }

    private func title(_ event: MealBehaviorEventType) -> String {
        switch event {
        case .viewed: "Görüldü"
        case .selected: "Plana alındı"
        case .cooked: "Pişirildi"
        case .replaced: "Değiştirildi"
        case .skipped: "Atlandı"
        case .loved: "Sevildi"
        case .okay: "İdare eder"
        case .neverAgain: "Bir daha asla"
        case .favorited: "Favorilere eklendi"
        case .imported: "İçe aktarıldı"
        case .edited: "Düzenlendi"
        }
    }
}
