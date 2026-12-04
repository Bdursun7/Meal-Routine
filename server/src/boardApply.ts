import { randomUUID } from 'node:crypto'
import { AppError } from './errors.js'
import { isoTimestamp } from './householdTypes.js'
import { publicBoard, type ActivityRow, type BoardDocument, type ChangeRow, type GroceryRow, type MealRow, type PlanRow } from './boardTypes.js'

const PLAN_STATUS = new Set(['draft', 'needsDecisions', 'ready', 'inProgress', 'completed'])
const MEAL_STATUS = new Set(['proposed', 'accepted', 'vetoed', 'replaced', 'cooked', 'skipped'])
const REACTIONS = new Set(['want', 'okay', 'veto'])

export interface MutationInput {
  entityType: 'grocery' | 'meal' | 'reaction' | 'plan' | 'preference'
  entityId: string
  operationType: 'add' | 'check' | 'replace' | 'set' | 'upsert' | 'update' | 'cook' | 'skip' | 'remove'
  baseRevision: number
  payload: Record<string, unknown>
}

export interface BoardActor {
  accountId: string
  displayName: string
  /** Missing means owner, for callers that predate F2 roles. */
  role?: 'owner' | 'member'
}

export interface MutationResult {
  cursor: number
  entityType: string
  entityId: string
  revision: number
  entity: unknown
}

export function applyMutation(
  document: BoardDocument,
  input: MutationInput,
  actor: BoardActor,
  now: Date,
): { document: BoardDocument; result: MutationResult; change: ChangeRow } {
  const next = structuredClone(document)
  let entity: unknown
  let entityType = input.entityType
  let entityId = input.entityId
  let revision = input.baseRevision
  let operationType = input.operationType

  if (input.entityType === 'grocery' && input.operationType === 'add') {
    const itemKey = text(input.payload.itemKey, 'itemKey')
    const measured = groceryAmount(input.payload)
    const mode = input.payload.mode === undefined ? 'add' : text(input.payload.mode, 'mode')
    if (mode !== 'add' && mode !== 'set') throw new AppError('invalid_request', 400)
    const existing = next.grocery.find((row) => row.itemKey === itemKey)
    if (!existing) {
      if (input.baseRevision !== 0) conflict('grocery', input.entityId, null)
      const created: GroceryRow = {
        id: uuid(input.entityId),
        householdId: next.preference.householdId,
        itemKey,
        quantity: measured.quantity,
        unit: measured.unit,
        lineSource: measured.lineSource,
        isChecked: false,
        updatedBy: actor.accountId,
        revision: 1,
      }
      next.grocery.push(created)
      entity = publicGrocery(created)
      revision = 1
      entityId = created.id
    } else if (mode === 'set') {
      // Absolute quantity. A matching amount is a no-op, so two devices that
      // observe the same shortfall do not add it twice. A checked row stays.
      entityId = existing.id
      revision = existing.revision
      const sameAmount = sameQuantity(existing.quantity, measured.quantity)
        && existing.unit === measured.unit
        && (measured.lineSource === null || existing.lineSource === measured.lineSource)
      if (!existing.isChecked && !sameAmount) {
        if (existing.revision !== input.baseRevision) conflict('grocery', existing.id, publicGrocery(existing))
        existing.quantity = measured.quantity
        existing.unit = measured.unit
        if (measured.lineSource) existing.lineSource = measured.lineSource
        existing.revision += 1
        existing.updatedBy = actor.accountId
        revision = existing.revision
      }
      entity = publicGrocery(existing)
    } else {
      if (existing.revision !== input.baseRevision) conflict('grocery', existing.id, publicGrocery(existing))
      if (measured.unit) {
        if (existing.unit && existing.unit !== measured.unit) throw new AppError('invalid_request', 400)
        existing.quantity = snapQuantity(existing.quantity + measured.quantity)
        existing.unit = measured.unit
      } else if (existing.unit) {
        throw new AppError('invalid_request', 400)
      } else {
        existing.quantity += measured.quantity
      }
      if (measured.lineSource) existing.lineSource = measured.lineSource
      existing.revision += 1
      existing.updatedBy = actor.accountId
      entity = publicGrocery(existing)
      revision = existing.revision
      entityId = existing.id
    }
  } else if (input.entityType === 'grocery' && input.operationType === 'remove') {
    const itemKey = text(input.payload.itemKey, 'itemKey')
    const index = next.grocery.findIndex((row) => row.itemKey === itemKey)
    if (index >= 0) {
      const existing = next.grocery[index]
      next.grocery.splice(index, 1)
      entity = publicGrocery(existing)
      entityId = existing.id
      revision = existing.revision
    } else {
      entity = { itemKey, removed: true }
      revision = 0
    }
  } else if (input.entityType === 'grocery' && input.operationType === 'check') {
    const itemKey = typeof input.payload.itemKey === 'string' ? input.payload.itemKey : ''
    const row = next.grocery.find((item) => item.id === input.entityId)
      ?? (itemKey ? next.grocery.find((item) => item.itemKey === itemKey) : undefined)
    if (!row) throw new AppError('not_found', 404)
    if (row.revision !== input.baseRevision) conflict('grocery', row.id, publicGrocery(row))
    row.isChecked = bool(input.payload.isChecked, 'isChecked')
    row.revision += 1
    row.updatedBy = actor.accountId
    entity = publicGrocery(row)
    revision = row.revision
    pushActivity(next, actor, now, 'groceryChecked', row.itemKey, row.isChecked ? 'İşaretlendi' : 'İşaret kalktı')
  } else if (input.entityType === 'meal' && (input.operationType === 'replace' || input.operationType === 'cook' || input.operationType === 'skip')) {
    const meal = findMeal(next, input.entityId)
    if (meal.revision !== input.baseRevision) conflict('meal', meal.id, publicMeal(meal))
    if (input.operationType === 'cook') {
      if (meal.status !== 'cooked') {
        meal.status = 'cooked'
        meal.cookedAt = isoTimestamp(now)
        meal.skippedAt = null
        meal.revision += 1
        pushActivity(next, actor, now, 'mealCooked', meal.title, 'Pişti')
      }
    } else if (input.operationType === 'skip') {
      if (meal.status !== 'cooked' && meal.status !== 'skipped') {
        meal.status = 'skipped'
        meal.skippedAt = isoTimestamp(now)
        meal.cookedAt = null
        meal.revision += 1
        pushActivity(next, actor, now, 'mealSkipped', meal.title, 'Atlandı')
      }
    } else {
      const previousTitle = meal.title
      const nextTitle = text(input.payload.title, 'title')
      meal.recipeSlug = text(input.payload.recipeSlug, 'recipeSlug')
      meal.title = nextTitle
      meal.status = 'replaced'
      meal.replacedAt = isoTimestamp(now)
      meal.cookedAt = null
      meal.skippedAt = null
      meal.reactions = []
      meal.revision += 1
      pushActivity(next, actor, now, 'replacement', nextTitle, replacementDetail(previousTitle, nextTitle))
    }
    entity = publicMeal(meal)
    revision = meal.revision
  } else if (input.entityType === 'reaction' && input.operationType === 'set') {
    const meal = findMeal(next, input.entityId)
    const mealRevision = input.payload.mealRevision
    if (typeof mealRevision === 'number' && mealRevision !== meal.revision) {
      conflict('meal', meal.id, publicMeal(meal))
    }
    const reactionName = text(input.payload.reaction, 'reaction')
    if (!REACTIONS.has(reactionName)) throw new AppError('invalid_request', 400)
    const current = meal.reactions.find((row) => row.accountId === actor.accountId)
    if (current) {
      if (current.revision !== input.baseRevision) conflict('reaction', meal.id, publicMeal(meal))
      current.reaction = reactionName as 'want' | 'okay' | 'veto'
      current.revision += 1
    } else if (input.baseRevision !== 0) {
      conflict('reaction', meal.id, publicMeal(meal))
    } else {
      meal.reactions.push({
        id: randomUUID(),
        mealId: meal.id,
        accountId: actor.accountId,
        reaction: reactionName as 'want' | 'okay' | 'veto',
        revision: 1,
      })
    }
    if (meal.reactions.some((row) => row.reaction === 'veto')) meal.status = 'vetoed'
    else if (meal.status === 'vetoed') meal.status = 'proposed'
    meal.revision += 1
    entity = publicMeal(meal)
    revision = meal.revision
    entityType = 'meal'
    pushActivity(
      next,
      actor,
      now,
      reactionName === 'veto' ? 'veto' : reactionName,
      meal.title,
      reactionDetail(reactionName),
    )
  } else if (input.entityType === 'preference' && input.operationType === 'update') {
    const preference = next.preference
    if (preference.revision !== input.baseRevision) conflict('preference', preference.householdId, publicPreference(preference))
    if (input.payload.cookingDays !== undefined) {
      const cookingDays = intList(input.payload.cookingDays)
      if (!sameDays(preference.cookingDays, cookingDays)) requireOwner(actor)
      preference.cookingDays = cookingDays
    }
    if (input.payload.maxWeekdayMinutes !== undefined) {
      preference.maxWeekdayMinutes = positiveInt(input.payload.maxWeekdayMinutes, 'maxWeekdayMinutes')
    }
    if (input.payload.preferredCategories !== undefined) preference.preferredCategories = stringList(input.payload.preferredCategories)
    if (input.payload.preferredProteins !== undefined) preference.preferredProteins = stringList(input.payload.preferredProteins)
    if (input.payload.avoidedIngredients !== undefined) preference.avoidedIngredients = stringList(input.payload.avoidedIngredients)
    preference.revision += 1
    entity = publicPreference(preference)
    revision = preference.revision
    entityId = preference.householdId
  } else if (input.entityType === 'plan' && input.operationType === 'upsert') {
    const weekStart = dateText(input.payload.weekStart)
    const status = text(input.payload.status, 'status')
    if (!PLAN_STATUS.has(status)) throw new AppError('invalid_request', 400)
    let plan = next.plans.find((row) => row.id === input.entityId)
    if (!plan) {
      const sameWeek = next.plans.find((row) => row.weekStart === weekStart)
      if (sameWeek) {
        // One canonical plan per week. A second install is refused with the
        // board so the phone adopts the server plan. Only an explicit owner
        // replace with the current revision may rebuild it under its own id.
        if (!isExplicitReplace(input.payload, sameWeek)) planExists(sameWeek, next)
        requireOwner(actor)
        plan = sameWeek
      }
    }
    if (!plan) {
      if (input.baseRevision !== 0) conflict('plan', input.entityId, null)
      requireOwner(actor)
      const createdId = uuid(input.entityId)
      plan = {
        id: createdId,
        householdId: next.preference.householdId,
        weekStart,
        status: status as PlanRow['status'],
        isFinalized: bool(input.payload.isFinalized ?? false, 'isFinalized'),
        revision: 1,
        meals: stampMeals(mealsFrom(input.payload.meals, createdId), now),
      }
      next.plans.push(plan)
      pushActivity(next, actor, now, 'planGenerated', 'Bu hafta', 'Ortak plan kuruldu')
    } else {
      const replacing = plan.id !== input.entityId
      if (!replacing && !canRevisePlan(plan, input.baseRevision)) conflict('plan', plan.id, publicPlan(plan))
      const incoming = input.payload.meals === undefined ? null : stampMeals(mealsFrom(input.payload.meals, plan.id), now)
      const mealsChanged = incoming !== null && !sameMeals(plan.meals, incoming)
      // Status-only upserts (finalize, statuses) stay open to every member.
      if (incoming !== null && !sameDishes(plan.meals, incoming)) requireOwner(actor)
      plan.weekStart = weekStart
      plan.status = status as PlanRow['status']
      plan.isFinalized = bool(input.payload.isFinalized ?? plan.isFinalized, 'isFinalized')
      if (incoming) plan.meals = mergePlanMeals(plan.meals, incoming)
      plan.revision += 1
      if (mealsChanged) pushActivity(next, actor, now, 'planGenerated', 'Bu hafta', 'Ortak plan kuruldu')
    }
    entity = publicPlan(plan)
    revision = plan.revision
    entityId = plan.id
  } else {
    throw new AppError('invalid_request', 400)
  }

  const change: ChangeRow = {
    cursor: 0,
    entityType,
    entityId,
    operationType,
    revision,
    payload: entity,
  }
  return {
    document: next,
    change,
    result: { cursor: 0, entityType, entityId, revision, entity },
  }
}

function findMeal(document: BoardDocument, mealId: string): MealRow {
  for (const plan of document.plans) {
    const meal = plan.meals.find((row) => row.id === mealId)
    if (meal) return meal
  }
  throw new AppError('not_found', 404)
}

function mealsFrom(value: unknown, planId: string): MealRow[] {
  if (value === undefined) return []
  if (!Array.isArray(value)) throw new AppError('invalid_request', 400)
  return value.map((raw) => {
    if (!raw || typeof raw !== 'object') throw new AppError('invalid_request', 400)
    const meal = raw as Record<string, unknown>
    const status = meal.status === undefined ? 'proposed' : text(meal.status, 'status')
    if (!MEAL_STATUS.has(status)) throw new AppError('invalid_request', 400)
    return {
      id: uuid(text(meal.id, 'id')),
      planId,
      dayOffset: intIn(meal.dayOffset, 0, 6),
      recipeSlug: text(meal.recipeSlug, 'recipeSlug'),
      title: text(meal.title, 'title'),
      recipeOwnerAccountId: meal.recipeOwnerAccountId ? uuid(text(meal.recipeOwnerAccountId, 'recipeOwnerAccountId')) : null,
      status: status as MealRow['status'],
      revision: 1,
      reactions: [],
      cookedAt: null,
      replacedAt: null,
      skippedAt: null,
    }
  })
}

/** `replace: true` plus the server's current revision. Anything else is a second install. */
function isExplicitReplace(payload: Record<string, unknown>, plan: PlanRow): boolean {
  if (payload.replace !== true) return false
  const expected = payload.expectedRevision
  return typeof expected === 'number' && Number.isInteger(expected) && expected === plan.revision
}

function planExists(plan: PlanRow, document: BoardDocument): never {
  throw new AppError('version_conflict', 409, undefined, {
    entityType: 'plan',
    entityId: plan.id,
    reason: 'plan_exists',
    server: publicPlan(plan),
    board: publicBoard(document),
  })
}

function requireOwner(actor: BoardActor) {
  if ((actor.role ?? 'owner') !== 'owner') throw new AppError('owner_only', 403)
}

function sameDays(current: number[], incoming: number[]): boolean {
  const left = [...new Set(current)].sort((a, b) => a - b)
  const right = [...new Set(incoming)].sort((a, b) => a - b)
  return left.length === right.length && left.every((day, index) => day === right[index])
}

/** Same evenings and dishes. Meal statuses may differ. */
function sameDishes(current: MealRow[], incoming: MealRow[]): boolean {
  if (current.length !== incoming.length) return false
  const byId = new Map(current.map((meal) => [meal.id, meal]))
  return incoming.every((meal) => {
    const existing = byId.get(meal.id)
    return existing !== undefined
      && existing.dayOffset === meal.dayOffset
      && existing.recipeSlug === meal.recipeSlug
      && existing.title === meal.title
  })
}

/** A create, or a rebuild of a week nobody has edited yet, may use base 0. */
function canRevisePlan(plan: PlanRow, baseRevision: number): boolean {
  if (baseRevision === plan.revision) return true
  if (baseRevision !== 0 || plan.revision !== 1) return false
  return plan.meals.every((meal) => meal.revision === 1 && meal.reactions.length === 0)
}

function stampMeals(meals: MealRow[], now: Date): MealRow[] {
  const stamp = isoTimestamp(now)
  return meals.map((meal) => {
    const copy = { ...meal }
    if (copy.status === 'cooked') copy.cookedAt = copy.cookedAt ?? stamp
    if (copy.status === 'replaced') copy.replacedAt = copy.replacedAt ?? stamp
    if (copy.status === 'skipped') copy.skippedAt = copy.skippedAt ?? stamp
    if (copy.status !== 'cooked') copy.cookedAt = null
    if (copy.status !== 'skipped') copy.skippedAt = null
    return copy
  })
}

function sameMeals(current: MealRow[], incoming: MealRow[]): boolean {
  if (current.length !== incoming.length) return false
  const byId = new Map(current.map((meal) => [meal.id, meal]))
  return incoming.every((meal) => {
    const existing = byId.get(meal.id)
    return existing !== undefined
      && existing.dayOffset === meal.dayOffset
      && existing.recipeSlug === meal.recipeSlug
      && existing.title === meal.title
      && existing.status === meal.status
  })
}

/** Keeps reactions on an evening whose dish did not change. A new dish starts clean. */
function mergePlanMeals(current: MealRow[], incoming: MealRow[]): MealRow[] {
  const byId = new Map(current.map((meal) => [meal.id, meal]))
  return incoming.map((meal) => {
    const existing = byId.get(meal.id)
    if (!existing) return meal
    const sameDish = existing.recipeSlug === meal.recipeSlug && existing.title === meal.title
    if (!sameDish) {
      return {
        ...meal,
        revision: existing.revision + 1,
        reactions: [],
        cookedAt: meal.status === 'cooked' ? meal.cookedAt : null,
        replacedAt: meal.status === 'replaced' ? meal.replacedAt : null,
        skippedAt: meal.status === 'skipped' ? meal.skippedAt : null,
      }
    }
    const moved = existing.dayOffset !== meal.dayOffset || existing.status !== meal.status
    if (!moved) return existing
    return {
      ...existing,
      dayOffset: meal.dayOffset,
      status: meal.status,
      cookedAt: meal.status === 'cooked' ? (existing.cookedAt ?? meal.cookedAt) : null,
      skippedAt: meal.status === 'skipped' ? (existing.skippedAt ?? meal.skippedAt) : null,
      replacedAt: meal.status === 'replaced' ? (existing.replacedAt ?? meal.replacedAt) : existing.replacedAt,
      revision: existing.revision + 1,
    }
  })
}

function replacementDetail(previousTitle: string, nextTitle: string): string {
  const previous = previousTitle.trim() || 'Önceki yemek'
  const next = nextTitle.trim() || 'Yeni yemek'
  return `${previous} yerine ${next} geldi`
}

function reactionDetail(reactionName: string): string {
  if (reactionName === 'want') return 'İstiyorum'
  if (reactionName === 'okay') return 'Olur'
  if (reactionName === 'veto') return 'Bu hafta olmaz'
  return 'Tepki güncellendi'
}

function pushActivity(
  document: BoardDocument,
  actor: BoardActor,
  now: Date,
  kind: string,
  mealTitle: string,
  detail: string,
) {
  const row: ActivityRow = {
    id: randomUUID(),
    householdId: document.preference.householdId,
    actorAccountId: actor.accountId,
    actorName: actor.displayName,
    kind,
    mealTitle,
    detail,
    createdAt: isoTimestamp(now),
  }
  document.activity.unshift(row)
  document.activity = document.activity.slice(0, 40)
}

function conflict(entityType: string, entityId: string, server: unknown): never {
  throw new AppError('version_conflict', 409, undefined, { entityType, entityId, server })
}

function publicGrocery(row: GroceryRow) {
  return {
    id: row.id,
    itemKey: row.itemKey,
    quantity: row.quantity,
    unit: row.unit,
    lineSource: row.lineSource,
    isChecked: row.isChecked,
    updatedBy: row.updatedBy,
    revision: row.revision,
  }
}

function publicMeal(meal: MealRow) {
  return {
    id: meal.id,
    dayOffset: meal.dayOffset,
    recipeSlug: meal.recipeSlug,
    title: meal.title,
    recipeOwnerAccountId: meal.recipeOwnerAccountId,
    status: meal.status,
    revision: meal.revision,
    cookedAt: meal.cookedAt,
    replacedAt: meal.replacedAt,
    skippedAt: meal.skippedAt,
    reactions: meal.reactions.map((reaction) => ({
      id: reaction.id,
      accountId: reaction.accountId,
      reaction: reaction.reaction,
      revision: reaction.revision,
    })),
  }
}

function publicPlan(plan: PlanRow) {
  return {
    id: plan.id,
    weekStart: plan.weekStart,
    status: plan.status,
    isFinalized: plan.isFinalized,
    revision: plan.revision,
    meals: plan.meals.map(publicMeal),
  }
}

function publicPreference(row: BoardDocument['preference']) {
  return {
    cookingDays: row.cookingDays,
    maxWeekdayMinutes: row.maxWeekdayMinutes,
    preferredCategories: row.preferredCategories,
    preferredProteins: row.preferredProteins,
    avoidedIngredients: row.avoidedIngredients,
    revision: row.revision,
  }
}

function text(value: unknown, field: string): string {
  if (typeof value !== 'string' || value.trim() === '' || value.length > 200) throw new AppError('invalid_request', 400)
  void field
  return value.trim()
}

function dateText(value: unknown): string {
  const raw = text(value, 'weekStart')
  if (!/^\d{4}-\d{2}-\d{2}$/.test(raw)) throw new AppError('invalid_request', 400)
  return raw
}

function positiveInt(value: unknown, field: string): number {
  void field
  if (typeof value !== 'number' || !Number.isInteger(value) || value < 1 || value > 999) {
    throw new AppError('invalid_request', 400)
  }
  return value
}

const LINE_SOURCES = new Set(['plan', 'shortfall', 'threshold', 'cookGap', 'typed'])

const UNIT_ALIASES: Record<string, string> = {
  adet: 'piece',
  gram: 'g',
  gr: 'g',
  kilogram: 'kg',
  litre: 'l',
  liter: 'l',
  mililitre: 'ml',
  millilitre: 'ml',
}

/** Plan lines stay integers (0008, 1…999). A unit opts into the 0014 decimal. */
function groceryAmount(payload: Record<string, unknown>): { quantity: number; unit: string | null; lineSource: string | null } {
  const rawUnit = payload.unit
  const unit = rawUnit === undefined || rawUnit === null || rawUnit === '' ? null : normalizeGroceryUnit(text(rawUnit, 'unit'))
  const lineSource = groceryLineSource(payload.lineSource)
  if (!unit) {
    return { quantity: positiveInt(payload.quantity ?? 1, 'quantity'), unit: null, lineSource }
  }
  return { quantity: positiveDecimal(payload.quantity, unit), unit, lineSource }
}

function groceryLineSource(value: unknown): string | null {
  if (value === undefined || value === null || value === '') return null
  const raw = text(value, 'lineSource')
  if (!LINE_SOURCES.has(raw)) throw new AppError('invalid_request', 400)
  return raw
}

function normalizeGroceryUnit(raw: string): string {
  const trimmed = raw.trim()
  return UNIT_ALIASES[trimmed.toLowerCase()] ?? trimmed
}

function unitCap(unit: string): number {
  switch (unit) {
    case 'g':
    case 'ml':
      return 100_000
    case 'kg':
    case 'l':
      return 100
    case 'piece':
    case 'tbsp':
    case 'tsp':
    case 'clove':
    case 'slice':
    case 'sprig':
    case 'pinch':
    case 'cup':
      return 9_999
    default:
      return 100_000
  }
}

function positiveDecimal(value: unknown, unit: string): number {
  if (typeof value !== 'number' || !Number.isFinite(value) || value <= 0) throw new AppError('invalid_request', 400)
  const snapped = snapQuantity(value)
  if (snapped <= 0 || snapped > unitCap(unit)) throw new AppError('invalid_request', 400)
  return snapped
}

function snapQuantity(value: number): number {
  return Math.round(value * 1000) / 1000
}

function sameQuantity(left: number, right: number): boolean {
  return Math.abs(left - right) < 0.0005
}

/** Integer column kept for older readers. Not the value a 0014 client displays. */
export function legacyGroceryInt(quantity: number): number {
  const rounded = Math.round(quantity)
  if (rounded < 1) return 1
  if (rounded > 999) return 999
  return rounded
}

function bool(value: unknown, field: string): boolean {
  void field
  if (typeof value !== 'boolean') throw new AppError('invalid_request', 400)
  return value
}

function intIn(value: unknown, min: number, max: number): number {
  if (typeof value !== 'number' || !Number.isInteger(value) || value < min || value > max) {
    throw new AppError('invalid_request', 400)
  }
  return value
}

function intList(value: unknown): number[] {
  if (!Array.isArray(value)) throw new AppError('invalid_request', 400)
  return value.map((item) => intIn(item, 0, 6))
}

function stringList(value: unknown): string[] {
  if (!Array.isArray(value)) throw new AppError('invalid_request', 400)
  return value.map((item) => text(item, 'item'))
}

function uuid(value: string): string {
  if (!/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(value)) {
    throw new AppError('invalid_request', 400)
  }
  return value.toLowerCase()
}
