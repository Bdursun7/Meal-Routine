import Foundation

/// One member's household-relevant preferences. Each member edits only their own row; everyone reads all rows.
struct HouseholdMemberPreference: Codable, Equatable, Sendable, Identifiable {
    var userId: String
    var avoidedIngredients: [String]
    var maxCookMinutes: Int
    var difficulty: DifficultyPreference
    var preferredCategories: [String]
    var preferredProteins: [String]
    /// 0 means the member has not saved yet. The merge skips unsaved rows.
    var revision: Int
    var baseRevision: Int
    var updatedAt: Date?

    var id: String { userId }
    var isSaved: Bool { revision > 0 }
    var hasPendingUpload: Bool { revision != baseRevision }

    static func unsaved(userId: String) -> HouseholdMemberPreference {
        HouseholdMemberPreference(
            userId: userId,
            avoidedIngredients: [],
            maxCookMinutes: HouseholdMemberPreferenceMerge.defaultMaxCookMinutes,
            difficulty: HouseholdMemberPreferenceMerge.defaultDifficulty,
            preferredCategories: [],
            preferredProteins: [],
            revision: 0,
            baseRevision: 0,
            updatedAt: nil
        )
    }
}

struct HouseholdMergedPreferences: Equatable, Sendable {
    var avoidedIngredients: Set<String>
    var maxCookMinutes: Int
    var difficulty: DifficultyPreference
    var preferredCategories: Set<String>
    var preferredProteins: Set<String>
    var contributors: [String]
}

/// Same rule as the server's `mergeMemberPreferences`. Only members who saved count.
/// Avoided ingredients are a union (hard filter). Time is the shortest limit and difficulty the most
/// restrictive level, so nobody gets a meal they ruled out. Categories and proteins are soft boosts (union).
enum HouseholdMemberPreferenceMerge {
    static let defaultMaxCookMinutes = 60
    static let defaultDifficulty: DifficultyPreference = .mostlyEasy

    static func merge(_ rows: [HouseholdMemberPreference], memberIds: [String]) -> HouseholdMergedPreferences {
        let active = Set(memberIds.map { $0.lowercased() })
        let saved = rows.filter { $0.isSaved && active.contains($0.userId.lowercased()) }
        guard !saved.isEmpty else {
            return HouseholdMergedPreferences(
                avoidedIngredients: [],
                maxCookMinutes: defaultMaxCookMinutes,
                difficulty: defaultDifficulty,
                preferredCategories: [],
                preferredProteins: [],
                contributors: []
            )
        }
        let order = DifficultyPreference.allCases
        let strictest = saved.map { order.firstIndex(of: $0.difficulty) ?? 0 }.min() ?? 0
        return HouseholdMergedPreferences(
            avoidedIngredients: Set(saved.flatMap(\.avoidedIngredients).map { $0.lowercased() }),
            maxCookMinutes: saved.map(\.maxCookMinutes).min() ?? defaultMaxCookMinutes,
            difficulty: order[strictest],
            preferredCategories: Set(saved.flatMap(\.preferredCategories).map { $0.lowercased() }),
            preferredProteins: Set(saved.flatMap(\.preferredProteins)),
            contributors: saved.map(\.userId).sorted()
        )
    }

    /// Mirrors `PersonalizedScoringService.allowsDifficulty`. Unknown and easy recipes always pass.
    static func allows(recipeDifficulty raw: String, preference: DifficultyPreference) -> Bool {
        let difficulty = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if difficulty.isEmpty || difficulty == "easy" { return true }
        switch preference {
        case .easyOnly:
            return false
        case .mostlyEasy, .openToMedium:
            return difficulty != "hard"
        case .openToHard:
            return true
        }
    }
}

/// Inputs every shared-week entry point uses. None of them come from one phone's personal settings.
struct SharedWeekPlanningRule: Equatable, Sendable {
    var dayOffsets: [Int]
    var maxCookMinutes: Int
    var difficulty: DifficultyPreference
    var avoided: Set<String>
    var preferredCategories: Set<String>
    var preferredProteins: Set<String>
}

enum SharedWeekRules {
    static let defaultEvenings = 5

    /// Household cooking days decide the evenings. Without them, the requested count from Monday.
    static func dayOffsets(cookingDays: [Int], evenings: Int?) -> [Int] {
        let days = Array(Set(cookingDays.filter { (0...6).contains($0) })).sorted()
        if !days.isEmpty { return Array(days.prefix(MealRecommender.eveningCap)) }
        return WeekWizardRanking.dayOffsets(evenings: evenings ?? defaultEvenings, cookingDays: [])
    }

    /// The fixed evening count when the household has cooking days, otherwise nil (the owner picks).
    static func fixedEvenings(cookingDays: [Int]) -> Int? {
        let days = Set(cookingDays.filter { (0...6).contains($0) })
        return days.isEmpty ? nil : min(days.count, MealRecommender.eveningCap)
    }

    /// `memberPreferences == nil` means the server has not sent member rows (older server). Then the legacy
    /// household row applies to every day, so both phones still plan from the same shared values.
    static func planningRule(snapshot: HouseholdSnapshot, evenings: Int?) -> SharedWeekPlanningRule {
        let cookingDays = snapshot.preference?.cookingDays ?? []
        let offsets = dayOffsets(cookingDays: cookingDays, evenings: evenings)
        guard let rows = snapshot.memberPreferences else {
            let preference = snapshot.preference
            return SharedWeekPlanningRule(
                dayOffsets: offsets,
                maxCookMinutes: preference?.maxWeekdayMinutes ?? HouseholdMemberPreferenceMerge.defaultMaxCookMinutes,
                difficulty: HouseholdMemberPreferenceMerge.defaultDifficulty,
                avoided: Set((preference?.avoidedIngredients ?? []).map { $0.lowercased() }),
                preferredCategories: Set((preference?.preferredCategories ?? []).map { $0.lowercased() }),
                preferredProteins: Set(preference?.preferredProteins ?? [])
            )
        }
        let merged = HouseholdMemberPreferenceMerge.merge(rows, memberIds: snapshot.members.map(\.userId))
        return SharedWeekPlanningRule(
            dayOffsets: offsets,
            maxCookMinutes: merged.maxCookMinutes,
            difficulty: merged.difficulty,
            avoided: merged.avoidedIngredients,
            preferredCategories: merged.preferredCategories,
            preferredProteins: merged.preferredProteins
        )
    }

    /// Shared meals cook for the whole household, the same number on every phone.
    static func servings(memberCount: Int) -> Int {
        min(max(memberCount, 1), 12)
    }
}

/// A serving count changed on one evening (recipe detail) survives the next board refresh.
/// Evenings that follow the week's size take the shared size again.
enum HouseholdServingsOverride {
    static func kept(weekSize: Int, meals: [(id: UUID, servings: Int)]) -> [UUID: Int] {
        var result: [UUID: Int] = [:]
        for meal in meals where meal.servings > 0 && meal.servings != weekSize {
            result[meal.id] = meal.servings
        }
        return result
    }
}

/// Owner-only actions in a shared home. The server enforces the same rule with 403 `owner_only`.
enum HouseholdPermissions {
    static let ownerOnlyBuild = "Ortak haftayı yalnızca ev yöneticisi kurar ve yeniden kurar."
    static let ownerOnlyDays = "Pişirme günlerini ev yöneticisi seçer."

    static func isOwner(_ snapshot: HouseholdSnapshot, userId: String?) -> Bool {
        guard let userId else { return false }
        return snapshot.role(of: userId) == .owner
    }

    static func canBuildSharedWeek(_ snapshot: HouseholdSnapshot, userId: String?) -> Bool {
        snapshot.hasHousehold && isOwner(snapshot, userId: userId)
    }

    static func canEditCookingDays(_ snapshot: HouseholdSnapshot, userId: String?) -> Bool {
        snapshot.hasHousehold && isOwner(snapshot, userId: userId)
    }

    static func canEditMemberLimit(_ snapshot: HouseholdSnapshot, userId: String?) -> Bool {
        snapshot.hasHousehold && isOwner(snapshot, userId: userId)
    }

    static func canEditPreferences(of memberId: String, userId: String?) -> Bool {
        guard let userId else { return false }
        return memberId.caseInsensitiveCompare(userId) == .orderedSame
    }
}

/// Wire shape of `/v1/households/:id/member-preferences`.
struct MemberPreferenceWire: Codable, Equatable, Sendable {
    var accountId: String
    var displayName: String?
    var role: String?
    var revision: Int
    var updatedAt: String?
    var avoidedIngredients: [String]
    var maxCookMinutes: Int
    var difficulty: String
    var preferredCategories: [String]?
    var preferredProteins: [String]?

    var preference: HouseholdMemberPreference {
        HouseholdMemberPreference(
            userId: accountId.lowercased(),
            avoidedIngredients: avoidedIngredients,
            maxCookMinutes: maxCookMinutes,
            difficulty: DifficultyPreference(rawValue: difficulty) ?? HouseholdMemberPreferenceMerge.defaultDifficulty,
            preferredCategories: preferredCategories ?? [],
            preferredProteins: preferredProteins ?? [],
            revision: revision,
            baseRevision: revision,
            updatedAt: updatedAt.flatMap { ISO8601DateFormatter().date(from: $0) }
        )
    }
}

struct MemberPreferenceListWire: Codable, Equatable, Sendable {
    var members: [MemberPreferenceWire]
}

enum MemberPreferenceSync {
    /// Server rows win unless this phone holds an unsent edit of its own row on the same base.
    static func adopt(
        server: [MemberPreferenceWire],
        local: [HouseholdMemberPreference]?,
        selfId: String?
    ) -> [HouseholdMemberPreference] {
        var rows = server.map(\.preference)
        guard let selfId,
              let mine = local?.first(where: { $0.userId.caseInsensitiveCompare(selfId) == .orderedSame }),
              mine.hasPendingUpload,
              let index = rows.firstIndex(where: { $0.userId.caseInsensitiveCompare(selfId) == .orderedSame }),
              rows[index].revision == mine.baseRevision else {
            return rows
        }
        rows[index] = mine
        return rows
    }

    static func body(_ row: HouseholdMemberPreference) -> [String: Any] {
        [
            "baseRevision": row.baseRevision,
            "avoidedIngredients": row.avoidedIngredients,
            "maxCookMinutes": min(max(row.maxCookMinutes, 10), 240),
            "difficulty": row.difficulty.rawValue,
            "preferredCategories": row.preferredCategories,
            "preferredProteins": row.preferredProteins,
        ]
    }

    /// The first household edit starts from the member's personal Tercihlerim values.
    static func starter(
        userId: String,
        personalAvoided: [String],
        personalMaxCookMinutes: Int,
        personalDifficulty: DifficultyPreference
    ) -> HouseholdMemberPreference {
        var row = HouseholdMemberPreference.unsaved(userId: userId)
        row.avoidedIngredients = Array(Set(personalAvoided)).sorted()
        row.maxCookMinutes = CookTimeOptions.resolved(personalMaxCookMinutes)
        row.difficulty = personalDifficulty
        return row
    }
}
