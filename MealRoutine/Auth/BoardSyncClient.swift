import Foundation

enum BoardSyncFailure: Error, Equatable {
    case conflict(BoardMealEntity?)
    case retry
    /// The request never reached a server: no path, DNS, TLS, or a refused connection.
    case offline
    case unreachable
    case throttled(retryAfter: TimeInterval?)
    /// The server refused the request for good.
    case rejected(code: String?)
    /// The Swift task was cancelled. The edit stays queued and the screen does not flip to unreachable.
    case cancelled

    /// The server or the path is down. Nothing is wrong with the edit.
    var isTemporary: Bool {
        switch self {
        case .offline, .unreachable, .throttled: true
        case .conflict, .retry, .rejected, .cancelled: false
        }
    }

    static func from(status: Int, data: Data, retryAfter: String?) -> Error {
        let code = (try? JSONDecoder().decode(BoardErrorBody.self, from: data))?.error
        switch BoardResponseClass.classify(status: status, errorCode: code, retryAfter: retryAfter) {
        case .applied, .retry:
            return BoardSyncFailure.retry
        case .conflict:
            return BoardSyncFailure.conflict((try? JSONDecoder().decode(BoardConflictEnvelope.self, from: data))?.server)
        case .throttled(let wait):
            return BoardSyncFailure.throttled(retryAfter: wait)
        case .unreachable:
            return BoardSyncFailure.unreachable
        case .sessionExpired:
            return HouseholdError.sessionExpired
        case .rejected(let code):
            return BoardSyncFailure.rejected(code: code)
        }
    }
}

struct BoardMealEntity: Decodable, Equatable, Sendable {
    var id: UUID
    var revision: Int
    var reactions: [BoardReactionEntity]
    var dayOffset: Int?
    var recipeSlug: String?
    var title: String?
    var recipeOwnerAccountId: String?
    var status: String?
    var cookedAt: String?
    var replacedAt: String?
    var skippedAt: String?

    var wire: BoardMealWire {
        BoardMealWire(
            id: id,
            dayOffset: dayOffset,
            recipeSlug: recipeSlug,
            title: title,
            recipeOwnerAccountId: recipeOwnerAccountId,
            status: status,
            revision: revision,
            reactions: reactions.map {
                BoardReactionWire(id: $0.id, accountId: $0.accountId, reaction: $0.reaction, revision: $0.revision)
            },
            cookedAt: cookedAt,
            replacedAt: replacedAt,
            skippedAt: skippedAt
        )
    }
}

struct BoardReactionEntity: Decodable, Equatable, Sendable {
    var id: UUID?
    var accountId: String
    var reaction: String
    var revision: Int
}

struct BoardMutationResult: Decodable, Equatable, Sendable {
    var cursor: Int
    var entityType: String
    var entityId: String
    var revision: Int
    var meal: BoardMealEntity?
    var plan: BoardPlanWire?

    private enum CodingKeys: String, CodingKey {
        case cursor, entityType, entityId, revision, entity
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        cursor = try container.decode(Int.self, forKey: .cursor)
        entityType = try container.decode(String.self, forKey: .entityType)
        entityId = try container.decode(String.self, forKey: .entityId)
        revision = try container.decode(Int.self, forKey: .revision)
        meal = try? container.decode(BoardMealEntity.self, forKey: .entity)
        plan = entityType == "plan" ? (try? container.decode(BoardPlanWire.self, forKey: .entity)) : nil
    }
}

enum BoardReactionSync {
    /// Copies the server meal onto the local plan, including a replacement's slug and title.
    /// A higher local revision is kept so an edit that has not reached the server yet is not reset.
    static func apply(
        _ meal: BoardMealEntity,
        to snapshot: inout HouseholdSnapshot,
        pending: [PendingBoardEdit] = [],
        now: Date = .now
    ) {
        HouseholdBoardMerge.apply(meal: meal.wire, to: &snapshot, pending: pending, now: now)
    }
}

struct BoardChangePage: Decodable, Equatable, Sendable {
    var cursor: Int
    var changes: [BoardChangeRow]
}

struct BoardChangeRow: Decodable, Equatable, Sendable {
    var cursor: Int
    var entityType: String
    var entityId: String
    var operationType: String
    var revision: Int
    var meal: BoardMealEntity?
    var plan: BoardPlanWire?

    private enum CodingKeys: String, CodingKey {
        case cursor, entityType, entityId, operationType, revision, payload
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        cursor = try container.decode(Int.self, forKey: .cursor)
        entityType = try container.decode(String.self, forKey: .entityType)
        entityId = try container.decode(String.self, forKey: .entityId)
        operationType = try container.decode(String.self, forKey: .operationType)
        revision = try container.decode(Int.self, forKey: .revision)
        meal = try? container.decode(BoardMealEntity.self, forKey: .payload)
        plan = entityType == "plan" ? (try? container.decode(BoardPlanWire.self, forKey: .payload)) : nil
    }
}

/// Shared-data mutations. The same Idempotency-Key is sent on every retry.
struct BoardSyncClient: Sendable {
    var client: APIClient

    @discardableResult
    func mutate(householdId: UUID, idempotencyKey: String, body: Data) async throws -> BoardMutationResult {
        let (data, http) = try await perform(
            method: "POST",
            path: "/v1/households/\(householdId.uuidString)/mutations",
            body: body,
            headers: ["Idempotency-Key": idempotencyKey]
        )
        if (200..<300).contains(http.statusCode) {
            guard let result = try? JSONDecoder().decode(BoardMutationResult.self, from: data) else {
                throw BoardSyncFailure.retry
            }
            return result
        }
        throw failure(http, data)
    }

    func changes(householdId: UUID, cursor: Int) async throws -> BoardChangePage {
        let (data, http) = try await perform(
            method: "GET",
            path: "/v1/households/\(householdId.uuidString)/changes?cursor=\(cursor)",
            body: nil,
            headers: [:]
        )
        guard (200..<300).contains(http.statusCode) else { throw failure(http, data) }
        return try JSONDecoder().decode(BoardChangePage.self, from: data)
    }

    func board(householdId: UUID) async throws -> BoardPage {
        let (data, http) = try await perform(
            method: "GET",
            path: "/v1/households/\(householdId.uuidString)/board",
            body: nil,
            headers: [:]
        )
        guard (200..<300).contains(http.statusCode) else { throw failure(http, data) }
        return try JSONDecoder().decode(BoardPage.self, from: data)
    }

    private func failure(_ http: HTTPURLResponse, _ data: Data) -> Error {
        BoardSyncFailure.from(status: http.statusCode, data: data, retryAfter: http.value(forHTTPHeaderField: "Retry-After"))
    }

    private func perform(
        method: String,
        path: String,
        body: Data?,
        headers: [String: String]
    ) async throws -> (Data, HTTPURLResponse) {
        do {
            return try await client.request(method: method, path: path, body: body, authenticated: true, headers: headers)
        } catch AuthAPIError.sessionExpired {
            throw HouseholdError.sessionExpired
        } catch AuthAPIError.cancelled {
            throw BoardSyncFailure.cancelled
        } catch AuthAPIError.transport {
            throw BoardSyncFailure.offline
        } catch AuthAPIError.rateLimited {
            throw BoardSyncFailure.throttled(retryAfter: nil)
        } catch let error as BoardSyncFailure {
            throw error
        } catch {
            throw BoardSyncFailure.retry
        }
    }
}

/// The server already holds a newer row for this member. `server` is that row when it could be read.
struct MemberPreferenceConflict: Error, Equatable {
    var server: MemberPreferenceWire?
}

extension BoardSyncClient {
    /// `nil` when the server predates per-member preferences (no route).
    func memberPreferences(householdId: UUID) async throws -> MemberPreferenceListWire? {
        let (data, http) = try await perform(
            method: "GET",
            path: "/v1/households/\(householdId.uuidString)/member-preferences",
            body: nil,
            headers: [:]
        )
        if http.statusCode == 404 { return nil }
        guard (200..<300).contains(http.statusCode) else { throw failure(http, data) }
        return try JSONDecoder().decode(MemberPreferenceListWire.self, from: data)
    }

    func saveMemberPreference(householdId: UUID, row: HouseholdMemberPreference) async throws -> MemberPreferenceWire {
        let body = try JSONSerialization.data(withJSONObject: MemberPreferenceSync.body(row))
        let (data, http) = try await perform(
            method: "PUT",
            path: "/v1/households/\(householdId.uuidString)/member-preferences/\(row.userId.lowercased())",
            body: body,
            headers: [:]
        )
        if (200..<300).contains(http.statusCode) {
            return try JSONDecoder().decode(MemberPreferenceWire.self, from: data)
        }
        if http.statusCode == 409 {
            throw MemberPreferenceConflict(server: (try? JSONDecoder().decode(MemberPreferenceConflictBody.self, from: data))?.server)
        }
        throw failure(http, data)
    }
}

private struct MemberPreferenceConflictBody: Decodable {
    var server: MemberPreferenceWire?
}

enum BoardMutationEncoder {
    static func reaction(mealId: UUID, reactionBase: Int, mealRevision: Int, reaction: String) -> Data {
        encode(
            entityType: "reaction",
            entityId: mealId.uuidString,
            operationType: "set",
            baseRevision: reactionBase,
            payload: ["reaction": reaction, "mealRevision": mealRevision]
        )
    }

    static func replace(mealId: UUID, baseRevision: Int, slug: String, title: String) -> Data {
        encode(
            entityType: "meal",
            entityId: mealId.uuidString,
            operationType: "replace",
            baseRevision: baseRevision,
            payload: ["recipeSlug": slug, "title": title]
        )
    }

    static func grocerySet(
        id: UUID,
        itemKey: String,
        quantity: Double,
        unit: String? = nil,
        lineSource: String? = nil,
        baseRevision: Int
    ) -> Data {
        var payload: [String: Any] = ["itemKey": itemKey, "quantity": quantity, "mode": "set"]
        if let unit, !unit.isEmpty { payload["unit"] = unit }
        if let lineSource, !lineSource.isEmpty { payload["lineSource"] = lineSource }
        return encode(
            entityType: "grocery",
            entityId: id.uuidString,
            operationType: "add",
            baseRevision: baseRevision,
            payload: payload
        )
    }

    static func groceryAdd(id: UUID, itemKey: String, quantity: Int, baseRevision: Int) -> Data {
        encode(
            entityType: "grocery",
            entityId: id.uuidString,
            operationType: "add",
            baseRevision: baseRevision,
            payload: ["itemKey": itemKey, "quantity": quantity]
        )
    }

    /// `replacing` is the server revision an owner rebuild expects. The server refuses any other second install.
    static func plan(_ plan: SharedMealPlan, baseRevision: Int, replacing expectedRevision: Int? = nil) -> Data {
        let meals: [[String: Any]] = plan.meals.map { meal in
            [
                "id": meal.id.uuidString,
                "dayOffset": meal.dayOffset,
                "recipeSlug": meal.recipeSlug,
                "title": meal.title,
                "status": meal.status.rawValue,
            ]
        }
        var payload: [String: Any] = [
            "weekStart": BoardClock.civilString(plan.weekStart),
            "status": plan.status.rawValue,
            "isFinalized": plan.isFinalized,
            "meals": meals,
        ]
        if let expectedRevision {
            payload["replace"] = true
            payload["expectedRevision"] = expectedRevision
        }
        return encode(
            entityType: "plan",
            entityId: plan.id.uuidString,
            operationType: "upsert",
            baseRevision: baseRevision,
            payload: payload
        )
    }

    static func preference(
        householdId: UUID,
        baseRevision: Int,
        cookingDays: [Int],
        maxWeekdayMinutes: Int,
        preferredCategories: [String],
        preferredProteins: [String],
        avoidedIngredients: [String]
    ) -> Data {
        encode(
            entityType: "preference",
            entityId: householdId.uuidString,
            operationType: "update",
            baseRevision: baseRevision,
            payload: [
                "cookingDays": cookingDays,
                "maxWeekdayMinutes": maxWeekdayMinutes,
                "preferredCategories": preferredCategories,
                "preferredProteins": preferredProteins,
                "avoidedIngredients": avoidedIngredients,
            ]
        )
    }

    static func cook(mealId: UUID, baseRevision: Int) -> Data {
        encode(
            entityType: "meal",
            entityId: mealId.uuidString,
            operationType: "cook",
            baseRevision: baseRevision,
            payload: [:]
        )
    }

    static func skip(mealId: UUID, baseRevision: Int) -> Data {
        encode(
            entityType: "meal",
            entityId: mealId.uuidString,
            operationType: "skip",
            baseRevision: baseRevision,
            payload: [:]
        )
    }

    static func groceryRemove(id: UUID, itemKey: String) -> Data {
        encode(
            entityType: "grocery",
            entityId: id.uuidString,
            operationType: "remove",
            baseRevision: 0,
            payload: ["itemKey": itemKey]
        )
    }

    static func groceryCheck(id: UUID, itemKey: String, baseRevision: Int, isChecked: Bool) -> Data {
        encode(
            entityType: "grocery",
            entityId: id.uuidString,
            operationType: "check",
            baseRevision: baseRevision,
            payload: ["isChecked": isChecked, "itemKey": itemKey]
        )
    }

    private static func encode(
        entityType: String,
        entityId: String,
        operationType: String,
        baseRevision: Int,
        payload: [String: Any]
    ) -> Data {
        let object: [String: Any] = [
            "entityType": entityType,
            "entityId": entityId,
            "operationType": operationType,
            "baseRevision": baseRevision,
            "payload": payload,
        ]
        return (try? JSONSerialization.data(withJSONObject: object)) ?? Data()
    }
}

struct BoardPreferenceWire: Decodable, Equatable, Sendable {
    var cookingDays: [Int]
    var maxWeekdayMinutes: Int
    var preferredCategories: [String]
    var preferredProteins: [String]
    var avoidedIngredients: [String]
    var revision: Int
}

struct BoardPage: Decodable, Equatable, Sendable {
    var grocery: [SharedGroceryWire]
    var preference: BoardPreferenceWire?
    var plans: [BoardPlanWire]
    var activity: [BoardActivityWire]
    var cursor: Int?

    private enum CodingKeys: String, CodingKey {
        case grocery, preference, plans, activity, cursor
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        grocery = try container.decodeIfPresent([SharedGroceryWire].self, forKey: .grocery) ?? []
        preference = try container.decodeIfPresent(BoardPreferenceWire.self, forKey: .preference)
        plans = try container.decodeIfPresent([BoardPlanWire].self, forKey: .plans) ?? []
        activity = try container.decodeIfPresent([BoardActivityWire].self, forKey: .activity) ?? []
        cursor = try container.decodeIfPresent(Int.self, forKey: .cursor)
    }
}

private struct BoardErrorBody: Decodable {
    var error: String
}

private struct BoardConflictEnvelope: Decodable {
    var server: BoardMealEntity?

    private enum CodingKeys: String, CodingKey {
        case server
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        server = try? container.decode(BoardMealEntity.self, forKey: .server)
    }
}
