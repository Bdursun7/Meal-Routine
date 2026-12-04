import { AppError } from './errors.js'
import { isoTimestamp, type HouseholdStore } from './householdTypes.js'
import type { MemberRole } from './repository.js'

export const DIFFICULTIES = ['easyOnly', 'mostlyEasy', 'openToMedium', 'openToHard'] as const
export type Difficulty = (typeof DIFFICULTIES)[number]

export const DEFAULT_MAX_COOK_MINUTES = 60
export const DEFAULT_DIFFICULTY: Difficulty = 'mostlyEasy'

export interface MemberPreferenceFields {
  avoidedIngredients: string[]
  maxCookMinutes: number
  difficulty: Difficulty
  preferredCategories: string[]
  preferredProteins: string[]
}

export interface MemberPreferenceRow extends MemberPreferenceFields {
  householdId: string
  accountId: string
  revision: number
  updatedAt: Date
}

export interface MemberPreferenceStore {
  listMemberPreferences(householdId: string): Promise<MemberPreferenceRow[]>
  /**
   * Compare-and-set. `expectedRevision` 0 inserts; otherwise the stored row
   * must be at that revision. Returns null when the check fails.
   */
  saveMemberPreference(
    householdId: string,
    accountId: string,
    fields: MemberPreferenceFields,
    expectedRevision: number,
    now: Date,
  ): Promise<MemberPreferenceRow | null>
  deleteMemberPreferences(accountId: string, householdId?: string): Promise<void>
}

export interface MemberPreferenceView extends MemberPreferenceFields {
  accountId: string
  displayName: string
  role: MemberRole
  /** 0 means the member has not saved preferences yet; the merge skips them. */
  revision: number
  updatedAt: string | null
}

export interface MergedMemberPreferences extends MemberPreferenceFields {
  contributors: string[]
}

/**
 * The shared-week rule. Only members who saved count. Avoided ingredients are
 * a union (hard filter). Time is the shortest limit and difficulty the most
 * restrictive level, so nobody gets a meal they ruled out. Categories and
 * proteins are soft boosts, so they are a union too.
 */
export function mergeMemberPreferences(rows: MemberPreferenceView[]): MergedMemberPreferences {
  const saved = rows.filter((row) => row.revision > 0)
  if (saved.length === 0) {
    return {
      avoidedIngredients: [],
      maxCookMinutes: DEFAULT_MAX_COOK_MINUTES,
      difficulty: DEFAULT_DIFFICULTY,
      preferredCategories: [],
      preferredProteins: [],
      contributors: [],
    }
  }
  return {
    avoidedIngredients: union(saved.map((row) => row.avoidedIngredients)),
    maxCookMinutes: Math.min(...saved.map((row) => row.maxCookMinutes)),
    difficulty: DIFFICULTIES[Math.min(...saved.map((row) => DIFFICULTIES.indexOf(row.difficulty)))],
    preferredCategories: union(saved.map((row) => row.preferredCategories)),
    preferredProteins: union(saved.map((row) => row.preferredProteins)),
    contributors: saved.map((row) => row.accountId).sort(),
  }
}

function union(lists: string[][]): string[] {
  return [...new Set(lists.flat())].sort()
}

export interface MemberPreferenceService {
  list(accountId: string, householdId: string): Promise<{ members: MemberPreferenceView[]; merged: MergedMemberPreferences }>
  save(
    accountId: string,
    householdId: string,
    targetAccountId: string,
    baseRevision: number,
    fields: MemberPreferenceFields,
  ): Promise<MemberPreferenceView>
}

export function createMemberPreferenceService(
  households: HouseholdStore,
  store: MemberPreferenceStore,
  now: () => Date = () => new Date(),
): MemberPreferenceService {
  async function activeMembers(householdId: string, accountId: string) {
    return households.transaction(async (tx) => {
      const household = await tx.household(householdId)
      if (!household || household.deletedAt) throw new AppError('not_found', 404)
      const members = await tx.members(householdId)
      if (!members.some((member) => member.accountId === accountId)) throw new AppError('forbidden', 403)
      return members
    })
  }

  async function views(householdId: string, members: Awaited<ReturnType<typeof activeMembers>>) {
    const rows = new Map((await store.listMemberPreferences(householdId)).map((row) => [row.accountId, row]))
    return members.map((member) => view(member, rows.get(member.accountId)))
  }

  return {
    async list(accountId, householdId) {
      const members = await activeMembers(householdId, accountId)
      const rows = await views(householdId, members)
      return { members: rows, merged: mergeMemberPreferences(rows) }
    },
    async save(accountId, householdId, targetAccountId, baseRevision, fields) {
      const members = await activeMembers(householdId, accountId)
      if (targetAccountId !== accountId) throw new AppError('forbidden', 403)
      const me = members.find((member) => member.accountId === accountId)
      if (!me) throw new AppError('forbidden', 403)
      const saved = await store.saveMemberPreference(householdId, accountId, normalize(fields), baseRevision, now())
      if (!saved) {
        const current = (await views(householdId, members)).find((row) => row.accountId === accountId) ?? null
        throw new AppError('version_conflict', 409, undefined, {
          entityType: 'memberPreference',
          entityId: accountId,
          server: current,
        })
      }
      return view(me, saved)
    },
  }
}

function normalize(fields: MemberPreferenceFields): MemberPreferenceFields {
  const clean = (list: string[]) => [...new Set(list.map((item) => item.trim()).filter((item) => item !== ''))].sort()
  return {
    avoidedIngredients: clean(fields.avoidedIngredients),
    maxCookMinutes: fields.maxCookMinutes,
    difficulty: fields.difficulty,
    preferredCategories: clean(fields.preferredCategories),
    preferredProteins: clean(fields.preferredProteins),
  }
}

function view(
  member: { accountId: string; displayName: string; role: MemberRole },
  row: MemberPreferenceRow | undefined,
): MemberPreferenceView {
  return {
    accountId: member.accountId,
    displayName: member.displayName,
    role: member.role,
    revision: row?.revision ?? 0,
    updatedAt: row ? isoTimestamp(row.updatedAt) : null,
    avoidedIngredients: row?.avoidedIngredients ?? [],
    maxCookMinutes: row?.maxCookMinutes ?? DEFAULT_MAX_COOK_MINUTES,
    difficulty: row?.difficulty ?? DEFAULT_DIFFICULTY,
    preferredCategories: row?.preferredCategories ?? [],
    preferredProteins: row?.preferredProteins ?? [],
  }
}

export function createMemoryMemberPreferences(): MemberPreferenceStore {
  const rows = new Map<string, MemberPreferenceRow>()
  const key = (householdId: string, accountId: string) => `${householdId}:${accountId}`
  const copy = (row: MemberPreferenceRow): MemberPreferenceRow => ({
    ...row,
    avoidedIngredients: [...row.avoidedIngredients],
    preferredCategories: [...row.preferredCategories],
    preferredProteins: [...row.preferredProteins],
    updatedAt: new Date(row.updatedAt),
  })
  return {
    async listMemberPreferences(householdId) {
      return [...rows.values()].filter((row) => row.householdId === householdId).map(copy)
    },
    async saveMemberPreference(householdId, accountId, fields, expectedRevision, now) {
      const current = rows.get(key(householdId, accountId))
      if ((current?.revision ?? 0) !== expectedRevision) return null
      const next: MemberPreferenceRow = {
        householdId,
        accountId,
        ...fields,
        revision: expectedRevision + 1,
        updatedAt: now,
      }
      rows.set(key(householdId, accountId), copy(next))
      return copy(next)
    },
    async deleteMemberPreferences(accountId, householdId) {
      for (const [id, row] of rows) {
        if (row.accountId === accountId && (householdId === undefined || row.householdId === householdId)) rows.delete(id)
      }
    },
  }
}
