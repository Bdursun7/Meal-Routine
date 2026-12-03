import SwiftData
import SwiftUI

struct MealMemoryView: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var recipes: [Recipe]
    @Query private var feedback: [RecipeFeedback]
    @Query private var memories: [MealMemory]
    @Query private var prefs: [UserPrefs]
    @State private var viewModel = MealMemoryViewModel()

    var body: some View {
        let stored = prefs.min { $0.createdAt < $1.createdAt }
        let summary = viewModel.summary(
            recipes: recipes,
            feedback: feedback,
            memories: memories,
            prefs: stored
        )
        List {
            if let message = viewModel.statusMessage {
                Section {
                    InlineSaveFeedback(notice: .success(message))
                }
            }
            if !summary.hasHistory {
                Section {
                    WarmEmptyState(
                        title: "Hafızan burada birikecek",
                        message: "Birkaç akşam pişirince favorilerin, kaçındıkların ve eğilimlerin burada belirir.",
                        symbolName: "fork.knife",
                        accentSymbolName: "heart",
                        isCompact: true
                    )
                    NavigationLink("Hafıza günlüğü") {
                        MealHistoryView()
                    }
                }
            } else {
                nameSection("Favorilerin", rows: summary.favoriteNames)
                nameSection("En çok pişirilenler", rows: summary.mostCooked)
                nameSection("Son sevilenler", rows: summary.recentLoved)
                if summary.patterns.isEmpty {
                    Section("Alışkanlıklar") {
                        Text("En az üç kayıt olmadan kesin bir alışkanlık göstermiyoruz.")
                            .font(.subheadline)
                            .foregroundStyle(Theme.secondaryText)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                } else {
                    Section("Alışkanlıklar") {
                        ForEach(summary.patterns) { pattern in
                            MealPatternCard(pattern: pattern) {
                                viewModel.dismiss(pattern.id, in: modelContext)
                            }
                            .listRowInsets(EdgeInsets(top: 8, leading: 0, bottom: 8, trailing: 0))
                            .listRowBackground(Color.clear)
                        }
                    }
                }
                nameSection("Bir daha asla", rows: summary.neverAgain)
                nameSection("Kaçındığın malzemeler", rows: summary.avoidedIngredients)
                nameSection("Süresi ağır gelenler", rows: summary.timeConcerns)
                nameSection("Denediğin yeni tarifler", rows: summary.explored)
                nameSection("İlk kez giren kategoriler", rows: summary.firstCategories)
            }
            Section {
                if summary.hasHistory {
                    NavigationLink("Hafıza günlüğü") {
                        MealHistoryView()
                    }
                }
                Button("Yemek hafızasını sıfırla", role: .destructive) {
                    viewModel.isConfirmingReset = true
                }
                Text("Pişirme geçmişi, puanlar ve öğrenilen sinyaller silinir. Ev halkı, süre ve sevmediğin malzemeler kalır. Bu haftanın planı durur.")
                    .font(.footnote)
                    .foregroundStyle(Theme.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .navigationTitle("Yemek hafızan")
        .navigationBarTitleDisplayMode(.inline)
        .mealCanvas()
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

    @ViewBuilder
    private func nameSection(_ title: String, rows: [String]) -> some View {
        if !rows.isEmpty {
            Section(title) {
                ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                    Text(row)
                        .foregroundStyle(Theme.textCharcoal)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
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
