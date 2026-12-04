import Foundation

/// V4 household planning. Personal meal memory stays on the device.
/// These types are the shared plan, not a copy of anyone's private history.
enum HouseholdLimits {
    static let defaultLimit = 2
    static let minimumLimit = 2
    static let absoluteMax = 8
    /// Default cap for a new home. A live home uses `HouseholdSnapshot.effectiveMemberLimit`.
    static let maxMembers = defaultLimit
    static let inviteLifetime: TimeInterval = 7 * 24 * 60 * 60
    static let activityCap = 40

    static func clamped(_ value: Int) -> Int {
        min(absoluteMax, max(minimumLimit, value))
    }
}

enum HouseholdRole: String, Codable, Sendable {
    case owner
    case member
}

enum HouseholdInviteStatus: String, Codable, Sendable {
    case pending
    case accepted
    case revoked
    case expired
    case rejected
}

enum MealReactionKind: String, Codable, CaseIterable, Identifiable, Sendable {
    case want
    case okay
    case veto

    var id: String { rawValue }

    var title: String {
        switch self {
        case .want: "İstiyorum"
        case .okay: "Olur"
        case .veto: "Bu hafta olmaz"
        }
    }

    /// Short label for the evening-card vote buttons. The stored title stays long.
    var buttonTitle: String {
        switch self {
        case .veto: "Olmaz"
        default: title
        }
    }

    var symbol: String {
        switch self {
        case .want: "❤️"
        case .okay: "👍"
        case .veto: "❌"
        }
    }
}

/// Distinct short labels for a list of people. Earlier names keep the shorter form,
/// so Berkay then Berra reads B and Be. The list can be any length.
enum MemberInitials {
    static func labels(for names: [String]) -> [String] {
        let locale = Locale(identifier: "tr_TR")
        var used = Set<String>()
        var labels: [String] = []
        labels.reserveCapacity(names.count)
        for name in names {
            let candidate = label(for: name, locale: locale, used: used)
            labels.append(claim(candidate, used: &used))
        }
        return labels
    }

    private static func label(for name: String, locale: Locale, used: Set<String>) -> String {
        let glyphs = glyphs(in: name)
        guard !glyphs.isEmpty else { return "?" }
        var length = 1
        var candidate = format(glyphs, length: length, locale: locale)
        while used.contains(candidate), length < glyphs.count {
            length += 1
            candidate = format(glyphs, length: length, locale: locale)
        }
        return candidate
    }

    private static func claim(_ candidate: String, used: inout Set<String>) -> String {
        if !used.contains(candidate) {
            used.insert(candidate)
            return candidate
        }
        var suffix = 2
        while used.contains("\(candidate)\(suffix)") { suffix += 1 }
        let labeled = "\(candidate)\(suffix)"
        used.insert(labeled)
        return labeled
    }

    private static func format(_ glyphs: [String], length: Int, locale: Locale) -> String {
        let head = glyphs[0].uppercased(with: locale)
        guard length > 1 else { return head }
        let tail = glyphs[1..<length].joined().lowercased(with: locale)
        return head + tail
    }

    private static func glyphs(in name: String) -> [String] {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        var glyphs: [String] = []
        var index = trimmed.startIndex
        while index < trimmed.endIndex {
            let next = trimmed.index(after: index)
            glyphs.append(String(trimmed[index..<next]))
            index = next
        }
        return glyphs
    }
}

enum SharedMealStatus: String, Codable, Sendable {
    case proposed
    case accepted
    case vetoed
    case replaced
    case cooked
    case skipped

    var title: String {
        switch self {
        case .proposed: "Öneri"
        case .accepted: "Kabul"
        case .vetoed: "Veto"
        case .replaced: "Değişti"
        case .cooked: "Pişti"
        case .skipped: "Atlandı"
        }
    }
}

enum SharedPlanStatus: String, Codable, Sendable {
    case draft
    case needsDecisions
    case ready
    case inProgress
    case completed

    var title: String {
        switch self {
        case .draft: "Taslak"
        case .needsDecisions: "Karar gerekiyor"
        case .ready: "Hazır"
        case .inProgress: "Devam ediyor"
        case .completed: "Tamamlandı"
        }
    }
}

enum HouseholdActivityKind: String, Codable, Sendable {
    case householdCreated
    case memberJoined
    case memberRemoved
    case planGenerated
    case want
    case okay
    case veto
    case replacement
    case planFinalized
    case mealCooked
    case mealSkipped
    case groceryChecked
}

enum HouseholdNotificationKind: String, Codable, Sendable {
    case planReview
    case veto
    case replacement
    case planFinalized
}

enum HouseholdExclusion: String, Equatable, Sendable {
    case neverAgain
    case currentHouseholdVeto
    case strongPersonalDislike
    case cookTime
    case householdAvoided
}

enum HouseholdError: Error, Equatable, LocalizedError, Sendable {
    case nameEmpty
    case alreadyInHousehold
    case notOwner
    case notMember
    case householdFull
    case memberLimitTooLow
    case inviteNotFound
    case inviteExpired
    case inviteRevoked
    case inviteClosed
    case alreadyMember
    case duplicateInvite
    case mealNotFound
    case noAlternative
    case planNotReady
    case notSignedIn
    case sessionExpired
    case offline
    /// The phone is online but the server address does not answer.
    case serverUnreachable
    case serverBusy
    case syncFailed(String)
    /// The refresh task was cancelled. The previous screen state stays; nothing is shown.
    case cancelled

    var errorDescription: String? {
        switch self {
        case .nameEmpty:
            "Ev halkına bir ad ver."
        case .alreadyInHousehold:
            "Zaten bir ev halkındasın. V4'te tek ev vardır."
        case .notOwner:
            "Bunu yalnızca ev sahibi yapabilir."
        case .notMember:
            "Bu ev halkının üyesi değilsin."
        case .householdFull:
            "Bu ev dolu."
        case .memberLimitTooLow:
            "Üye sınırı, evdeki kişi sayısından az olamaz."
        case .inviteNotFound:
            "Davet kodu bulunamadı."
        case .inviteExpired:
            "Bu davetin süresi dolmuş."
        case .inviteRevoked:
            "Bu davet geri alınmış."
        case .inviteClosed:
            "Bu davet kullanılmış."
        case .alreadyMember:
            "Zaten bu ev halkındasın."
        case .duplicateInvite:
            "Zaten açık bir davet var. Yeniden gönderebilir veya geri alabilirsin."
        case .mealNotFound:
            "Bu akşam planda yok."
        case .noAlternative:
            "Bu filtrelere uyan başka tarif kalmadı."
        case .planNotReady:
            "Plan henüz netleşmedi. Önce veto edilen akşamları çözün."
        case .notSignedIn:
            "Ev halkı için Apple ile giriş gerekir."
        case .sessionExpired:
            "Oturumun sona erdi. Tekrar giriş yap."
        case .offline:
            "iCloud şu an yok. Değişiklik bu telefonda duruyor."
        case .serverUnreachable:
            "Sunucuya ulaşılamıyor. Değişiklik bu telefonda duruyor."
        case .serverBusy:
            "Sunucu şu an yoğun. Biraz sonra yeniden denenecek."
        case .syncFailed(let detail):
            "Eşitleme tamamlanamadı. \(detail)"
        case .cancelled:
            nil
        }
    }
}

/// A cancelled URL task is not an offline server. Callers must ignore it.
enum SyncCancellation {
    static func isCancelled(_ error: Error) -> Bool {
        if error is CancellationError { return true }
        if let urlError = error as? URLError, urlError.code == .cancelled { return true }
        if let auth = error as? AuthAPIError, auth == .cancelled { return true }
        if let household = error as? HouseholdError, household == .cancelled { return true }
        if let board = error as? BoardSyncFailure, board == .cancelled { return true }
        return false
    }
}

struct HouseholdUser: Codable, Equatable, Sendable, Identifiable {
    var id: String
    var displayName: String
    var createdAt: Date
}

struct Household: Codable, Equatable, Sendable, Identifiable {
    var id: UUID
    var name: String
    var ownerId: String
    var createdAt: Date
    var revision: Int
    var baseRevision: Int
}

struct HouseholdMember: Codable, Equatable, Sendable, Identifiable {
    var id: UUID
    var householdId: UUID
    var userId: String
    var displayName: String
    var role: HouseholdRole
    var joinedAt: Date
    var revision: Int
    var baseRevision: Int
    /// Missing on snapshots saved before photos. Nil and 0 both mean initials.
    var avatarVersion: Int? = nil
}

struct HouseholdInvite: Codable, Equatable, Sendable, Identifiable {
    var id: UUID
    var householdId: UUID
    var createdBy: String
    var inviteCode: String
    var expiresAt: Date
    var status: HouseholdInviteStatus
    /// CloudKit share URL, when the owner has published the household zone.
    var shareURL: String?
    var revision: Int
    var baseRevision: Int
}

struct HouseholdPreference: Codable, Equatable, Sendable, Identifiable {
    var id: UUID
    var householdId: UUID
    var cookingDays: [Int]
    var maxWeekdayMinutes: Int
    var preferredCategories: [String]
    var preferredProteins: [String]
    var avoidedIngredients: [String]
    var revision: Int
    var baseRevision: Int
}

struct MealReaction: Equatable, Sendable, Identifiable {
    var id: UUID
    var sharedMealId: UUID
    var userId: String
    var reaction: MealReactionKind
    var createdAt: Date
    /// Server reaction revision. Missing on snapshots saved before sync, so decoding defaults to 0.
    var revision: Int

    init(
        id: UUID,
        sharedMealId: UUID,
        userId: String,
        reaction: MealReactionKind,
        createdAt: Date,
        revision: Int = 0
    ) {
        self.id = id
        self.sharedMealId = sharedMealId
        self.userId = userId
        self.reaction = reaction
        self.createdAt = createdAt
        self.revision = revision
    }
}

extension MealReaction: Codable {
    private enum CodingKeys: String, CodingKey {
        case id, sharedMealId, userId, reaction, createdAt, revision
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        sharedMealId = try container.decode(UUID.self, forKey: .sharedMealId)
        userId = try container.decode(String.self, forKey: .userId)
        reaction = try container.decode(MealReactionKind.self, forKey: .reaction)
        createdAt = try container.decode(Date.self, forKey: .createdAt)
        revision = try container.decodeIfPresent(Int.self, forKey: .revision) ?? 0
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(sharedMealId, forKey: .sharedMealId)
        try container.encode(userId, forKey: .userId)
        try container.encode(reaction, forKey: .reaction)
        try container.encode(createdAt, forKey: .createdAt)
        try container.encode(revision, forKey: .revision)
    }
}

enum MealReactionRevisions {
    /// The fake server assigns a revision when an older snapshot still has 0.
    /// A revision the client already bumped is left alone.
    static func bumpForServerPush(_ incoming: inout HouseholdSnapshot, server: HouseholdSnapshot?) {
        guard var plan = incoming.plan else { return }
        var serverMeals: [UUID: SharedMeal] = [:]
        for meal in server?.plan?.meals ?? [] {
            serverMeals[meal.id] = meal
        }
        for mealIndex in plan.meals.indices {
            var previous: [String: MealReaction] = [:]
            for reaction in serverMeals[plan.meals[mealIndex].id]?.reactions ?? [] {
                previous[reaction.userId] = reaction
            }
            for reactionIndex in plan.meals[mealIndex].reactions.indices {
                var reaction = plan.meals[mealIndex].reactions[reactionIndex]
                if let prior = previous[reaction.userId] {
                    if reaction.revision <= prior.revision {
                        reaction.revision = reaction.reaction == prior.reaction ? prior.revision : prior.revision + 1
                    }
                } else if reaction.revision < 1 {
                    reaction.revision = 1
                }
                plan.meals[mealIndex].reactions[reactionIndex] = reaction
            }
        }
        incoming.plan = plan
    }
}

struct SharedMeal: Codable, Equatable, Sendable, Identifiable {
    var id: UUID
    var planId: UUID
    var dayOffset: Int
    var recipeSlug: String
    var title: String
    /// Personal recipe owner. Planning can show the recipe without copying it.
    var recipeOwnerUserId: String?
    var status: SharedMealStatus
    var reactions: [MealReaction]
    var revision: Int
    var baseRevision: Int
    var updatedAt: Date
    var cookedAt: Date?
    var replacedAt: Date?
    var skippedAt: Date?
}

struct SharedMealPlan: Codable, Equatable, Sendable, Identifiable {
    var id: UUID
    var householdId: UUID
    var weekStart: Date
    var status: SharedPlanStatus
    var isFinalized: Bool
    var meals: [SharedMeal]
    var revision: Int
    var baseRevision: Int
    var updatedAt: Date
}

struct HouseholdActivity: Codable, Equatable, Sendable, Identifiable {
    var id: UUID
    var householdId: UUID
    var actorId: String
    var actorName: String
    var kind: HouseholdActivityKind
    var mealTitle: String
    var detail: String
    var createdAt: Date
}

struct HouseholdPush: Equatable, Sendable, Identifiable {
    var id: UUID
    var kind: HouseholdNotificationKind
    var title: String
    var body: String
}

struct HouseholdGroceryCompletion: Codable, Equatable, Sendable, Identifiable {
    var itemKey: String
    var isChecked: Bool
    var updatedAt: Date
    var updatedBy: String
    var revision: Int
    var baseRevision: Int

    var id: String { itemKey }
}

struct HouseholdMemorySignal: Codable, Equatable, Sendable, Identifiable {
    var recipeSlug: String
    var togetherCooked: Int
    var bothLiked: Int
    var splitReaction: Int
    var vetoCount: Int
    var selectedCount: Int
    var replacedCount: Int
    var skippedCount: Int
    var revision: Int
    var baseRevision: Int

    var id: String { recipeSlug }

    static func empty(slug: String) -> HouseholdMemorySignal {
        HouseholdMemorySignal(
            recipeSlug: slug,
            togetherCooked: 0,
            bothLiked: 0,
            splitReaction: 0,
            vetoCount: 0,
            selectedCount: 0,
            replacedCount: 0,
            skippedCount: 0,
            revision: 1,
            baseRevision: 0
        )
    }
}

/// Enough of a personal recipe for the other person to plan it.
/// Ownership stays `ownerUserId`. It is not inserted into their collection.
struct HouseholdRecipeProjection: Codable, Equatable, Sendable, Identifiable {
    var slug: String
    var ownerUserId: String
    var title: String
    var totalMinutes: Int
    var ingredientIds: [String]
    var protein: String
    var category: String
    var cuisine: String
    var diets: [String]
    var isReadyToCook: Bool
    var revision: Int
    var baseRevision: Int

    var id: String { slug }
}

struct MemberRecipeSignal: Codable, Equatable, Sendable {
    var lovedCount: Int
    var okayCount: Int
    var neverAgain: Bool
    var isFavorite: Bool
    var timesCooked: Int
    var timesReplaced: Int
    var latestRatingRaw: String
}

/// Compact scoring signals. This is not the personal meal-memory store.
struct MemberTasteProjection: Codable, Equatable, Sendable, Identifiable {
    var userId: String
    var displayName: String
    var dislikedIngredientIds: [String]
    var recipes: [String: MemberRecipeSignal]
    var updatedAt: Date
    var revision: Int
    var baseRevision: Int

    var id: String { userId }
}

struct MemberTaste: Equatable, Sendable {
    var userId: String
    var displayName: String
    var memories: [String: MealMemorySnapshot]
    var dislikedIngredientIds: Set<String>
}

struct HouseholdSnapshot: Codable, Equatable, Sendable {
    var household: Household?
    var members: [HouseholdMember]
    var invites: [HouseholdInvite]
    var preference: HouseholdPreference?
    var plan: SharedMealPlan?
    var activities: [HouseholdActivity]
    var groceryCompletions: [HouseholdGroceryCompletion]
    var memory: [HouseholdMemorySignal]
    var recipeProjections: [HouseholdRecipeProjection]
    var tasteProjections: [MemberTasteProjection]
    var revision: Int
    var baseRevision: Int
    var updatedAt: Date
    /// Per-member household preferences. `nil` until a server sends them (older caches and servers).
    var memberPreferences: [HouseholdMemberPreference]? = nil
    /// Owner-chosen cap, from 2 to 8. Nil on homes saved before the cap could change; those stay at 2.
    var memberLimit: Int? = nil

    var effectiveMemberLimit: Int {
        HouseholdLimits.clamped(memberLimit ?? HouseholdLimits.defaultLimit)
    }

    static func empty(now: Date = .now) -> HouseholdSnapshot {
        HouseholdSnapshot(
            household: nil,
            members: [],
            invites: [],
            preference: nil,
            plan: nil,
            activities: [],
            groceryCompletions: [],
            memory: [],
            recipeProjections: [],
            tasteProjections: [],
            revision: 0,
            baseRevision: 0,
            updatedAt: now
        )
    }

    var hasHousehold: Bool { household != nil }

    func member(_ userId: String) -> HouseholdMember? {
        members.first { $0.userId.caseInsensitiveCompare(userId) == .orderedSame }
    }

    func role(of userId: String) -> HouseholdRole? {
        member(userId)?.role
    }
}

enum HouseholdCodec {
    static func encode(_ snapshot: HouseholdSnapshot) throws -> Data {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys]
        return try encoder.encode(snapshot)
    }

    static func decode(_ data: Data) throws -> HouseholdSnapshot {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(HouseholdSnapshot.self, from: data)
    }
}

enum HouseholdInviteCode {
    static let alphabet = Array("ABCDEFGHJKLMNPQRSTUVWXYZ23456789")
    static let length = 6

    static func make(seed: UInt64) -> String {
        var value = seed == 0 ? 1 : seed
        var chars: [Character] = []
        chars.reserveCapacity(length)
        for _ in 0..<length {
            chars.append(alphabet[Int(value % UInt64(alphabet.count))])
            value /= UInt64(alphabet.count)
            if value == 0 {
                value = seed &+ 0x9E37_79B9
            }
        }
        return String(chars)
    }

    static func normalize(_ raw: String) -> String {
        let upper = raw.uppercased()
        return String(upper.filter { alphabet.contains($0) })
    }
}

enum HouseholdInviteLink {
    static func url(for code: String) -> URL {
        URL(string: "mealroutine://household/join?code=\(HouseholdInviteCode.normalize(code))")!
    }

    static func code(from url: URL) -> String? {
        guard url.scheme?.lowercased() == "mealroutine" else { return nil }
        let host = url.host?.lowercased()
        let path = url.path.lowercased()
        let isJoin = host == "household" && (path == "/join" || path.isEmpty || path == "/")
            || path.hasPrefix("/household/join")
        guard isJoin else { return nil }
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems
        let raw = items?.first { $0.name == "code" }?.value ?? ""
        let code = HouseholdInviteCode.normalize(raw)
        return code.count == HouseholdInviteCode.length ? code : nil
    }
}

enum HouseholdRecipeAccess {
    /// Ready projections are visible to every member. Ownership is unchanged.
    static func visibleForPlanning(
        _ projections: [HouseholdRecipeProjection]
    ) -> [HouseholdRecipeProjection] {
        projections.filter(\.isReadyToCook)
    }

    /// A partner recipe is never copied into the viewer's personal collection.
    static func copiesIntoPersonalCollection(
        _ projection: HouseholdRecipeProjection,
        viewerId: String
    ) -> Bool {
        _ = viewerId
        return false
    }

    static func isOwnedByViewer(
        _ projection: HouseholdRecipeProjection,
        viewerId: String
    ) -> Bool {
        projection.ownerUserId == viewerId
    }
}

enum HouseholdGroceryKey {
    static func isServerExtra(_ ingredientId: String) -> Bool {
        ingredientId.hasPrefix("pantry-auto:")
            || ingredientId.hasPrefix("pantry-cook:")
            || ingredientId.hasPrefix("manual:")
    }

    /// Plan rows sync as `canonicalId|unit`. A typed row that is not already a server
    /// key stays `manual:<uuid>`. Shortfall and cook-gap rows keep the key already
    /// stored on the item, so a check hits that server row.
    static func make(
        ingredientId: String,
        unit: String,
        isManual: Bool,
        uuid: UUID,
        dictionary: IngredientDictionary = .shared
    ) -> String {
        if isServerExtra(ingredientId) { return ingredientId }
        if isManual { return "manual:\(uuid.uuidString)" }
        let id = GroceryMerger.shoppingIngredientId(ingredientId, dictionary: dictionary)
        return "\(id)|\(GroceryMerger.normalize(unit))"
    }

    /// `tomatoes|piece` and `tomato|piece` are one plan row. Pantry keys are not.
    static func samePlanIdentity(
        _ lhs: String,
        _ rhs: String,
        dictionary: IngredientDictionary = .shared
    ) -> Bool {
        if lhs == rhs { return true }
        if lhs.hasPrefix("manual:") || rhs.hasPrefix("manual:") { return false }
        if lhs.hasPrefix("pantry-") || rhs.hasPrefix("pantry-") { return false }
        guard let left = parts(lhs), let right = parts(rhs) else { return false }
        return GroceryMerger.rowIdentity(ingredientId: left.id, unit: left.unit, dictionary: dictionary)
            == GroceryMerger.rowIdentity(ingredientId: right.id, unit: right.unit, dictionary: dictionary)
    }

    private static func parts(_ key: String) -> (id: String, unit: String)? {
        guard let bar = key.lastIndex(of: "|") else { return nil }
        let id = String(key[..<bar])
        let unit = String(key[key.index(after: bar)...])
        guard !id.isEmpty, !unit.isEmpty else { return nil }
        return (id, unit)
    }
}

/// Rows a household week rebuild must keep. Automatic plan lines are rebuilt from recipes.
enum HouseholdGroceryPreserve {
    static func survivesWeekRebuild(ingredientId: String, isManual: Bool) -> Bool {
        if HouseholdGroceryKey.isServerExtra(ingredientId) { return true }
        return isManual
    }

    static func kept(_ rows: [HouseholdKeptGrocery]) -> [HouseholdKeptGrocery] {
        rows.filter { survivesWeekRebuild(ingredientId: $0.ingredientId, isManual: $0.isManual) }
    }
}

struct HouseholdKeptGrocery: Equatable, Sendable {
    var uuid: UUID
    var ingredientId: String
    var nameTR: String
    var nameEN: String
    var quantity: Double?
    var unit: String
    var hasUnitConflict: Bool
    var isChecked: Bool
    var isManual: Bool
    var sourceRaw: String
    var quantityIsCustom: Bool
    var uncoveredQuantity: Double?
}

struct SharedGroceryWire: Equatable, Sendable, Codable {
    var id: String
    var itemKey: String
    var quantity: Double
    var unit: String?
    var lineSource: String?
    var isChecked: Bool
    var revision: Int
}

struct MaterializedGrocery: Equatable, Sendable {
    var uuid: UUID
    var ingredientId: String
    var name: String
    var quantity: Double
    var unit: String
    var isChecked: Bool
    var isManual: Bool
    var sourceRaw: String
}

/// Turns shared board rows into local Market extras. Plan keys stay on the recipe rebuild.
enum SharedGroceryMaterializer {
    static func rows(from wires: [SharedGroceryWire], dictionary: IngredientDictionary = .shared) -> [MaterializedGrocery] {
        wires.compactMap { wire in
            guard HouseholdGroceryKey.isServerExtra(wire.itemKey), let uuid = UUID(uuidString: wire.id) else { return nil }
            let bare = GroceryMerger.shoppingIngredientId(wire.itemKey, dictionary: dictionary)
            let name = dictionary.entry(bare)?.name ?? bare
            return MaterializedGrocery(
                uuid: uuid,
                ingredientId: wire.itemKey,
                name: name,
                quantity: wire.quantity,
                unit: unit(for: wire),
                isChecked: wire.isChecked,
                isManual: true,
                sourceRaw: source(for: wire)
            )
        }
    }

    private static func unit(for wire: SharedGroceryWire) -> String {
        if let unit = wire.unit, !unit.isEmpty { return GroceryMerger.normalize(unit) }
        let suffix = GroceryMerger.keyUnitSuffix(wire.itemKey)
        if suffix.hasPrefix("unit:") { return String(suffix.dropFirst("unit:".count)) }
        return ""
    }

    private static func source(for wire: SharedGroceryWire) -> String {
        if wire.itemKey.hasPrefix("pantry-cook:") { return GroceryLineSource.cookGap.rawValue }
        if wire.itemKey.hasPrefix("manual:") { return GroceryLineSource.typed.rawValue }
        if let source = wire.lineSource, GroceryLineSource(rawValue: source) != nil { return source }
        return GroceryLineSource.shortfall.rawValue
    }
}

enum GroceryCompletionSync {
    /// Higher revision wins. The same revision uses the later timestamp.
    /// An exact tie adopts the server row.
    static func merge(
        local: HouseholdGroceryCompletion,
        server: HouseholdGroceryCompletion
    ) -> HouseholdGroceryCompletion {
        if server.revision != local.revision {
            return server.revision > local.revision ? adopting(server) : local
        }
        if server.updatedAt != local.updatedAt {
            return server.updatedAt > local.updatedAt ? adopting(server) : local
        }
        return adopting(server)
    }

    static func mergeLists(
        local: [HouseholdGroceryCompletion],
        server: [HouseholdGroceryCompletion]
    ) -> [HouseholdGroceryCompletion] {
        var byKey = Dictionary(uniqueKeysWithValues: server.map { ($0.itemKey, adopting($0)) })
        for item in local {
            if let existing = byKey[item.itemKey] {
                byKey[item.itemKey] = merge(local: item, server: existing)
            } else if item.revision != item.baseRevision {
                byKey[item.itemKey] = item
            }
        }
        return byKey.values.sorted { $0.itemKey < $1.itemKey }
    }

    private static func adopting(_ item: HouseholdGroceryCompletion) -> HouseholdGroceryCompletion {
        var copy = item
        copy.baseRevision = item.revision
        return copy
    }
}

enum HouseholdConflict {
    static func needsDecision(_ reactions: [MealReaction]) -> Bool {
        reactions.contains { $0.reaction == .veto }
    }

    static func label(
        reactions: [MealReaction],
        memberIds: [String]
    ) -> HouseholdCompatibilityLabel {
        if needsDecision(reactions) { return .needsDecision }
        let byUser = Dictionary(reactions.map { ($0.userId, $0.reaction) }, uniquingKeysWith: { _, latest in latest })
        let answered = memberIds.compactMap { byUser[$0] }
        if !memberIds.isEmpty, answered.count < memberIds.count { return .unsure }
        if answered.isEmpty { return .unsure }
        if answered.allSatisfy({ $0 == .want }) { return .greatMatch }
        return .goodMatch
    }
}

enum HouseholdCompatibilityLabel: String, Codable, Sendable {
    case greatMatch
    case goodMatch
    case unsure
    case needsDecision

    var title: String {
        switch self {
        case .greatMatch: "Herkes için uyumlu"
        case .goodMatch: "İyi uyum"
        case .unsure: "Henüz herkes emin değil"
        case .needsDecision: "Karar gerekiyor"
        }
    }
}

/// How a decision-history row reads. Replacement keeps the old name and the new name.
enum HouseholdActivityCopy {
    /// Same person tapping the same meal again inside this window updates one row.
    static let reactionRepeatWindow: TimeInterval = 45

    static func summary(kind: HouseholdActivityKind, mealTitle: String, detail: String) -> String {
        if kind == .replacement, isReplacementSentence(detail) {
            return detail.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        let title = mealTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        let extra = detail.trimmingCharacters(in: .whitespacesAndNewlines)
        if extra.isEmpty { return title }
        if title.isEmpty { return extra }
        return "\(title) · \(extra)"
    }

    static func replacementDetail(previousTitle: String, newTitle: String) -> String {
        let previous = previousTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        let next = newTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        let from = previous.isEmpty ? "Önceki yemek" : previous
        let to = next.isEmpty ? "Yeni yemek" : next
        return "\(from) yerine \(to) geldi"
    }

    static func isReaction(_ kind: HouseholdActivityKind) -> Bool {
        switch kind {
        case .want, .okay, .veto: true
        default: false
        }
    }

    private static func isReplacementSentence(_ detail: String) -> Bool {
        let trimmed = detail.trimmingCharacters(in: .whitespacesAndNewlines)
        let pattern = #"^.+\s+yerine\s+.+\s+geldi$"#
        return trimmed.range(of: pattern, options: [.regularExpression, .caseInsensitive]) != nil
    }
}

enum HouseholdPlanRules {
    static func mealStatus(
        cookedAt: Date?,
        replacedAt: Date?,
        skippedAt: Date? = nil,
        reactions: [MealReaction],
        memberIds: [String]
    ) -> SharedMealStatus {
        if cookedAt != nil { return .cooked }
        if skippedAt != nil { return .skipped }
        if HouseholdConflict.needsDecision(reactions) { return .vetoed }
        let answered = Set(reactions.map(\.userId))
        if !memberIds.isEmpty, memberIds.allSatisfy({ answered.contains($0) }) {
            return .accepted
        }
        if replacedAt != nil, reactions.isEmpty { return .replaced }
        return .proposed
    }

    static func planStatus(meals: [SharedMeal], isFinalized: Bool) -> SharedPlanStatus {
        if meals.isEmpty { return .draft }
        if meals.allSatisfy({ $0.status == .cooked || $0.status == .skipped }) { return .completed }
        if meals.contains(where: { $0.status == .vetoed || HouseholdConflict.needsDecision($0.reactions) }) {
            return .needsDecisions
        }
        if meals.contains(where: { $0.status == .cooked }) { return .inProgress }
        let settled = meals.allSatisfy { $0.status == .accepted || $0.status == .cooked || $0.status == .skipped }
        if settled { return isFinalized ? .ready : .ready }
        return .draft
    }

    static func refresh(_ plan: inout SharedMealPlan, memberIds: [String]) {
        for index in plan.meals.indices {
            plan.meals[index].status = mealStatus(
                cookedAt: plan.meals[index].cookedAt,
                replacedAt: plan.meals[index].replacedAt,
                skippedAt: plan.meals[index].skippedAt,
                reactions: plan.meals[index].reactions,
                memberIds: memberIds
            )
        }
        plan.status = planStatus(meals: plan.meals, isFinalized: plan.isFinalized)
        if plan.status == .needsDecisions {
            plan.isFinalized = false
        }
    }
}

struct HouseholdMealDraft: Equatable, Sendable {
    var dayOffset: Int
    var recipeSlug: String
    var title: String
    var recipeOwnerUserId: String?
    /// Set when a cooked evening is carried into the next shared plan.
    var cookedAt: Date? = nil
    /// Keeps the shared meal id so reactions and checks stay on that evening.
    var preservedID: UUID? = nil
}

enum HouseholdReducer {
    static func createHousehold(
        user: HouseholdUser,
        name: String,
        now: Date,
        householdId: UUID = UUID(),
        memberId: UUID = UUID(),
        preferenceId: UUID = UUID()
    ) throws -> HouseholdSnapshot {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw HouseholdError.nameEmpty }
        var snapshot = HouseholdSnapshot.empty(now: now)
        snapshot.household = Household(
            id: householdId,
            name: trimmed,
            ownerId: user.id,
            createdAt: now,
            revision: 1,
            baseRevision: 0
        )
        snapshot.members = [
            HouseholdMember(
                id: memberId,
                householdId: householdId,
                userId: user.id,
                displayName: displayName(user),
                role: .owner,
                joinedAt: now,
                revision: 1,
                baseRevision: 0
            ),
        ]
        snapshot.preference = HouseholdPreference(
            id: preferenceId,
            householdId: householdId,
            cookingDays: [],
            maxWeekdayMinutes: 60,
            preferredCategories: [],
            preferredProteins: [],
            avoidedIngredients: [],
            revision: 1,
            baseRevision: 0
        )
        snapshot.memberLimit = HouseholdLimits.defaultLimit
        snapshot.revision = 1
        snapshot.baseRevision = 0
        snapshot.updatedAt = now
        append(
            &snapshot,
            kind: .householdCreated,
            actor: user,
            title: trimmed,
            detail: "Ev halkı kuruldu",
            now: now
        )
        return snapshot
    }

    static func createInvite(
        snapshot: inout HouseholdSnapshot,
        user: HouseholdUser,
        now: Date,
        inviteId: UUID = UUID(),
        seed: UInt64
    ) throws -> HouseholdInvite {
        guard let household = snapshot.household else { throw HouseholdError.notMember }
        guard snapshot.role(of: user.id) == .owner else { throw HouseholdError.notOwner }
        guard snapshot.members.count < snapshot.effectiveMemberLimit else { throw HouseholdError.householdFull }
        expireStaleInvites(&snapshot, now: now)
        if snapshot.invites.contains(where: { $0.status == .pending && $0.expiresAt > now }) {
            throw HouseholdError.duplicateInvite
        }
        let code = HouseholdInviteCode.make(seed: seed)
        let invite = HouseholdInvite(
            id: inviteId,
            householdId: household.id,
            createdBy: user.id,
            inviteCode: code,
            expiresAt: now.addingTimeInterval(HouseholdLimits.inviteLifetime),
            status: .pending,
            shareURL: nil,
            revision: 1,
            baseRevision: 0
        )
        snapshot.invites.append(invite)
        touch(&snapshot, now: now)
        return invite
    }

    static func revokeInvite(
        snapshot: inout HouseholdSnapshot,
        userId: String,
        inviteId: UUID,
        now: Date
    ) throws {
        guard snapshot.role(of: userId) == .owner else { throw HouseholdError.notOwner }
        guard let index = snapshot.invites.firstIndex(where: { $0.id == inviteId }) else {
            throw HouseholdError.inviteNotFound
        }
        snapshot.invites[index].status = .revoked
        snapshot.invites[index].revision += 1
        touch(&snapshot, now: now)
    }

    static func resendInvite(
        snapshot: inout HouseholdSnapshot,
        userId: String,
        inviteId: UUID,
        now: Date
    ) throws -> HouseholdInvite {
        guard snapshot.role(of: userId) == .owner else { throw HouseholdError.notOwner }
        guard let index = snapshot.invites.firstIndex(where: { $0.id == inviteId }) else {
            throw HouseholdError.inviteNotFound
        }
        switch snapshot.invites[index].status {
        case .pending, .expired:
            if snapshot.invites[index].status == .expired,
               snapshot.invites.contains(where: { $0.id != inviteId && $0.status == .pending && $0.expiresAt > now }) {
                throw HouseholdError.duplicateInvite
            }
            snapshot.invites[index].status = .pending
            snapshot.invites[index].expiresAt = now.addingTimeInterval(HouseholdLimits.inviteLifetime)
            snapshot.invites[index].revision += 1
        case .revoked, .accepted, .rejected:
            throw HouseholdError.inviteClosed
        }
        touch(&snapshot, now: now)
        return snapshot.invites[index]
    }

    static func rejectInvite(
        snapshot: inout HouseholdSnapshot,
        code: String,
        now: Date
    ) throws {
        guard snapshot.household != nil else { throw HouseholdError.inviteNotFound }
        let normalized = HouseholdInviteCode.normalize(code)
        guard let index = snapshot.invites.firstIndex(where: {
            HouseholdInviteCode.normalize($0.inviteCode) == normalized
        }) else {
            throw HouseholdError.inviteNotFound
        }
        var invite = snapshot.invites[index]
        switch invite.status {
        case .revoked:
            throw HouseholdError.inviteRevoked
        case .accepted, .rejected:
            throw HouseholdError.inviteClosed
        case .expired:
            throw HouseholdError.inviteExpired
        case .pending:
            break
        }
        if invite.expiresAt <= now {
            snapshot.invites[index].status = .expired
            snapshot.invites[index].revision += 1
            touch(&snapshot, now: now)
            throw HouseholdError.inviteExpired
        }
        invite.status = .rejected
        invite.revision += 1
        snapshot.invites[index] = invite
        touch(&snapshot, now: now)
    }

    static func rename(
        snapshot: inout HouseholdSnapshot,
        userId: String,
        name: String,
        now: Date
    ) throws {
        guard snapshot.role(of: userId) == .owner else { throw HouseholdError.notOwner }
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw HouseholdError.nameEmpty }
        guard snapshot.household != nil else { throw HouseholdError.notMember }
        snapshot.household?.name = trimmed
        snapshot.household?.revision += 1
        touch(&snapshot, now: now)
    }

    static func setMemberLimit(
        snapshot: inout HouseholdSnapshot,
        userId: String,
        limit: Int,
        now: Date
    ) throws {
        guard snapshot.role(of: userId) == .owner else { throw HouseholdError.notOwner }
        guard snapshot.household != nil else { throw HouseholdError.notMember }
        let clamped = HouseholdLimits.clamped(limit)
        guard clamped >= snapshot.members.count else { throw HouseholdError.memberLimitTooLow }
        snapshot.memberLimit = clamped
        touch(&snapshot, now: now)
    }

    static func transferOwnership(
        snapshot: inout HouseholdSnapshot,
        actorId: String,
        memberUserId: String,
        now: Date
    ) throws {
        guard snapshot.role(of: actorId) == .owner else { throw HouseholdError.notOwner }
        guard memberUserId != actorId else { throw HouseholdError.notOwner }
        guard snapshot.member(memberUserId)?.role == .member else { throw HouseholdError.notMember }
        guard let ownerIndex = snapshot.members.firstIndex(where: { $0.userId == actorId }),
              let memberIndex = snapshot.members.firstIndex(where: { $0.userId == memberUserId }) else {
            throw HouseholdError.notMember
        }
        snapshot.members[ownerIndex].role = .member
        snapshot.members[ownerIndex].revision += 1
        snapshot.members[memberIndex].role = .owner
        snapshot.members[memberIndex].revision += 1
        snapshot.household?.ownerId = memberUserId
        snapshot.household?.revision += 1
        touch(&snapshot, now: now)
    }

    static func acceptInvite(
        snapshot: inout HouseholdSnapshot,
        user: HouseholdUser,
        code: String,
        now: Date,
        memberId: UUID = UUID()
    ) throws {
        guard let household = snapshot.household else { throw HouseholdError.inviteNotFound }
        if snapshot.member(user.id) != nil { throw HouseholdError.alreadyMember }
        guard snapshot.members.count < snapshot.effectiveMemberLimit else { throw HouseholdError.householdFull }
        let normalized = HouseholdInviteCode.normalize(code)
        guard let index = snapshot.invites.firstIndex(where: {
            HouseholdInviteCode.normalize($0.inviteCode) == normalized
        }) else {
            throw HouseholdError.inviteNotFound
        }
        var invite = snapshot.invites[index]
        switch invite.status {
        case .revoked:
            throw HouseholdError.inviteRevoked
        case .accepted, .rejected:
            throw HouseholdError.inviteClosed
        case .expired:
            throw HouseholdError.inviteExpired
        case .pending:
            break
        }
        if invite.expiresAt <= now {
            snapshot.invites[index].status = .expired
            snapshot.invites[index].revision += 1
            touch(&snapshot, now: now)
            throw HouseholdError.inviteExpired
        }
        invite.status = .accepted
        invite.revision += 1
        snapshot.invites[index] = invite
        snapshot.members.append(
            HouseholdMember(
                id: memberId,
                householdId: household.id,
                userId: user.id,
                displayName: displayName(user),
                role: .member,
                joinedAt: now,
                revision: 1,
                baseRevision: 0
            )
        )
        append(
            &snapshot,
            kind: .memberJoined,
            actor: user,
            title: household.name,
            detail: "\(displayName(user)) katıldı",
            now: now
        )
        refreshPlan(&snapshot)
        touch(&snapshot, now: now)
    }

    static func removeMember(
        snapshot: inout HouseholdSnapshot,
        actorId: String,
        memberUserId: String,
        now: Date
    ) throws {
        guard snapshot.role(of: actorId) == .owner else { throw HouseholdError.notOwner }
        guard memberUserId != actorId else { throw HouseholdError.notOwner }
        guard let member = snapshot.member(memberUserId) else { throw HouseholdError.notMember }
        snapshot.members.removeAll { $0.userId == memberUserId }
        append(
            &snapshot,
            kind: .memberRemoved,
            actorId: actorId,
            actorName: snapshot.member(actorId)?.displayName ?? "Ev sahibi",
            householdId: snapshot.household?.id ?? UUID(),
            title: member.displayName,
            detail: "\(member.displayName) çıkarıldı",
            now: now
        )
        refreshPlan(&snapshot)
        touch(&snapshot, now: now)
    }

    static func leave(
        snapshot: inout HouseholdSnapshot,
        userId: String,
        now: Date
    ) throws {
        guard let member = snapshot.member(userId) else { throw HouseholdError.notMember }
        if member.role == .owner {
            let others = snapshot.members.filter { $0.userId != userId }
            if others.isEmpty {
                snapshot = HouseholdSnapshot.empty(now: now)
                return
            }
            let next = others[0]
            snapshot.household?.ownerId = next.userId
            snapshot.household?.revision += 1
            if let index = snapshot.members.firstIndex(where: { $0.userId == next.userId }) {
                snapshot.members[index].role = .owner
                snapshot.members[index].revision += 1
            }
        }
        snapshot.members.removeAll { $0.userId == userId }
        append(
            &snapshot,
            kind: .memberRemoved,
            actorId: userId,
            actorName: member.displayName,
            householdId: snapshot.household?.id ?? UUID(),
            title: member.displayName,
            detail: "\(member.displayName) ayrıldı",
            now: now
        )
        refreshPlan(&snapshot)
        touch(&snapshot, now: now)
    }

    static func deleteHousehold(
        snapshot: inout HouseholdSnapshot,
        userId: String
    ) throws -> HouseholdSnapshot {
        guard snapshot.role(of: userId) == .owner else { throw HouseholdError.notOwner }
        return HouseholdSnapshot.empty(now: snapshot.updatedAt)
    }

    static func updatePreference(
        snapshot: inout HouseholdSnapshot,
        userId: String,
        cookingDays: [Int],
        maxWeekdayMinutes: Int,
        preferredCategories: [String],
        preferredProteins: [String],
        avoidedIngredients: [String],
        now: Date
    ) throws {
        guard snapshot.member(userId) != nil else { throw HouseholdError.notMember }
        guard var preference = snapshot.preference, let household = snapshot.household else {
            throw HouseholdError.notMember
        }
        preference.householdId = household.id
        preference.cookingDays = Array(Set(cookingDays.filter { (0...6).contains($0) })).sorted()
        preference.maxWeekdayMinutes = max(15, maxWeekdayMinutes)
        preference.preferredCategories = preferredCategories
        preference.preferredProteins = preferredProteins
        preference.avoidedIngredients = avoidedIngredients
        preference.revision += 1
        snapshot.preference = preference
        touch(&snapshot, now: now)
    }

    static func installPlan(
        snapshot: inout HouseholdSnapshot,
        drafts: [HouseholdMealDraft],
        weekStart: Date,
        actor: HouseholdUser,
        now: Date,
        planId: UUID = UUID(),
        mealIds: [UUID] = [],
        planRevision: Int = 1,
        planBaseRevision: Int = 0
    ) throws {
        guard let household = snapshot.household else { throw HouseholdError.notMember }
        guard snapshot.member(actor.id) != nil else { throw HouseholdError.notMember }
        let ids = mealIds.count == drafts.count ? mealIds : drafts.map { $0.preservedID ?? UUID() }
        let previous = Dictionary(uniqueKeysWithValues: (snapshot.plan?.meals ?? []).map { ($0.id, $0) })
        let meals = drafts.enumerated().map { index, draft in
            let id = ids[index]
            let prior = previous[id]
            let sameDish = prior?.recipeSlug == draft.recipeSlug && prior?.title == draft.title
            return SharedMeal(
                id: id,
                planId: planId,
                dayOffset: draft.dayOffset,
                recipeSlug: draft.recipeSlug,
                title: draft.title,
                recipeOwnerUserId: draft.recipeOwnerUserId,
                status: draft.cookedAt == nil ? .proposed : .cooked,
                reactions: sameDish ? (prior?.reactions ?? []) : [],
                revision: sameDish ? max(prior?.revision ?? 1, 1) : max((prior?.revision ?? 0) + 1, 1),
                baseRevision: prior?.baseRevision ?? 0,
                updatedAt: now,
                cookedAt: draft.cookedAt,
                replacedAt: sameDish ? prior?.replacedAt : nil,
                skippedAt: sameDish ? prior?.skippedAt : nil
            )
        }
        var plan = SharedMealPlan(
            id: planId,
            householdId: household.id,
            weekStart: weekStart,
            status: .draft,
            isFinalized: false,
            meals: meals,
            revision: max(planRevision, 1),
            baseRevision: planBaseRevision,
            updatedAt: now
        )
        HouseholdPlanRules.refresh(&plan, memberIds: snapshot.members.map(\.userId))
        snapshot.plan = plan
        for draft in drafts where draft.cookedAt == nil {
            var signal = snapshot.memory.first { $0.recipeSlug == draft.recipeSlug } ?? .empty(slug: draft.recipeSlug)
            signal.selectedCount += 1
            signal.revision += 1
            upsertMemory(signal, in: &snapshot)
        }
        append(
            &snapshot,
            kind: .planGenerated,
            actor: actor,
            title: "Bu hafta",
            detail: "Ortak plan kuruldu",
            now: now
        )
        touch(&snapshot, now: now)
    }

    @discardableResult
    static func setReaction(
        snapshot: inout HouseholdSnapshot,
        mealId: UUID,
        user: HouseholdUser,
        reaction: MealReactionKind,
        now: Date,
        reactionId: UUID = UUID()
    ) throws -> MealReaction {
        guard snapshot.member(user.id) != nil else { throw HouseholdError.notMember }
        guard var plan = snapshot.plan, let index = plan.meals.firstIndex(where: { $0.id == mealId }) else {
            throw HouseholdError.mealNotFound
        }
        var meal = plan.meals[index]
        let previousRevision = meal.reactions.first { $0.userId == user.id }?.revision ?? 0
        meal.reactions.removeAll { $0.userId == user.id }
        let stored = MealReaction(
            id: reactionId,
            sharedMealId: mealId,
            userId: user.id,
            reaction: reaction,
            createdAt: now,
            revision: previousRevision + 1
        )
        meal.reactions.append(stored)
        meal.revision += 1
        meal.updatedAt = now
        plan.meals[index] = meal
        plan.revision += 1
        plan.updatedAt = now
        snapshot.plan = plan
        if reaction == .veto {
            var signal = snapshot.memory.first { $0.recipeSlug == meal.recipeSlug } ?? .empty(slug: meal.recipeSlug)
            signal.vetoCount += 1
            signal.revision += 1
            upsertMemory(signal, in: &snapshot)
        }
        recordReaction(snapshot: &snapshot, user: user, mealTitle: meal.title, reaction: reaction, now: now)
        refreshPlan(&snapshot)
        touch(&snapshot, now: now)
        return stored
    }

    static func replaceMeal(
        snapshot: inout HouseholdSnapshot,
        mealId: UUID,
        slug: String,
        title: String,
        recipeOwnerUserId: String?,
        actor: HouseholdUser,
        now: Date
    ) throws {
        guard snapshot.member(actor.id) != nil else { throw HouseholdError.notMember }
        guard var plan = snapshot.plan, let index = plan.meals.firstIndex(where: { $0.id == mealId }) else {
            throw HouseholdError.mealNotFound
        }
        let previous = plan.meals[index].recipeSlug
        let previousTitle = plan.meals[index].title
        var signal = snapshot.memory.first { $0.recipeSlug == previous } ?? .empty(slug: previous)
        signal.replacedCount += 1
        signal.revision += 1
        upsertMemory(signal, in: &snapshot)
        plan.meals[index].recipeSlug = slug
        plan.meals[index].title = title
        plan.meals[index].recipeOwnerUserId = recipeOwnerUserId
        plan.meals[index].reactions = []
        plan.meals[index].replacedAt = now
        plan.meals[index].cookedAt = nil
        plan.meals[index].status = .replaced
        plan.meals[index].revision += 1
        plan.meals[index].updatedAt = now
        plan.revision += 1
        plan.updatedAt = now
        plan.isFinalized = false
        snapshot.plan = plan
        var selected = snapshot.memory.first { $0.recipeSlug == slug } ?? .empty(slug: slug)
        selected.selectedCount += 1
        selected.revision += 1
        upsertMemory(selected, in: &snapshot)
        append(
            &snapshot,
            kind: .replacement,
            actor: actor,
            title: title,
            detail: HouseholdActivityCopy.replacementDetail(previousTitle: previousTitle, newTitle: title),
            now: now
        )
        refreshPlan(&snapshot)
        touch(&snapshot, now: now)
    }

    static func markCooked(
        snapshot: inout HouseholdSnapshot,
        mealId: UUID,
        actor: HouseholdUser,
        now: Date,
        cooked: Bool
    ) throws {
        guard snapshot.member(actor.id) != nil else { throw HouseholdError.notMember }
        guard var plan = snapshot.plan, let index = plan.meals.firstIndex(where: { $0.id == mealId }) else {
            throw HouseholdError.mealNotFound
        }
        plan.meals[index].cookedAt = cooked ? now : nil
        plan.meals[index].revision += 1
        plan.meals[index].updatedAt = now
        plan.revision += 1
        let meal = plan.meals[index]
        snapshot.plan = plan
        if cooked {
            var signal = snapshot.memory.first { $0.recipeSlug == meal.recipeSlug } ?? .empty(slug: meal.recipeSlug)
            signal.togetherCooked += 1
            let kinds = Set(meal.reactions.map(\.reaction))
            if kinds.contains(.want) || kinds.contains(.okay), !kinds.contains(.veto), meal.reactions.count >= 2 {
                signal.bothLiked += 1
            } else if kinds.contains(.veto) {
                signal.splitReaction += 1
            }
            signal.revision += 1
            upsertMemory(signal, in: &snapshot)
            append(&snapshot, kind: .mealCooked, actor: actor, title: meal.title, detail: "Pişti", now: now)
        }
        refreshPlan(&snapshot)
        touch(&snapshot, now: now)
    }

    static func markSkipped(
        snapshot: inout HouseholdSnapshot,
        mealId: UUID,
        actor: HouseholdUser,
        now: Date
    ) throws {
        guard snapshot.member(actor.id) != nil else { throw HouseholdError.notMember }
        guard var plan = snapshot.plan, let index = plan.meals.firstIndex(where: { $0.id == mealId }) else {
            throw HouseholdError.mealNotFound
        }
        if plan.meals[index].cookedAt != nil || plan.meals[index].skippedAt != nil { return }
        plan.meals[index].skippedAt = now
        plan.meals[index].revision += 1
        plan.meals[index].updatedAt = now
        plan.revision += 1
        plan.updatedAt = now
        let meal = plan.meals[index]
        snapshot.plan = plan
        var signal = snapshot.memory.first { $0.recipeSlug == meal.recipeSlug } ?? .empty(slug: meal.recipeSlug)
        signal.skippedCount += 1
        signal.revision += 1
        upsertMemory(signal, in: &snapshot)
        append(&snapshot, kind: .mealSkipped, actor: actor, title: meal.title, detail: "Atlandı", now: now)
        refreshPlan(&snapshot)
        touch(&snapshot, now: now)
    }

    static func finalize(
        snapshot: inout HouseholdSnapshot,
        actor: HouseholdUser,
        now: Date
    ) throws {
        guard snapshot.member(actor.id) != nil else { throw HouseholdError.notMember }
        guard var plan = snapshot.plan else { throw HouseholdError.mealNotFound }
        HouseholdPlanRules.refresh(&plan, memberIds: snapshot.members.map(\.userId))
        guard plan.status == .ready || plan.status == .inProgress else {
            throw HouseholdError.planNotReady
        }
        plan.isFinalized = true
        plan.revision += 1
        plan.updatedAt = now
        snapshot.plan = plan
        append(&snapshot, kind: .planFinalized, actor: actor, title: "Bu hafta", detail: "Plan netleşti", now: now)
        refreshPlan(&snapshot)
        touch(&snapshot, now: now)
    }

    static func setGrocery(
        snapshot: inout HouseholdSnapshot,
        itemKey: String,
        isChecked: Bool,
        user: HouseholdUser,
        now: Date
    ) throws {
        guard snapshot.member(user.id) != nil else { throw HouseholdError.notMember }
        if let index = snapshot.groceryCompletions.firstIndex(where: { $0.itemKey == itemKey }) {
            snapshot.groceryCompletions[index].isChecked = isChecked
            snapshot.groceryCompletions[index].updatedAt = now
            snapshot.groceryCompletions[index].updatedBy = user.id
            snapshot.groceryCompletions[index].revision += 1
        } else {
            snapshot.groceryCompletions.append(
                HouseholdGroceryCompletion(
                    itemKey: itemKey,
                    isChecked: isChecked,
                    updatedAt: now,
                    updatedBy: user.id,
                    revision: 1,
                    baseRevision: 0
                )
            )
        }
        touch(&snapshot, now: now)
    }

    static func publishRecipes(
        snapshot: inout HouseholdSnapshot,
        projections: [HouseholdRecipeProjection],
        ownerId: String
    ) {
        var bySlug = Dictionary(uniqueKeysWithValues: snapshot.recipeProjections.map { ($0.slug, $0) })
        let owned = Set(snapshot.recipeProjections.filter { $0.ownerUserId == ownerId }.map(\.slug))
        let incoming = Set(projections.map(\.slug))
        for slug in owned.subtracting(incoming) {
            bySlug.removeValue(forKey: slug)
        }
        for var projection in projections where projection.ownerUserId == ownerId {
            if let existing = bySlug[projection.slug] {
                projection.baseRevision = existing.baseRevision
                projection.revision = existing.revision + 1
            }
            bySlug[projection.slug] = projection
        }
        snapshot.recipeProjections = bySlug.values.sorted { $0.slug < $1.slug }
    }

    static func publishTaste(
        snapshot: inout HouseholdSnapshot,
        projection: MemberTasteProjection
    ) {
        if let index = snapshot.tasteProjections.firstIndex(where: { $0.userId == projection.userId }) {
            var next = projection
            next.baseRevision = snapshot.tasteProjections[index].baseRevision
            next.revision = snapshot.tasteProjections[index].revision + 1
            snapshot.tasteProjections[index] = next
        } else {
            snapshot.tasteProjections.append(projection)
        }
    }

    static func attachShareURL(
        snapshot: inout HouseholdSnapshot,
        inviteId: UUID,
        shareURL: String
    ) {
        guard let index = snapshot.invites.firstIndex(where: { $0.id == inviteId }) else { return }
        snapshot.invites[index].shareURL = shareURL
        snapshot.invites[index].revision += 1
    }

    static func markSynced(_ snapshot: inout HouseholdSnapshot) {
        snapshot.baseRevision = snapshot.revision
        if var household = snapshot.household {
            household.baseRevision = household.revision
            snapshot.household = household
        }
        for index in snapshot.members.indices {
            snapshot.members[index].baseRevision = snapshot.members[index].revision
        }
        for index in snapshot.invites.indices {
            snapshot.invites[index].baseRevision = snapshot.invites[index].revision
        }
        if var preference = snapshot.preference {
            preference.baseRevision = preference.revision
            snapshot.preference = preference
        }
        if var plan = snapshot.plan {
            plan.baseRevision = plan.revision
            for index in plan.meals.indices {
                plan.meals[index].baseRevision = plan.meals[index].revision
            }
            snapshot.plan = plan
        }
        for index in snapshot.groceryCompletions.indices {
            snapshot.groceryCompletions[index].baseRevision = snapshot.groceryCompletions[index].revision
        }
        for index in snapshot.memory.indices {
            snapshot.memory[index].baseRevision = snapshot.memory[index].revision
        }
        for index in snapshot.recipeProjections.indices {
            snapshot.recipeProjections[index].baseRevision = snapshot.recipeProjections[index].revision
        }
        for index in snapshot.tasteProjections.indices {
            snapshot.tasteProjections[index].baseRevision = snapshot.tasteProjections[index].revision
        }
        if var rows = snapshot.memberPreferences {
            for index in rows.indices {
                rows[index].baseRevision = rows[index].revision
            }
            snapshot.memberPreferences = rows
        }
    }

    static func displayName(_ user: HouseholdUser) -> String {
        let trimmed = user.displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "Partner" : trimmed
    }

    private static func expireStaleInvites(_ snapshot: inout HouseholdSnapshot, now: Date) {
        for index in snapshot.invites.indices where snapshot.invites[index].status == .pending && snapshot.invites[index].expiresAt <= now {
            snapshot.invites[index].status = .expired
            snapshot.invites[index].revision += 1
        }
    }

    private static func touch(_ snapshot: inout HouseholdSnapshot, now: Date) {
        snapshot.revision += 1
        snapshot.updatedAt = now
    }

    private static func refreshPlan(_ snapshot: inout HouseholdSnapshot) {
        guard var plan = snapshot.plan else { return }
        HouseholdPlanRules.refresh(&plan, memberIds: snapshot.members.map(\.userId))
        snapshot.plan = plan
    }

    private static func upsertMemory(_ signal: HouseholdMemorySignal, in snapshot: inout HouseholdSnapshot) {
        if let index = snapshot.memory.firstIndex(where: { $0.recipeSlug == signal.recipeSlug }) {
            snapshot.memory[index] = signal
        } else {
            snapshot.memory.append(signal)
        }
    }

    private static func recordReaction(
        snapshot: inout HouseholdSnapshot,
        user: HouseholdUser,
        mealTitle: String,
        reaction: MealReactionKind,
        now: Date
    ) {
        let kind: HouseholdActivityKind = switch reaction {
        case .want: .want
        case .okay: .okay
        case .veto: .veto
        }
        if let index = snapshot.activities.firstIndex(where: { activity in
            activity.actorId == user.id
                && activity.mealTitle == mealTitle
                && HouseholdActivityCopy.isReaction(activity.kind)
                && now.timeIntervalSince(activity.createdAt) >= 0
                && now.timeIntervalSince(activity.createdAt) <= HouseholdActivityCopy.reactionRepeatWindow
        }) {
            snapshot.activities[index].kind = kind
            snapshot.activities[index].detail = reaction.title
            snapshot.activities[index].createdAt = now
            return
        }
        append(&snapshot, kind: kind, actor: user, title: mealTitle, detail: reaction.title, now: now)
    }

    private static func append(
        _ snapshot: inout HouseholdSnapshot,
        kind: HouseholdActivityKind,
        actor: HouseholdUser,
        title: String,
        detail: String,
        now: Date
    ) {
        append(
            &snapshot,
            kind: kind,
            actorId: actor.id,
            actorName: displayName(actor),
            householdId: snapshot.household?.id ?? UUID(),
            title: title,
            detail: detail,
            now: now
        )
    }

    private static func append(
        _ snapshot: inout HouseholdSnapshot,
        kind: HouseholdActivityKind,
        actorId: String,
        actorName: String,
        householdId: UUID,
        title: String,
        detail: String,
        now: Date
    ) {
        snapshot.activities.insert(
            HouseholdActivity(
                id: UUID(),
                householdId: householdId,
                actorId: actorId,
                actorName: actorName,
                kind: kind,
                mealTitle: title,
                detail: detail,
                createdAt: now
            ),
            at: 0
        )
        if snapshot.activities.count > HouseholdLimits.activityCap {
            snapshot.activities = Array(snapshot.activities.prefix(HouseholdLimits.activityCap))
        }
    }
}

enum HouseholdConflictResolver {
    /// Pending local edits survive only when the server row is still the base they edited.
    /// If the server moved, the server row replaces the local one.
    static func merge(local: HouseholdSnapshot, server: HouseholdSnapshot) -> HouseholdSnapshot {
        var result = server
        result.household = mergeHousehold(local: local.household, server: server.household)
        result.members = mergeMembers(local: local.members, server: server.members)
        result.invites = mergeInvites(local: local.invites, server: server.invites)
        result.preference = mergePreference(local: local.preference, server: server.preference)
        result.plan = mergePlan(local: local.plan, server: server.plan, memberIds: result.members.map(\.userId))
        result.groceryCompletions = mergeGrocery(local: local.groceryCompletions, server: server.groceryCompletions)
        result.memory = mergeMemory(local: local.memory, server: server.memory)
        result.recipeProjections = mergeRecipes(local: local.recipeProjections, server: server.recipeProjections)
        result.tasteProjections = mergeTastes(local: local.tasteProjections, server: server.tasteProjections)
        result.memberPreferences = mergeMemberPreferences(local: local.memberPreferences, server: server.memberPreferences)
        result.activities = mergeActivities(local: local.activities, server: server.activities)
        let pending = hasPending(result)
        result.revision = max(local.revision, server.revision)
        result.baseRevision = server.revision
        result.updatedAt = max(local.updatedAt, server.updatedAt)
        if pending {
            result.revision = max(result.revision, server.revision + 1)
        }
        return result
    }

    static func hasPending(_ snapshot: HouseholdSnapshot) -> Bool {
        if let household = snapshot.household, household.revision != household.baseRevision { return true }
        if snapshot.members.contains(where: { $0.revision != $0.baseRevision }) { return true }
        if snapshot.invites.contains(where: { $0.revision != $0.baseRevision }) { return true }
        if let preference = snapshot.preference, preference.revision != preference.baseRevision { return true }
        if let plan = snapshot.plan {
            if plan.revision != plan.baseRevision { return true }
            if plan.meals.contains(where: { $0.revision != $0.baseRevision }) { return true }
        }
        if snapshot.groceryCompletions.contains(where: { $0.revision != $0.baseRevision }) { return true }
        if snapshot.memory.contains(where: { $0.revision != $0.baseRevision }) { return true }
        if snapshot.recipeProjections.contains(where: { $0.revision != $0.baseRevision }) { return true }
        if snapshot.tasteProjections.contains(where: { $0.revision != $0.baseRevision }) { return true }
        if snapshot.memberPreferences?.contains(where: \.hasPendingUpload) == true { return true }
        return false
    }

    private static func mergeHousehold(local: Household?, server: Household?) -> Household? {
        switch (local, server) {
        case let (l?, s?):
            return keep(local: l, server: s, localRevision: l.revision, localBase: l.baseRevision, serverRevision: s.revision) { server in
                var copy = server
                copy.baseRevision = server.revision
                return copy
            }
        case let (nil, s?):
            var copy = s
            copy.baseRevision = s.revision
            return copy
        case let (l?, nil):
            return l.baseRevision == 0 ? l : nil
        case (nil, nil):
            return nil
        }
    }

    private static func mergePreference(local: HouseholdPreference?, server: HouseholdPreference?) -> HouseholdPreference? {
        switch (local, server) {
        case let (l?, s?):
            return keep(local: l, server: s, localRevision: l.revision, localBase: l.baseRevision, serverRevision: s.revision) { server in
                var copy = server
                copy.baseRevision = server.revision
                return copy
            }
        case let (nil, s?):
            var copy = s
            copy.baseRevision = s.revision
            return copy
        case let (l?, nil):
            return l.revision != l.baseRevision && l.baseRevision == 0 ? l : nil
        case (nil, nil):
            return nil
        }
    }

    private static func mergeMembers(local: [HouseholdMember], server: [HouseholdMember]) -> [HouseholdMember] {
        mergeRows(local: local, server: server, id: \.userId, revision: \.revision, base: \.baseRevision) { server in
            var copy = server
            copy.baseRevision = server.revision
            return copy
        }
    }

    private static func mergeInvites(local: [HouseholdInvite], server: [HouseholdInvite]) -> [HouseholdInvite] {
        mergeRows(local: local, server: server, id: \.id, revision: \.revision, base: \.baseRevision) { server in
            var copy = server
            copy.baseRevision = server.revision
            return copy
        }
    }

    private static func mergePlan(
        local: SharedMealPlan?,
        server: SharedMealPlan?,
        memberIds: [String]
    ) -> SharedMealPlan? {
        switch (local, server) {
        case let (l?, s?):
            var plan = s
            plan.meals = mergeRows(local: l.meals, server: s.meals, id: \.id, revision: \.revision, base: \.baseRevision) { server in
                var copy = server
                copy.baseRevision = server.revision
                return copy
            }.sorted { $0.dayOffset < $1.dayOffset }
            let mealsPending = plan.meals.contains { $0.revision != $0.baseRevision }
            if l.revision != l.baseRevision && s.revision == l.baseRevision && !mealsPending {
                plan.isFinalized = l.isFinalized
                plan.revision = l.revision
                plan.baseRevision = l.baseRevision
            } else if mealsPending {
                plan.revision = max(l.revision, s.revision) + 1
                plan.baseRevision = s.revision
            } else {
                plan.baseRevision = plan.revision
            }
            HouseholdPlanRules.refresh(&plan, memberIds: memberIds)
            return plan
        case let (nil, s?):
            var copy = s
            copy.baseRevision = s.revision
            return copy
        case let (l?, nil):
            return l.baseRevision == 0 ? l : nil
        case (nil, nil):
            return nil
        }
    }

    private static func mergeGrocery(
        local: [HouseholdGroceryCompletion],
        server: [HouseholdGroceryCompletion]
    ) -> [HouseholdGroceryCompletion] {
        mergeRows(local: local, server: server, id: \.itemKey, revision: \.revision, base: \.baseRevision) { server in
            var copy = server
            copy.baseRevision = server.revision
            return copy
        }
    }

    private static func mergeMemory(
        local: [HouseholdMemorySignal],
        server: [HouseholdMemorySignal]
    ) -> [HouseholdMemorySignal] {
        mergeRows(local: local, server: server, id: \.recipeSlug, revision: \.revision, base: \.baseRevision) { server in
            var copy = server
            copy.baseRevision = server.revision
            return copy
        }
    }

    private static func mergeRecipes(
        local: [HouseholdRecipeProjection],
        server: [HouseholdRecipeProjection]
    ) -> [HouseholdRecipeProjection] {
        mergeRows(local: local, server: server, id: \.slug, revision: \.revision, base: \.baseRevision) { server in
            var copy = server
            copy.baseRevision = server.revision
            return copy
        }
    }

    private static func mergeTastes(
        local: [MemberTasteProjection],
        server: [MemberTasteProjection]
    ) -> [MemberTasteProjection] {
        mergeRows(local: local, server: server, id: \.userId, revision: \.revision, base: \.baseRevision) { server in
            var copy = server
            copy.baseRevision = server.revision
            return copy
        }
    }

    private static func mergeMemberPreferences(
        local: [HouseholdMemberPreference]?,
        server: [HouseholdMemberPreference]?
    ) -> [HouseholdMemberPreference]? {
        guard local != nil || server != nil else { return nil }
        return mergeRows(local: local ?? [], server: server ?? [], id: { $0.userId.lowercased() }, revision: \.revision, base: \.baseRevision) { server in
            var copy = server
            copy.baseRevision = server.revision
            return copy
        }
    }

    private static func mergeActivities(
        local: [HouseholdActivity],
        server: [HouseholdActivity]
    ) -> [HouseholdActivity] {
        var byID: [UUID: HouseholdActivity] = [:]
        for item in server { byID[item.id] = item }
        for item in local { byID[item.id] = item }
        return byID.values.sorted { $0.createdAt > $1.createdAt }.prefix(HouseholdLimits.activityCap).map { $0 }
    }

    private static func keep<T>(
        local: T,
        server: T,
        localRevision: Int,
        localBase: Int,
        serverRevision: Int,
        adopt: (T) -> T
    ) -> T {
        let pending = localRevision != localBase
        if pending && serverRevision == localBase {
            return local
        }
        return adopt(server)
    }

    private static func mergeRows<T, ID: Hashable>(
        local: [T],
        server: [T],
        id: (T) -> ID,
        revision: (T) -> Int,
        base: (T) -> Int,
        adopt: (T) -> T
    ) -> [T] {
        var serverByID = Dictionary(uniqueKeysWithValues: server.map { (id($0), $0) })
        var localByID = Dictionary(uniqueKeysWithValues: local.map { (id($0), $0) })
        let ids = Set(serverByID.keys).union(localByID.keys)
        var merged: [T] = []
        for key in ids {
            let localRow = localByID.removeValue(forKey: key)
            let serverRow = serverByID.removeValue(forKey: key)
            switch (localRow, serverRow) {
            case let (l?, s?):
                merged.append(keep(local: l, server: s, localRevision: revision(l), localBase: base(l), serverRevision: revision(s), adopt: adopt))
            case let (nil, s?):
                merged.append(adopt(s))
            case let (l?, nil):
                let pending = revision(l) != base(l)
                if pending && base(l) == 0 {
                    merged.append(l)
                }
            case (nil, nil):
                break
            }
        }
        return merged
    }
}

enum HouseholdNotificationPolicy {
    static func make(
        activity: HouseholdActivity,
        recipientUserId: String
    ) -> HouseholdPush? {
        guard activity.actorId != recipientUserId else { return nil }
        let kind: HouseholdNotificationKind?
        let body: String
        switch activity.kind {
        case .planGenerated:
            kind = .planReview
            body = "Haftalık planın kararını bekliyor."
        case .veto:
            kind = .veto
            body = "\(activity.actorName), \(activity.mealTitle) için bu hafta olmaz dedi."
        case .replacement:
            kind = .replacement
            body = "\(activity.actorName) yerine \(activity.mealTitle) önerdi."
        case .planFinalized:
            kind = .planFinalized
            body = "Bu haftanın planı hazır."
        case .householdCreated, .memberJoined, .memberRemoved, .want, .okay, .mealCooked, .mealSkipped, .groceryChecked:
            kind = nil
            body = ""
        }
        guard let kind else { return nil }
        return HouseholdPush(
            id: activity.id,
            kind: kind,
            title: "MealRoutine",
            body: body
        )
    }
}

enum MemberTasteProjectionBuilder {
    static func make(
        userId: String,
        displayName: String,
        memories: [String: MealMemorySnapshot],
        dislikedIngredientIds: Set<String>,
        now: Date
    ) -> MemberTasteProjection {
        var recipes: [String: MemberRecipeSignal] = [:]
        for (slug, memory) in memories where memory.hasPersonalSignal {
            recipes[slug] = MemberRecipeSignal(
                lovedCount: memory.lovedCount,
                okayCount: memory.okayCount,
                neverAgain: memory.neverAgain,
                isFavorite: memory.isFavorite,
                timesCooked: memory.timesCooked,
                timesReplaced: memory.timesReplaced,
                latestRatingRaw: memory.latestRating?.rawValue ?? ""
            )
        }
        return MemberTasteProjection(
            userId: userId,
            displayName: displayName,
            dislikedIngredientIds: dislikedIngredientIds.sorted(),
            recipes: recipes,
            updatedAt: now,
            revision: 1,
            baseRevision: 0
        )
    }

    static func taste(from projection: MemberTasteProjection) -> MemberTaste {
        var memories: [String: MealMemorySnapshot] = [:]
        for (slug, signal) in projection.recipes {
            memories[slug] = MealMemorySnapshot(
                recipeID: slug,
                timesCooked: signal.timesCooked,
                timesReplaced: signal.timesReplaced,
                lovedCount: signal.lovedCount,
                okayCount: signal.okayCount,
                latestRating: MealRating(rawValue: signal.latestRatingRaw),
                neverAgain: signal.neverAgain,
                isFavorite: signal.isFavorite
            )
        }
        return MemberTaste(
            userId: projection.userId,
            displayName: projection.displayName,
            memories: memories,
            dislikedIngredientIds: Set(projection.dislikedIngredientIds)
        )
    }
}

enum HouseholdRecommendation {
    /// Priority 1–3 remove a recipe. Later priorities only change rank.
    /// A current household veto wins for this week even when both people loved it before.
    static func exclusion(
        for candidate: PickerCandidate,
        tastes: [MemberTaste],
        vetoSlugs: Set<String>,
        householdAvoided: Set<String>,
        maxCookMinutes: Int
    ) -> HouseholdExclusion? {
        if candidate.timeIsUnknown || candidate.totalMinutes > maxCookMinutes {
            return .cookTime
        }
        if candidate.rating == .never || tastes.contains(where: { $0.memories[candidate.slug]?.neverAgain == true }) {
            return .neverAgain
        }
        if vetoSlugs.contains(candidate.slug) {
            return .currentHouseholdVeto
        }
        if strongDislike(candidate, tastes: tastes) || !candidate.ingredientIds.isDisjoint(with: householdAvoided) {
            return candidate.ingredientIds.isDisjoint(with: householdAvoided) ? .strongPersonalDislike : .householdAvoided
        }
        return nil
    }

    static func score(
        _ candidate: PickerCandidate,
        tastes: [MemberTaste],
        memory: [HouseholdMemorySignal],
        anchors: [PickerCandidate],
        preferredCategories: Set<String>,
        preferredProteins: Set<String>
    ) -> Int {
        var total = candidate.trDogfoodScore / 5
        total += compatibility(candidate.slug, tastes: tastes)
        total += personal(candidate.slug, tastes: tastes)
        total += household(candidate.slug, memory: memory)
        total -= varietyPenalty(candidate, anchors: anchors)
        total += discovery(candidate.slug, tastes: tastes, memory: memory)
        if matchesPreferredCategory(candidate, preferredCategories) { total += 8 }
        if !candidate.protein.isEmpty,
           preferredProteins.contains(where: { $0.caseInsensitiveCompare(candidate.protein) == .orderedSame }) {
            total += 10
        }
        return total
    }

    static func affinity(_ memory: MealMemorySnapshot?) -> Int {
        guard let memory else { return 0 }
        if memory.neverAgain || memory.latestRating == .never { return -1 }
        if memory.isFavorite || memory.lovedCount > 0 || memory.latestRating == .loved { return 3 }
        if memory.okayCount > 0 || memory.latestRating == .okay || memory.timesCooked > 0 { return 2 }
        return 0
    }

    /// Category keys are `RecipeBrowseCategory` raw values. `candidate.category` is the
    /// course (always dinner in the catalog), so the bonus uses the same protein, diet,
    /// and tag checks as the Tarifler chips.
    private static func matchesPreferredCategory(_ candidate: PickerCandidate, _ preferredCategories: Set<String>) -> Bool {
        let item = RecipeBrowseItem(
            slug: candidate.slug,
            displayName: candidate.slug,
            nameEN: "",
            country: candidate.cuisine,
            totalMinutes: candidate.totalMinutes,
            protein: candidate.protein,
            diets: candidate.diets,
            tags: candidate.tags,
            isLoved: false
        )
        for raw in preferredCategories {
            let key = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            guard let category = RecipeBrowseCategory(rawValue: key), category != .all else { continue }
            if RecipeBrowse.matchesCategory(item, category) { return true }
        }
        return false
    }

    private static func strongDislike(_ candidate: PickerCandidate, tastes: [MemberTaste]) -> Bool {
        for taste in tastes {
            if !candidate.ingredientIds.isDisjoint(with: taste.dislikedIngredientIds) {
                return true
            }
            if let memory = taste.memories[candidate.slug] {
                let loved = memory.lovedCount > 0 || memory.isFavorite || memory.latestRating == .loved || memory.latestRating == .okay
                if memory.timesReplaced >= 2 && !loved {
                    return true
                }
            }
        }
        return false
    }

    private static func compatibility(_ slug: String, tastes: [MemberTaste]) -> Int {
        let values = tastes.map { affinity($0.memories[slug]) }
        guard values.count >= 2 else {
            return (values.first ?? 0) >= 3 ? 20 : 0
        }
        let first = values[0]
        let second = values[1]
        if first >= 3 && second >= 3 { return 70 }
        if first >= 2 && second >= 2 { return 40 }
        if first >= 3 || second >= 3 { return 12 }
        return 0
    }

    private static func personal(_ slug: String, tastes: [MemberTaste]) -> Int {
        tastes.reduce(0) { partial, taste in
            let memory = taste.memories[slug]
            var score = partial
            if memory?.isFavorite == true { score += 16 }
            if (memory?.lovedCount ?? 0) > 0 { score += 14 }
            if (memory?.timesCooked ?? 0) > 0 { score += 8 }
            if (memory?.okayCount ?? 0) > 0 { score += 4 }
            return score
        }
    }

    private static func household(_ slug: String, memory: [HouseholdMemorySignal]) -> Int {
        guard let signal = memory.first(where: { $0.recipeSlug == slug }) else { return 0 }
        return signal.togetherCooked * 6
            + signal.bothLiked * 10
            + signal.selectedCount * 3
            - signal.vetoCount * 20
            - signal.replacedCount * 8
            - signal.skippedCount * 4
    }

    private static func varietyPenalty(_ candidate: PickerCandidate, anchors: [PickerCandidate]) -> Int {
        var penalty = 0
        if !candidate.protein.isEmpty, anchors.contains(where: { $0.protein == candidate.protein }) {
            penalty += 18
        }
        if !candidate.cuisine.isEmpty, anchors.contains(where: { $0.cuisine == candidate.cuisine }) {
            penalty += 12
        }
        if !candidate.category.isEmpty, anchors.contains(where: { $0.category == candidate.category }) {
            penalty += 8
        }
        return penalty
    }

    private static func discovery(
        _ slug: String,
        tastes: [MemberTaste],
        memory: [HouseholdMemorySignal]
    ) -> Int {
        let cooked = tastes.contains { ($0.memories[slug]?.timesCooked ?? 0) > 0 }
        let together = memory.first { $0.recipeSlug == slug }?.togetherCooked ?? 0
        return !cooked && together == 0 ? 8 : 0
    }
}

enum HouseholdPlanner {
    static func slugs(
        candidates: [PickerCandidate],
        evenings: Int,
        dayOffsets: [Int],
        maxCookMinutes: Int,
        weekdayCap: Int?,
        tastes: [MemberTaste],
        memory: [HouseholdMemorySignal],
        vetoSlugs: Set<String>,
        householdAvoided: Set<String>,
        preferredCategories: Set<String> = [],
        preferredProteins: Set<String> = [],
        allowsHard: Bool = true,
        difficulty: DifficultyPreference? = nil,
        wizard: WeekWizardOptions? = nil,
        pantryStock: [PantryPlanningStock] = [],
        now: Date = .now,
        calendar: Calendar = .current,
        dictionary: IngredientDictionary = .shared
    ) -> [String] {
        let offsets = dayOffsets.isEmpty ? Array(0..<max(0, evenings)) : dayOffsets
        var blocked: Set<String> = []
        var anchors: [PickerCandidate] = []
        var chosen: [String] = []
        for offset in offsets.prefix(MealRecommender.eveningCap) {
            let baseCap = (offset < 5 ? weekdayCap : nil).map { min(maxCookMinutes, $0) } ?? maxCookMinutes
            let cap = WeekWizardRanking.maxCookMinutes(saved: baseCap, options: wizard)
            let ranked = candidates
                .filter { candidate in
                    !blocked.contains(candidate.slug)
                        && (allowsHard || candidate.difficulty.lowercased() != "hard")
                        && difficulty.map { HouseholdMemberPreferenceMerge.allows(recipeDifficulty: candidate.difficulty, preference: $0) } != false
                        && HouseholdRecommendation.exclusion(
                            for: candidate,
                            tastes: tastes,
                            vetoSlugs: vetoSlugs,
                            householdAvoided: householdAvoided,
                            maxCookMinutes: cap
                        ) == nil
                }
                .map { candidate in
                    var total = HouseholdRecommendation.score(
                        candidate,
                        tastes: tastes,
                        memory: memory,
                        anchors: anchors,
                        preferredCategories: preferredCategories,
                        preferredProteins: preferredProteins
                    )
                    if let wizard {
                        total += WeekWizardRanking.tempoBonus(minutes: candidate.totalMinutes, options: wizard)
                        if wizard.prioritizePantry {
                            total += PantryPlanningSignal.prioritizedScore(
                                candidate: candidate,
                                stock: pantryStock,
                                now: now,
                                calendar: calendar,
                                dictionary: dictionary
                            )
                        }
                    }
                    return (candidate, total)
                }
                .sorted { lhs, rhs in
                    if lhs.1 != rhs.1 { return lhs.1 > rhs.1 }
                    return lhs.0.slug < rhs.0.slug
                }
            guard let next = ranked.first?.0 else { break }
            chosen.append(next.slug)
            blocked.insert(next.slug)
            anchors.append(next)
        }
        return chosen
    }
}

enum HouseholdReplacementIntent: String, CaseIterable, Identifiable, Sendable {
    case bothWillLike
    case faster
    case favorite
    case different
    case noChicken
    case noMushrooms
    case surprise

    var id: String { rawValue }

    var title: String {
        switch self {
        case .bothWillLike: "Herkesin seveceği"
        case .faster: "Daha hızlı"
        case .favorite: "Bir favori kullan"
        case .different: "Bundan farklı"
        case .noChicken: "Tavuksuz"
        case .noMushrooms: "Mantarsız"
        case .surprise: "Bizi şaşırt"
        }
    }
}

struct HouseholdReplacementChoice: Equatable, Sendable, Identifiable {
    var slug: String
    var minutes: Int
    var reason: String

    var id: String { slug }
}

enum HouseholdReplacement {
    static let listLimit = 8

    static func choices(
        catalog: [PickerCandidate],
        current: PickerCandidate,
        tastes: [MemberTaste],
        memory: [HouseholdMemorySignal],
        vetoSlugs: Set<String>,
        householdAvoided: Set<String>,
        maxCookMinutes: Int,
        intent: HouseholdReplacementIntent,
        currentUserId: String,
        blockedSlugs: Set<String> = []
    ) -> [HouseholdReplacementChoice] {
        var blocked = blockedSlugs
        blocked.insert(current.slug)
        let eligible = catalog.filter { candidate in
            guard !blocked.contains(candidate.slug) else { return false }
            guard HouseholdRecommendation.exclusion(
                for: candidate,
                tastes: tastes,
                vetoSlugs: vetoSlugs,
                householdAvoided: householdAvoided,
                maxCookMinutes: maxCookMinutes
            ) == nil else { return false }
            return matches(candidate, current: current, intent: intent, tastes: tastes, memory: memory)
        }
        let ranked = eligible.map { candidate in
            (
                candidate,
                HouseholdRecommendation.score(
                    candidate,
                    tastes: tastes,
                    memory: memory,
                    anchors: [current],
                    preferredCategories: [],
                    preferredProteins: []
                )
            )
        }
        .sorted { lhs, rhs in
            if lhs.1 != rhs.1 { return lhs.1 > rhs.1 }
            return lhs.0.slug < rhs.0.slug
        }
        .map(\.0)
        guard !ranked.isEmpty else { return [] }
        let picked: [PickerCandidate]
        if intent == .surprise {
            picked = [ranked[stableIndex(seed: current.slug, count: ranked.count)]]
        } else {
            picked = Array(ranked.prefix(listLimit))
        }
        return picked.map { candidate in
            HouseholdReplacementChoice(
                slug: candidate.slug,
                minutes: candidate.totalMinutes,
                reason: reason(
                    for: candidate,
                    current: current,
                    intent: intent,
                    tastes: tastes,
                    memory: memory,
                    currentUserId: currentUserId
                )
            )
        }
    }

    static func containsMushroom(_ candidate: PickerCandidate) -> Bool {
        candidate.ingredientIds.contains { id in
            let lower = id.lowercased()
            return lower.contains("mushroom") || lower.contains("mantar")
        }
    }

    private static func matches(
        _ candidate: PickerCandidate,
        current: PickerCandidate,
        intent: HouseholdReplacementIntent,
        tastes: [MemberTaste],
        memory: [HouseholdMemorySignal]
    ) -> Bool {
        switch intent {
        case .bothWillLike:
            let values = tastes.map { HouseholdRecommendation.affinity($0.memories[candidate.slug]) }
            if values.count >= 2 { return values.allSatisfy { $0 >= 2 } }
            return (values.first ?? 0) >= 2 || (memory.first { $0.recipeSlug == candidate.slug }?.bothLiked ?? 0) > 0
        case .faster:
            return candidate.totalMinutes < current.totalMinutes
        case .favorite:
            return tastes.contains { taste in
                let memory = taste.memories[candidate.slug]
                return memory?.isFavorite == true || (memory?.lovedCount ?? 0) > 0
            } || candidate.rating == .loved
        case .different:
            return MealReplacement.isDifferent(candidate, from: current)
        case .noChicken:
            return !MealReplacement.isChicken(candidate)
        case .noMushrooms:
            return !containsMushroom(candidate)
        case .surprise:
            return true
        }
    }

    static func reason(
        for candidate: PickerCandidate,
        current: PickerCandidate,
        intent: HouseholdReplacementIntent,
        tastes: [MemberTaste],
        memory: [HouseholdMemorySignal],
        currentUserId: String
    ) -> String {
        if intent == .faster, candidate.totalMinutes < current.totalMinutes {
            return "Daha kısa sürer"
        }
        let mine = HouseholdRecommendation.affinity(tastes.first { $0.userId == currentUserId }?.memories[candidate.slug])
        let others = tastes.filter { $0.userId != currentUserId }.map { HouseholdRecommendation.affinity($0.memories[candidate.slug]) }
        if mine >= 3, !others.isEmpty, others.allSatisfy({ $0 >= 3 }) {
            return others.count == 1 ? "İkiniz de sever" : "Herkes sever"
        }
        if (memory.first { $0.recipeSlug == candidate.slug }?.bothLiked ?? 0) > 0 || (mine >= 2 && others.allSatisfy { $0 >= 2 } && !others.isEmpty) {
            return "Ev uyumu"
        }
        if mine >= 3 {
            return "Sen genellikle seversin"
        }
        if intent == .surprise {
            return "Bu hafta için sürpriz"
        }
        return "Bu hafta için uygun"
    }

    private static func stableIndex(seed: String, count: Int) -> Int {
        guard count > 0 else { return 0 }
        var total = 0
        for byte in seed.utf8 {
            total = (total &* 33) &+ Int(byte)
        }
        return total % count
    }
}

enum HouseholdWeekCopy {
    static let planReady = "Ortak plan hazır. Herkes bakabilir."
    static let householdCreated = "Ev halkı kuruldu. Davet gönderebilirsin."

    /// One to three names stay in full. A larger home keeps the first two and a count so the chip still fits.
    static func headline(members: [HouseholdMember], selfUserId: String = "") -> String {
        let names = members
            .sorted { lhs, rhs in
                if lhs.role != rhs.role { return lhs.role == .owner }
                return lhs.joinedAt < rhs.joinedAt
            }
            .compactMap { member -> String? in
                let trimmed = member.displayName.trimmingCharacters(in: .whitespacesAndNewlines)
                if !trimmed.isEmpty { return trimmed }
                if !selfUserId.isEmpty, member.userId.caseInsensitiveCompare(selfUserId) == .orderedSame {
                    return "Sen"
                }
                return nil
            }
        switch names.count {
        case 0:
            return "Ev halkı"
        case 1, 2, 3:
            return names.joined(separator: " + ")
        default:
            let shown = names.prefix(2).joined(separator: " + ")
            return "\(shown) + \(names.count - 2) kişi"
        }
    }
}

/// Stored household preference keys. Free text that is not one of these is dropped.
enum HouseholdPreferenceChoices {
    static let categories: [RecipeBrowseCategory] = RecipeBrowseCategory.allCases.filter { $0 != .all }
    static let proteinKeys = ["poultry", "red-meat", "seafood", "egg", "legume", "tofu", "dairy"]

    static func categories(from stored: [String]) -> [String] {
        var seen = Set<String>()
        var result: [String] = []
        for raw in stored {
            let key = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            guard let category = RecipeBrowseCategory(rawValue: key), category != .all, seen.insert(key).inserted else { continue }
            result.append(key)
        }
        return result
    }

    static func proteins(from stored: [String]) -> [String] {
        let allowed = Set(proteinKeys)
        var seen = Set<String>()
        var result: [String] = []
        for raw in stored {
            let key = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            guard allowed.contains(key), seen.insert(key).inserted else { continue }
            result.append(key)
        }
        return result
    }

    static func avoidedIds(from stored: [String], dictionary: IngredientDictionary = .shared) -> [String] {
        var seen = Set<String>()
        var result: [String] = []
        for raw in stored {
            guard let id = dictionary.canonicalId(raw), dictionary.entry(id) != nil, seen.insert(id).inserted else { continue }
            result.append(id)
        }
        return result
    }

    static func proteinTitle(_ key: String) -> String {
        let label = PreferenceInsightBuilder.proteinTitle(key) ?? key
        guard let first = label.first else { return label }
        return String(first).uppercased(with: Locale(identifier: "tr_TR")) + label.dropFirst()
    }

    static func ingredientTitle(_ id: String, dictionary: IngredientDictionary = .shared) -> String {
        dictionary.entry(id)?.name ?? id
    }
}

struct BoardReactionWire: Equatable, Sendable, Codable {
    var id: UUID?
    var accountId: String
    var reaction: String
    var revision: Int
}

struct BoardMealWire: Equatable, Sendable, Codable {
    var id: UUID
    var dayOffset: Int?
    var recipeSlug: String?
    var title: String?
    var recipeOwnerAccountId: String?
    var status: String?
    var revision: Int
    var reactions: [BoardReactionWire]
    var cookedAt: String?
    var replacedAt: String?
    var skippedAt: String?

    init(
        id: UUID,
        dayOffset: Int? = nil,
        recipeSlug: String? = nil,
        title: String? = nil,
        recipeOwnerAccountId: String? = nil,
        status: String? = nil,
        revision: Int,
        reactions: [BoardReactionWire] = [],
        cookedAt: String? = nil,
        replacedAt: String? = nil,
        skippedAt: String? = nil
    ) {
        self.id = id
        self.dayOffset = dayOffset
        self.recipeSlug = recipeSlug
        self.title = title
        self.recipeOwnerAccountId = recipeOwnerAccountId
        self.status = status
        self.revision = revision
        self.reactions = reactions
        self.cookedAt = cookedAt
        self.replacedAt = replacedAt
        self.skippedAt = skippedAt
    }
}

struct BoardPlanWire: Equatable, Sendable, Codable {
    var id: UUID
    var weekStart: String
    var status: String
    var isFinalized: Bool
    var revision: Int
    var meals: [BoardMealWire]
}

struct BoardActivityWire: Equatable, Sendable, Codable {
    var id: UUID
    var actorAccountId: String
    var actorName: String
    var kind: String
    var mealTitle: String
    var detail: String
    var createdAt: String
}

struct PendingBoardEdit: Equatable, Sendable {
    var entityType: String
    var entityId: String
    var baseRevision: Int?
    var status: String

    /// Still waiting to be sent. A rejected edit must not hide the server row.
    var isOpen: Bool {
        status == "pending" || status == "syncing"
    }

    var isRejected: Bool {
        status == "requiresResolution" || status == "discarded"
    }
}

enum HouseholdSyncState: Equatable, Sendable {
    case idle
    case syncing
    /// The phone has no network path.
    case offline
    /// The phone is online but the server address does not answer.
    case unreachable
    /// The refresh token is gone. The household stays on screen until the user signs in again.
    case sessionExpired
    case failed
}

/// The one sync value screens read. F4 draws it as the green/red pill.
struct HouseholdSyncStatus: Equatable, Sendable {
    enum Phase: Equatable, Sendable {
        case connected
        case syncing
        case offline
        case unreachable
        case sessionExpired
        case error
    }

    var phase: Phase
    var lastSyncedAt: Date?
    var pendingCount: Int

    init(state: HouseholdSyncState, lastSyncedAt: Date?, pendingCount: Int) {
        switch state {
        case .idle: phase = .connected
        case .syncing: phase = .syncing
        case .offline: phase = .offline
        case .unreachable: phase = .unreachable
        case .sessionExpired: phase = .sessionExpired
        case .failed: phase = .error
        }
        self.lastSyncedAt = lastSyncedAt
        self.pendingCount = pendingCount
    }

    var isHealthy: Bool { phase == .connected || phase == .syncing }

    var offersRetry: Bool { phase == .error || phase == .unreachable }

    /// `relative` renders `lastSyncedAt`, for example "2 dk önce".
    func title(relative: (Date) -> String) -> String {
        switch phase {
        case .syncing:
            return "Güncelleniyor"
        case .offline:
            return pendingCount > 0 ? "Çevrimdışı · \(pendingCount) değişiklik bekliyor" : "Çevrimdışı"
        case .unreachable:
            return pendingCount > 0
                ? "Sunucuya ulaşılamıyor · \(pendingCount) değişiklik bekliyor"
                : "Sunucuya ulaşılamıyor"
        case .sessionExpired:
            return "Oturum sona erdi · Tekrar giriş yap"
        case .error:
            return "Güncellenemedi"
        case .connected:
            if pendingCount > 0 { return "Kaydedildi · \(pendingCount) değişiklik gönderilecek" }
            if let lastSyncedAt { return "Güncellendi · \(relative(lastSyncedAt))" }
            return "Bu telefonda"
        }
    }
}

/// How the household sync treats one HTTP answer from the server.
enum BoardResponseClass: Equatable, Sendable {
    case applied
    case conflict
    /// Something on the server failed for this request. Counts against the item's retry budget.
    case retry
    /// Rate limited or busy. Nothing is wrong with the edit, so it waits and stays queued.
    case throttled(retryAfter: TimeInterval?)
    /// The tunnel or host is down (Cloudflare 52x/530, 502-504). The edit stays queued.
    case unreachable
    case sessionExpired
    /// Refused for good. Sending the same body again cannot succeed.
    case rejected(code: String?)

    static func classify(status: Int, errorCode: String?, retryAfter: String? = nil) -> BoardResponseClass {
        switch status {
        case 200..<300:
            return .applied
        case 401:
            return .sessionExpired
        case 409 where errorCode == "version_conflict":
            return .conflict
        case 408, 425, 429:
            return .throttled(retryAfter: retryAfterSeconds(retryAfter))
        case 502, 503, 504, 520...530:
            return .unreachable
        case 500..<600:
            return .retry
        case 400..<500:
            return .rejected(code: errorCode)
        default:
            return .retry
        }
    }

    static let maxRetryAfter: TimeInterval = 300

    static func retryAfterSeconds(_ header: String?) -> TimeInterval? {
        guard let raw = header?.trimmingCharacters(in: .whitespaces), let seconds = Double(raw), seconds.isFinite else {
            return nil
        }
        return min(maxRetryAfter, max(1, seconds))
    }
}

enum BoardSyncCopy {
    private static let discardedTail = "değişiklik sunucuda kabul edilmedi. Sunucudaki hali gösteriliyor."
    static let failed = "Bazı değişiklikler gönderilemedi. Yeniden dene."
    static let unreadable = "Sunucu yanıtı okunamadı. Biraz sonra yeniden denenecek."
    static let planKeptOnServer = "Bu haftanın ortak planı zaten kurulmuş. Sunucudaki plan gösteriliyor."

    static func discarded(_ count: Int) -> String {
        count == 1 ? "Bir \(discardedTail)" : "\(count) \(discardedTail)"
    }

    /// Messages This Week shows under the status line.
    static func isBoardNotice(_ message: String) -> Bool {
        message == SharedConflictNotice.mealUpdated || message.hasSuffix(discardedTail) || message == failed
            || message == planKeptOnServer
    }
}

extension HouseholdSyncState {
    /// A request that never reached the server. With a working network path the address is the problem.
    static func transportFailure(pathSatisfied: Bool, remoteAPI: Bool) -> HouseholdSyncState {
        remoteAPI && pathSatisfied ? .unreachable : .offline
    }
}

enum HouseholdSyncPoll {
    static let interval: TimeInterval = 25
    /// Every fourth tick also reloads members and invites, which the change feed does not carry.
    static let fullRefreshEvery = 4

    static func shouldPoll(householdMode: Bool, remoteAPI: Bool, online: Bool, state: HouseholdSyncState) -> Bool {
        householdMode && remoteAPI && online && state != .sessionExpired
    }
}

/// Holds automatic board drains back while the server is unavailable. A manual retry ignores it.
struct HouseholdSyncGate: Equatable, Sendable {
    private(set) var deferrals = 0
    private(set) var notBefore: Date?

    func allows(now: Date) -> Bool {
        guard let notBefore else { return true }
        return now >= notBefore
    }

    /// Returns the wait before the next automatic attempt. `Retry-After` wins when it is longer.
    mutating func postpone(now: Date, retryAfter: TimeInterval?, jitterUnit: Double = 0) -> TimeInterval {
        let backoff = SyncBackoff.delay(retryCount: deferrals, jitterUnit: jitterUnit)
        let wait = max(backoff, retryAfter ?? 0)
        deferrals += 1
        notBefore = now.addingTimeInterval(wait)
        return wait
    }

    mutating func reset() {
        deferrals = 0
        notBefore = nil
    }
}

enum HouseholdSyncClock {
    /// The “updated” clock moves only after a pull or push the server accepted, and only when nothing is still queued.
    static func shouldAdvanceLastSyncedAt(serverConfirmed: Bool, pendingOutboxCount: Int) -> Bool {
        serverConfirmed && pendingOutboxCount == 0
    }
}

enum HouseholdPreferencePrompt {
    static func offersRebuild(changed: Bool, hasActiveSharedWeek: Bool) -> Bool {
        changed && hasActiveSharedWeek
    }
}

enum BoardClock {
    static func parse(_ raw: String?) -> Date? {
        guard let raw else { return nil }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let fractional = ISO8601DateFormatter()
        fractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = fractional.date(from: trimmed) { return date }
        let plain = ISO8601DateFormatter()
        plain.formatOptions = [.withInternetDateTime]
        if let date = plain.date(from: trimmed) { return date }
        return civilDate(trimmed)
    }

    static func civilDate(_ raw: String) -> Date? {
        let parts = raw.split(separator: "-")
        guard parts.count == 3, let year = Int(parts[0]), let month = Int(parts[1]), let day = Int(parts[2]) else {
            return nil
        }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        return calendar.date(from: DateComponents(year: year, month: month, day: day))
    }

    static func civilString(_ date: Date) -> String {
        let parts = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 1, parts.day ?? 1)
    }
}

/// Copies a household board onto one member's snapshot.
/// A queued edit stays until the server revision moves past the revision that edit was based on.
enum HouseholdBoardMerge {
    static let activitySkew: TimeInterval = 12 * 60 * 60

    static func apply(
        plans: [BoardPlanWire],
        activity: [BoardActivityWire],
        to snapshot: inout HouseholdSnapshot,
        pending: [PendingBoardEdit] = [],
        now: Date = Date()
    ) {
        applyPlans(plans, to: &snapshot, pending: pending, now: now)
        let householdId = snapshot.household?.id ?? snapshot.plan?.householdId ?? UUID()
        let remote = activity.compactMap { row in activityRow(row, householdId: householdId) }
        snapshot.activities = mergeActivity(local: snapshot.activities, remote: remote)
    }

    /// Records the revision the server just accepted. A newer local rebuild keeps its meals.
    static func acknowledge(_ remote: BoardPlanWire, to snapshot: inout HouseholdSnapshot, now: Date = Date()) {
        let localRevision = snapshot.plan?.revision ?? -1
        if snapshot.plan == nil || remote.revision > localRevision {
            apply(plans: [remote], activity: [], to: &snapshot, pending: [], now: now)
        }
        guard var plan = snapshot.plan else { return }
        if plan.id != remote.id, BoardClock.civilString(plan.weekStart) == remote.weekStart {
            plan.id = remote.id
        }
        plan.baseRevision = remote.revision
        if plan.revision < remote.revision {
            plan.revision = remote.revision
        }
        for index in plan.meals.indices {
            guard let wire = remote.meals.first(where: { $0.id == plan.meals[index].id }) else { continue }
            plan.meals[index].baseRevision = max(plan.meals[index].baseRevision, wire.revision)
            if plan.meals[index].revision <= wire.revision,
               let updated = mergedMeal(local: plan.meals[index], remote: wire, planId: plan.id, now: now) {
                plan.meals[index] = updated
            }
        }
        HouseholdPlanRules.refresh(&plan, memberIds: snapshot.members.map(\.userId))
        snapshot.plan = plan
    }

    static func apply(
        meal: BoardMealWire,
        to snapshot: inout HouseholdSnapshot,
        pending: [PendingBoardEdit] = [],
        now: Date = Date()
    ) {
        guard var plan = snapshot.plan, let index = plan.meals.firstIndex(where: { $0.id == meal.id }) else { return }
        let local = plan.meals[index]
        guard remoteMealWins(local: local, remoteRevision: meal.revision, pending: pending),
              let updated = mergedMeal(local: local, remote: meal, planId: plan.id, now: now) else { return }
        plan.meals[index] = updated
        if meal.revision > plan.revision { plan.revision = meal.revision }
        HouseholdPlanRules.refresh(&plan, memberIds: snapshot.members.map(\.userId))
        snapshot.plan = plan
    }

    static func mergeActivity(local: [HouseholdActivity], remote: [HouseholdActivity]) -> [HouseholdActivity] {
        let remoteIDs = Set(remote.map(\.id))
        let keptLocal = local.filter { row in
            if remoteIDs.contains(row.id) { return false }
            return !remote.contains { counterpart(row, $0) }
        }
        return (remote + keptLocal)
            .sorted { $0.createdAt > $1.createdAt }
            .prefix(HouseholdLimits.activityCap)
            .map { $0 }
    }

    private static func applyPlans(
        _ plans: [BoardPlanWire],
        to snapshot: inout HouseholdSnapshot,
        pending: [PendingBoardEdit],
        now: Date
    ) {
        let openPlan = pending.contains { $0.isOpen && $0.entityType == "plan" }
        let rejectedPlan = pending.contains { $0.isRejected && $0.entityType == "plan" }
        guard let chosen = choosePlan(plans, current: snapshot.plan) else {
            guard !openPlan else { return }
            guard let local = snapshot.plan else { return }
            let neverSynced = local.baseRevision == 0 && local.revision != local.baseRevision
            if neverSynced { return }
            if local.baseRevision == local.revision {
                snapshot.plan = nil
            }
            return
        }
        guard let weekStart = BoardClock.civilDate(chosen.weekStart) ?? snapshot.plan?.weekStart else { return }
        let localPlan = snapshot.plan
        let remoteIsNewer = localPlan.map { chosen.revision > $0.revision } ?? true
        // A local plan under another id for the server's week is a second install the server refused
        // (or never saw). Once nothing is in flight for it, the canonical server plan replaces it.
        let foreignLocal = localPlan.map { $0.id != chosen.id && BoardClock.civilString($0.weekStart) == chosen.weekStart } ?? false
        let serverWonPlan = (rejectedPlan || foreignLocal) && !openPlan
        if let localPlan, !remoteIsNewer, !serverWonPlan, openPlan || localPlan.revision != localPlan.baseRevision {
            mergeMealsInPlace(chosen, into: &snapshot, pending: pending, now: now)
            return
        }
        var meals: [SharedMeal] = []
        var seen = Set<UUID>()
        for wire in chosen.meals {
            seen.insert(wire.id)
            if let local = localPlan?.meals.first(where: { $0.id == wire.id }) {
                let takeRemote = serverWonPlan || remoteMealWins(local: local, remoteRevision: wire.revision, pending: pending)
                if takeRemote, let updated = mergedMeal(local: local, remote: wire, planId: chosen.id, now: now) {
                    meals.append(updated)
                } else {
                    meals.append(local)
                }
            } else if let created = makeMeal(wire, planId: chosen.id, now: now) {
                meals.append(created)
            }
        }
        if let localPlan, !foreignLocal {
            for local in localPlan.meals where !seen.contains(local.id) && !openEdits(pending, mealID: local.id).isEmpty {
                meals.append(local)
            }
        }
        let householdId = snapshot.household?.id ?? localPlan?.householdId ?? chosen.id
        var plan = SharedMealPlan(
            id: chosen.id,
            householdId: householdId,
            weekStart: weekStart,
            status: SharedPlanStatus(rawValue: chosen.status) ?? localPlan?.status ?? .draft,
            isFinalized: chosen.isFinalized,
            meals: meals.sorted { $0.dayOffset < $1.dayOffset },
            revision: chosen.revision,
            baseRevision: chosen.revision,
            updatedAt: localPlan?.updatedAt ?? now
        )
        let keptPendingMeal = plan.meals.contains { meal in
            !openEdits(pending, mealID: meal.id).isEmpty && meal.revision != meal.baseRevision
        }
        if keptPendingMeal {
            plan.revision = max(localPlan?.revision ?? chosen.revision, chosen.revision + 1)
            plan.baseRevision = chosen.revision
        }
        HouseholdPlanRules.refresh(&plan, memberIds: snapshot.members.map(\.userId))
        snapshot.plan = plan
    }

    private static func mergeMealsInPlace(
        _ chosen: BoardPlanWire,
        into snapshot: inout HouseholdSnapshot,
        pending: [PendingBoardEdit],
        now: Date
    ) {
        guard var plan = snapshot.plan else { return }
        for wire in chosen.meals {
            guard let index = plan.meals.firstIndex(where: { $0.id == wire.id }) else { continue }
            let local = plan.meals[index]
            guard remoteMealWins(local: local, remoteRevision: wire.revision, pending: pending),
                  let updated = mergedMeal(local: local, remote: wire, planId: plan.id, now: now) else { continue }
            plan.meals[index] = updated
        }
        HouseholdPlanRules.refresh(&plan, memberIds: snapshot.members.map(\.userId))
        snapshot.plan = plan
    }

    private static func choosePlan(_ plans: [BoardPlanWire], current: SharedMealPlan?) -> BoardPlanWire? {
        if let current, let match = plans.first(where: { $0.id == current.id }) { return match }
        if let current {
            let day = BoardClock.civilString(current.weekStart)
            let sameWeek = plans.filter { $0.weekStart == day }
            if let best = sameWeek.max(by: { $0.revision < $1.revision }) { return best }
        }
        return plans.max { lhs, rhs in
            if lhs.weekStart == rhs.weekStart { return lhs.revision < rhs.revision }
            return lhs.weekStart < rhs.weekStart
        }
    }

    private static func remoteMealWins(local: SharedMeal, remoteRevision: Int, pending: [PendingBoardEdit]) -> Bool {
        let edits = openEdits(pending, mealID: local.id)
        let rejected = pending.contains { edit in
            edit.isRejected
                && (edit.entityType == "meal" || edit.entityType == "reaction")
                && edit.entityId.lowercased() == local.id.uuidString.lowercased()
        }
        if edits.isEmpty {
            if rejected { return true }
            return remoteRevision >= local.revision
        }
        let base = edits.compactMap(\.baseRevision).max() ?? local.baseRevision
        return remoteRevision > base && remoteRevision >= local.revision
    }

    private static func openEdits(_ pending: [PendingBoardEdit], mealID: UUID) -> [PendingBoardEdit] {
        let key = mealID.uuidString.lowercased()
        return pending.filter { edit in
            guard edit.isOpen else { return false }
            guard edit.entityType == "meal" || edit.entityType == "reaction" else { return false }
            return edit.entityId.lowercased() == key
        }
    }

    private static func mergedMeal(local: SharedMeal, remote: BoardMealWire, planId: UUID, now: Date) -> SharedMeal? {
        var meal = local
        meal.planId = planId
        if let day = remote.dayOffset { meal.dayOffset = day }
        if let slug = cleaned(remote.recipeSlug) { meal.recipeSlug = slug }
        if let title = cleaned(remote.title) { meal.title = title }
        if let owner = cleaned(remote.recipeOwnerAccountId) { meal.recipeOwnerUserId = owner }
        if let status = remote.status {
            apply(status: status, remote: remote, to: &meal, now: now)
        } else {
            if let cooked = BoardClock.parse(remote.cookedAt) { meal.cookedAt = cooked }
            if let replaced = BoardClock.parse(remote.replacedAt) { meal.replacedAt = replaced }
            if let skipped = BoardClock.parse(remote.skippedAt) { meal.skippedAt = skipped }
        }
        meal.reactions = remote.reactions.compactMap { reaction in
            guard let kind = MealReactionKind(rawValue: reaction.reaction) else { return nil }
            return MealReaction(
                id: reaction.id ?? UUID(),
                sharedMealId: meal.id,
                userId: reaction.accountId,
                reaction: kind,
                createdAt: local.reactions.first { $0.userId == reaction.accountId }?.createdAt ?? now,
                revision: reaction.revision
            )
        }
        meal.revision = remote.revision
        meal.baseRevision = remote.revision
        meal.updatedAt = now
        return meal
    }

    private static func makeMeal(_ remote: BoardMealWire, planId: UUID, now: Date) -> SharedMeal? {
        guard let slug = cleaned(remote.recipeSlug) else { return nil }
        let title = cleaned(remote.title) ?? slug
        var meal = SharedMeal(
            id: remote.id,
            planId: planId,
            dayOffset: remote.dayOffset ?? 0,
            recipeSlug: slug,
            title: title,
            recipeOwnerUserId: cleaned(remote.recipeOwnerAccountId),
            status: SharedMealStatus(rawValue: remote.status ?? "") ?? .proposed,
            reactions: [],
            revision: remote.revision,
            baseRevision: remote.revision,
            updatedAt: now,
            cookedAt: nil,
            replacedAt: nil,
            skippedAt: nil
        )
        if let status = remote.status {
            apply(status: status, remote: remote, to: &meal, now: now)
        }
        meal.reactions = remote.reactions.compactMap { reaction in
            guard let kind = MealReactionKind(rawValue: reaction.reaction) else { return nil }
            return MealReaction(
                id: reaction.id ?? UUID(),
                sharedMealId: meal.id,
                userId: reaction.accountId,
                reaction: kind,
                createdAt: now,
                revision: reaction.revision
            )
        }
        return meal
    }

    private static func apply(status: String, remote: BoardMealWire, to meal: inout SharedMeal, now: Date) {
        switch status {
        case "cooked":
            meal.cookedAt = BoardClock.parse(remote.cookedAt) ?? meal.cookedAt ?? now
            meal.skippedAt = nil
        case "skipped":
            meal.skippedAt = BoardClock.parse(remote.skippedAt) ?? meal.skippedAt ?? now
            meal.cookedAt = nil
        case "replaced":
            meal.replacedAt = BoardClock.parse(remote.replacedAt) ?? now
            meal.cookedAt = nil
            meal.skippedAt = nil
        case "proposed", "accepted", "vetoed":
            meal.cookedAt = nil
            meal.skippedAt = nil
        default:
            break
        }
        if let parsed = SharedMealStatus(rawValue: status) {
            meal.status = parsed
        }
    }

    private static func activityRow(_ wire: BoardActivityWire, householdId: UUID) -> HouseholdActivity? {
        guard let kind = HouseholdActivityKind(rawValue: wire.kind) else { return nil }
        return HouseholdActivity(
            id: wire.id,
            householdId: householdId,
            actorId: wire.actorAccountId,
            actorName: wire.actorName,
            kind: kind,
            mealTitle: wire.mealTitle,
            detail: wire.detail,
            createdAt: BoardClock.parse(wire.createdAt) ?? .distantPast
        )
    }

    private static func counterpart(_ local: HouseholdActivity, _ remote: HouseholdActivity) -> Bool {
        guard local.actorId == remote.actorId, local.kind == remote.kind else { return false }
        if local.mealTitle == remote.mealTitle && local.detail == remote.detail { return true }
        let skew = abs(local.createdAt.timeIntervalSince(remote.createdAt))
        return local.mealTitle == remote.mealTitle && skew <= activitySkew
    }

    private static func cleaned(_ raw: String?) -> String? {
        guard let raw else { return nil }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}
