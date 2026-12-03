import Foundation
import Observation
import SwiftData

/// Short-lived proof that a rating was written. Shown after the prompt closes.
struct SavedRatingNotice: Equatable, Identifiable {
    var id = UUID()
    var rating: MealRating

    var message: String {
        "Kaydedildi · \(rating.title)"
    }
}

@MainActor
@Observable
final class RecipeDetailViewModel {
    var isShowingRatingPrompt = false
    var errorMessage: String?
    var savedNotice: SavedRatingNotice?
    var portionStatusMessage: String?
    var cookStockMealID: UUID?
    var cookShortages: [PantryCookShortage] = []
    /// One line after the cook sheet closes. Nil while the sheet is up.
    var cookNotice: String?
    /// One line after missing ingredients are written onto the market list.
    var groceryNotice: String?
    private var pendingCooked = false
    private var pendingPlannedMealUUID: UUID?
    private var isSavingRating = false

    /// Asks for a rating after cooking. The meal is marked cooked only when a rating is saved,
    /// so cancel writes neither `cookedAt` nor `RecipeFeedback`.
    func markCooked(plannedMealUUID: UUID?) {
        pendingCooked = true
        pendingPlannedMealUUID = plannedMealUUID
        savedNotice = nil
        isShowingRatingPrompt = true
    }

    /// Opens the same prompt to replace an existing rating, without a new cook mark.
    func presentRatingChange() {
        pendingCooked = false
        pendingPlannedMealUUID = nil
        savedNotice = nil
        isShowingRatingPrompt = true
    }

    func cancelRating() {
        pendingCooked = false
        pendingPlannedMealUUID = nil
        isShowingRatingPrompt = false
    }

    func saveRating(
        rating: MealRating,
        reasons: [FeedbackReason] = [],
        slug: String,
        in context: ModelContext
    ) {
        guard isShowingRatingPrompt, !isSavingRating else { return }
        isSavingRating = true
        defer { isSavingRating = false }
        do {
            if pendingCooked {
                cookNotice = nil
                cookStockMealID = try markPendingMealCooked(slug: slug, in: context)
            }
            try WeekPlanService.recordFeedback(
                slug: slug,
                rating: rating,
                cooked: pendingCooked,
                reasons: reasons,
                in: context
            )
            pendingCooked = false
            pendingPlannedMealUUID = nil
            isShowingRatingPrompt = false
            savedNotice = SavedRatingNotice(rating: rating)
            Analytics.track(.recipeRated)
            Analytics.track(.mealFeedbackGiven)
            if rating == .loved {
                Analytics.track(.recipeLoved)
            } else if rating == .never {
                Analytics.track(.recipeDisliked)
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Loved is the favorite list. Adding one does not require a new cook.
    func toggleFavorite(isLoved: Bool, slug: String, in context: ModelContext) {
        do {
            try WeekPlanService.setFavorite(slug: slug, loved: !isLoved, in: context)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    @discardableResult
    private func markPendingMealCooked(slug: String, in context: ModelContext) throws -> UUID? {
        if let pendingPlannedMealUUID {
            try WeekPlanService.markCooked(uuid: pendingPlannedMealUUID, in: context)
            HouseholdSession.shared.noteCooked(mealID: pendingPlannedMealUUID, in: context)
            return pendingPlannedMealUUID
        } else if let week = try WeekPlanService.currentWeek(in: context),
                  let meal = week.meals.first(where: { $0.recipeSlug == slug }) {
            try WeekPlanService.markCooked(uuid: meal.uuid, in: context)
            HouseholdSession.shared.noteCooked(mealID: meal.uuid, in: context)
            return meal.uuid
        }
        return nil
    }

    func declineCookStock() {
        cookStockMealID = nil
        cookShortages = []
    }

    func confirmCookStock(
        needs: [PantryCookNeed],
        excluded: Set<Int> = [],
        splits: [Int: [String: Double]] = [:],
        in context: ModelContext
    ) {
        guard let cookStockMealID else { return }
        let outcome = PantryStockSideEffects.confirmCook(
            mealId: cookStockMealID,
            needs: needs,
            excludedNeedIndexes: excluded,
            splits: splits,
            in: context
        )
        if outcome.deferred {
            cookNotice = PantryCopy.cookDeferred
        } else if outcome.skippedByPartner {
            cookNotice = PantryCopy.cookAlready
        } else {
            let count = Set(outcome.deductions.map(\.ingredientId)).count
            cookNotice = count > 0 ? PantryCopy.cookConfirmed(count) : PantryCopy.cookUnchanged
        }
        cookShortages = []
        self.cookStockMealID = nil
    }

    func dismissCookNotice() {
        cookNotice = nil
    }

    func dismissGroceryNotice() {
        groceryNotice = nil
    }

    /// Writes each missing ingredient onto the current week's market list.
    /// A line without a scaled amount is added as 1 of its own unit.
    func addMissingIngredients(_ lines: [PantryCookNeed], in context: ModelContext) {
        guard !lines.isEmpty else { return }
        var added = 0
        for line in lines {
            let quantity = line.quantity > 0 ? line.quantity : 1
            let wrote = PantryStockSideEffects.addFinishedToMarket(
                name: line.displayName,
                ingredientId: line.ingredientId,
                quantity: quantity,
                unit: line.unit,
                in: context
            )
            if wrote { added += 1 }
        }
        if added > 0 {
            groceryNotice = added == 1
                ? "1 eksik malzeme markete eklendi."
                : "\(added) eksik malzeme markete eklendi."
        } else {
            errorMessage = "Eksikler markete eklenemedi. Önce bu haftanın planı gerekli."
        }
    }

    /// "Bir daha asla" without a new cook mark. Tapping it again clears the rating to okay.
    func toggleDislike(isDisliked: Bool, slug: String, in context: ModelContext) {
        do {
            try WeekPlanService.recordFeedback(
                slug: slug,
                rating: isDisliked ? .okay : .never,
                cooked: false,
                in: context
            )
            Analytics.track(.recipeRated)
            if !isDisliked {
                Analytics.track(.recipeDisliked)
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func addCookShortage(_ shortage: PantryCookShortage, in context: ModelContext) {
        PantryStockSideEffects.addMissing(shortage, in: context)
        cookShortages.removeAll { $0.ingredientId == shortage.ingredientId && $0.unit == shortage.unit }
    }

    func dismissSavedNotice() {
        savedNotice = nil
    }

    /// Saves one ingredient check for this recipe or planned evening, then refreshes Market.
    func setIngredientChecked(
        isChecked: Bool,
        mealUUID: UUID?,
        recipeSlug: String,
        ingredientId: String,
        sortIndex: Int,
        quantity: Double?,
        unit: String,
        in context: ModelContext
    ) {
        do {
            try GroceryListService.setIngredientCheck(
                mealUUID: mealUUID,
                recipeSlug: recipeSlug,
                ingredientId: ingredientId,
                sortIndex: sortIndex,
                isChecked: isChecked,
                quantity: quantity,
                unit: unit,
                in: context
            )
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Persists the stepper count for this screen.
    /// A planned evening overrides only that meal. Otherwise the household default
    /// is locked and copied onto every evening of the open week.
    func savePortions(servings: Int, mealUUID: UUID?, in context: ModelContext) {
        let count = HouseholdSizeLimits.clamped(servings)
        errorMessage = nil
        do {
            if let mealUUID {
                try PortionSaveService.saveMealServings(count, mealUUID: mealUUID, in: context)
                portionStatusMessage = "Bu akşam \(count) kişilik kaydedildi. Market listesi güncellendi."
            } else {
                try PortionSaveService.saveHouseholdSize(count, in: context)
                portionStatusMessage = "Ev halkı \(count) kişilik kaydedildi. Bu haftanın akşamları ve market listesi güncellendi."
            }
        } catch {
            portionStatusMessage = nil
            errorMessage = error.localizedDescription
        }
    }
}
