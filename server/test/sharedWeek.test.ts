import { describe, expect, it } from 'vitest'
import { buildApp } from '../src/app.js'
import { mergeMemberPreferences, type MemberPreferenceView } from '../src/memberPreferences.js'
import { identityToken, memoryRepo, testConfig, testVerifier } from './helpers.js'
import type { FastifyInstance } from 'fastify'

type Auth = { authorization: string }

const week = '2030-06-03'
const planA = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaa01'
const planB = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaa02'
const mealA = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbb01'
const mealB = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbb02'

async function signIn(app: FastifyInstance, subject: string, givenName: string) {
  const response = await app.inject({
    method: 'POST',
    url: '/v1/auth/apple',
    payload: { identityToken: identityToken({ subject, givenName, familyName: '' }), givenName },
  })
  expect(response.statusCode).toBe(200)
  const body = response.json()
  return { accountId: body.account.id as string, auth: { authorization: `Bearer ${body.accessToken}` } }
}

/** Owner Ada and member Bea in one home. */
async function home() {
  const app = buildApp({ repo: memoryRepo(), config: testConfig(), verifier: testVerifier() })
  const ada = await signIn(app, 'f2-ada', 'Ada')
  const bea = await signIn(app, 'f2-bea', 'Bea')
  const created = await app.inject({ method: 'POST', url: '/v1/households', headers: ada.auth, payload: { name: 'Ev' } })
  expect(created.statusCode).toBe(200)
  const householdId = created.json().household.id as string
  const invite = await app.inject({ method: 'POST', url: `/v1/households/${householdId}/invites`, headers: ada.auth })
  const code = invite.json().household.invites[0].code as string
  expect((await app.inject({ method: 'POST', url: `/v1/invites/${code}/accept`, headers: bea.auth })).statusCode).toBe(200)
  return { app, ada, bea, householdId }
}

function mutate(app: FastifyInstance, householdId: string, auth: Auth, key: string, body: Record<string, unknown>) {
  return app.inject({
    method: 'POST',
    url: `/v1/households/${householdId}/mutations`,
    headers: { ...auth, 'idempotency-key': key },
    payload: body,
  })
}

function planUpsert(entityId: string, baseRevision: number, meals: Record<string, unknown>[], extra: Record<string, unknown> = {}) {
  return {
    entityType: 'plan',
    entityId,
    operationType: 'upsert',
    baseRevision,
    payload: { weekStart: week, status: 'draft', isFinalized: false, meals, ...extra },
  }
}

const firstMeals = [{ id: mealA, dayOffset: 0, recipeSlug: 'corba', title: 'Çorba' }]
const otherMeals = [{ id: mealB, dayOffset: 1, recipeSlug: 'pilav', title: 'Pilav' }]

function putPrefs(app: FastifyInstance, householdId: string, auth: Auth, accountId: string, body: Record<string, unknown>) {
  return app.inject({
    method: 'PUT',
    url: `/v1/households/${householdId}/member-preferences/${accountId}`,
    headers: auth,
    payload: body,
  })
}

const prefs = (baseRevision: number, overrides: Record<string, unknown> = {}) => ({
  baseRevision,
  avoidedIngredients: [],
  maxCookMinutes: 60,
  difficulty: 'openToMedium',
  preferredCategories: [],
  preferredProteins: [],
  ...overrides,
})

describe('canonical shared week', () => {
  it('only the owner installs or rebuilds the week and picks cooking days', async () => {
    const { app, ada, bea, householdId } = await home()

    const memberInstall = await mutate(app, householdId, bea.auth, 'bea-install', planUpsert(planB, 0, otherMeals))
    expect(memberInstall.statusCode).toBe(403)
    expect(memberInstall.json().error).toBe('owner_only')

    const ownerInstall = await mutate(app, householdId, ada.auth, 'ada-install', planUpsert(planA, 0, firstMeals))
    expect(ownerInstall.statusCode).toBe(200)

    const memberRebuild = await mutate(app, householdId, bea.auth, 'bea-rebuild', planUpsert(planA, 1, otherMeals))
    expect(memberRebuild.statusCode).toBe(403)
    expect(memberRebuild.json().error).toBe('owner_only')

    const memberReplace = await mutate(app, householdId, bea.auth, 'bea-replace', planUpsert(planB, 0, otherMeals, { replace: true, expectedRevision: 1 }))
    expect(memberReplace.statusCode).toBe(403)

    const memberFinalize = await mutate(app, householdId, bea.auth, 'bea-finalize', planUpsert(planA, 1, [{ ...firstMeals[0], status: 'accepted' }], { status: 'ready', isFinalized: true }))
    expect(memberFinalize.statusCode).toBe(200)
    expect(memberFinalize.json().entity).toMatchObject({ isFinalized: true, status: 'ready' })

    const memberDays = await mutate(app, householdId, bea.auth, 'bea-days', {
      entityType: 'preference', entityId: householdId, operationType: 'update', baseRevision: 1,
      payload: { cookingDays: [0, 2, 4] },
    })
    expect(memberDays.statusCode).toBe(403)
    expect(memberDays.json().error).toBe('owner_only')

    const memberLegacyField = await mutate(app, householdId, bea.auth, 'bea-legacy', {
      entityType: 'preference', entityId: householdId, operationType: 'update', baseRevision: 1,
      payload: { cookingDays: [], maxWeekdayMinutes: 45 },
    })
    expect(memberLegacyField.statusCode).toBe(200)

    const ownerDays = await mutate(app, householdId, ada.auth, 'ada-days', {
      entityType: 'preference', entityId: householdId, operationType: 'update', baseRevision: 2,
      payload: { cookingDays: [0, 2, 4] },
    })
    expect(ownerDays.statusCode).toBe(200)
    expect(ownerDays.json().entity.cookingDays).toEqual([0, 2, 4])

    const board = await app.inject({ method: 'GET', url: `/v1/households/${householdId}/board`, headers: bea.auth })
    expect(board.json().plans).toHaveLength(1)
    expect(board.json().plans[0].meals.map((meal: { recipeSlug: string }) => meal.recipeSlug)).toEqual(['corba'])
    await app.close()
  })

  it('refuses a second install for the same week and returns the canonical board', async () => {
    const { app, ada, householdId } = await home()
    expect((await mutate(app, householdId, ada.auth, 'install-1', planUpsert(planA, 0, firstMeals))).statusCode).toBe(200)

    const second = await mutate(app, householdId, ada.auth, 'install-2', planUpsert(planB, 0, otherMeals))
    expect(second.statusCode).toBe(409)
    const body = second.json()
    expect(body).toMatchObject({ error: 'version_conflict', reason: 'plan_exists', entityType: 'plan', entityId: planA })
    expect(body.server.id).toBe(planA)
    expect(body.board.plans).toHaveLength(1)
    expect(body.board.plans[0].id).toBe(planA)

    const staleReplace = await mutate(app, householdId, ada.auth, 'replace-stale', planUpsert(planB, 0, otherMeals, { replace: true, expectedRevision: 7 }))
    expect(staleReplace.statusCode).toBe(409)
    expect(staleReplace.json().reason).toBe('plan_exists')

    const replace = await mutate(app, householdId, ada.auth, 'replace-ok', planUpsert(planB, 0, otherMeals, { replace: true, expectedRevision: 1 }))
    expect(replace.statusCode).toBe(200)
    expect(replace.json().entityId).toBe(planA)
    expect(replace.json().entity.revision).toBe(2)
    expect(replace.json().entity.meals.map((meal: { recipeSlug: string }) => meal.recipeSlug)).toEqual(['pilav'])

    const board = await app.inject({ method: 'GET', url: `/v1/households/${householdId}/board`, headers: ada.auth })
    expect(board.json().plans).toHaveLength(1)
    expect(board.json().plans[0].id).toBe(planA)
    await app.close()
  })
})

describe('member preferences', () => {
  it('each member writes only their own row and everyone reads all rows', async () => {
    const { app, ada, bea, householdId } = await home()

    const empty = await app.inject({ method: 'GET', url: `/v1/households/${householdId}/member-preferences`, headers: bea.auth })
    expect(empty.statusCode).toBe(200)
    expect(empty.json().members.map((row: { accountId: string; revision: number }) => [row.accountId, row.revision]))
      .toEqual(expect.arrayContaining([[ada.accountId, 0], [bea.accountId, 0]]))
    expect(empty.json().merged).toMatchObject({ maxCookMinutes: 60, difficulty: 'mostlyEasy', contributors: [] })

    const adaSave = await putPrefs(app, householdId, ada.auth, ada.accountId, prefs(0, { avoidedIngredients: ['mushroom'], maxCookMinutes: 45 }))
    expect(adaSave.statusCode).toBe(200)
    expect(adaSave.json()).toMatchObject({ accountId: ada.accountId, revision: 1, maxCookMinutes: 45, avoidedIngredients: ['mushroom'] })

    const crossWrite = await putPrefs(app, householdId, bea.auth, ada.accountId, prefs(1, { avoidedIngredients: [] }))
    expect(crossWrite.statusCode).toBe(403)

    const stale = await putPrefs(app, householdId, ada.auth, ada.accountId, prefs(0))
    expect(stale.statusCode).toBe(409)
    expect(stale.json()).toMatchObject({ error: 'version_conflict', entityType: 'memberPreference' })
    expect(stale.json().server.revision).toBe(1)

    const invalid = await putPrefs(app, householdId, bea.auth, bea.accountId, prefs(0, { difficulty: 'expert' }))
    expect(invalid.statusCode).toBe(400)

    const beaSave = await putPrefs(app, householdId, bea.auth, bea.accountId, prefs(0, { avoidedIngredients: ['eggplant'], maxCookMinutes: 30, difficulty: 'easyOnly' }))
    expect(beaSave.statusCode).toBe(200)

    const read = await app.inject({ method: 'GET', url: `/v1/households/${householdId}/member-preferences`, headers: ada.auth })
    expect(read.statusCode).toBe(200)
    const bea_ = read.json().members.find((row: { accountId: string }) => row.accountId === bea.accountId)
    expect(bea_).toMatchObject({ displayName: 'Bea', role: 'member', revision: 1, avoidedIngredients: ['eggplant'] })
    expect(read.json().merged).toMatchObject({
      avoidedIngredients: ['eggplant', 'mushroom'],
      maxCookMinutes: 30,
      difficulty: 'easyOnly',
    })

    const stranger = await signIn(app, 'f2-stranger', 'Can')
    const outside = await app.inject({ method: 'GET', url: `/v1/households/${householdId}/member-preferences`, headers: stranger.auth })
    expect(outside.statusCode).toBe(403)

    const exported = await app.inject({ method: 'GET', url: '/v1/account/export', headers: bea.auth })
    expect(exported.statusCode).toBe(200)
    expect(exported.json().householdPreferences).toEqual([expect.objectContaining({ avoidedIngredients: ['eggplant'], revision: 1 })])

    expect((await app.inject({ method: 'POST', url: `/v1/households/${householdId}/leave`, headers: bea.auth })).statusCode).toBe(200)
    const afterLeave = await app.inject({ method: 'GET', url: `/v1/households/${householdId}/member-preferences`, headers: ada.auth })
    expect(afterLeave.json().members).toHaveLength(1)
    expect(afterLeave.json().merged).toMatchObject({ avoidedIngredients: ['mushroom'], maxCookMinutes: 45 })
    await app.close()
  })

  it('merges with union dislikes and the most restrictive time and difficulty', () => {
    const row = (accountId: string, revision: number, overrides: Partial<MemberPreferenceView>): MemberPreferenceView => ({
      accountId,
      displayName: accountId,
      role: 'member',
      revision,
      updatedAt: null,
      avoidedIngredients: [],
      maxCookMinutes: 60,
      difficulty: 'openToHard',
      preferredCategories: [],
      preferredProteins: [],
      ...overrides,
    })
    const merged = mergeMemberPreferences([
      row('a', 2, { avoidedIngredients: ['onion', 'mushroom'], maxCookMinutes: 90, difficulty: 'openToMedium', preferredProteins: ['fish'] }),
      row('b', 1, { avoidedIngredients: ['mushroom', 'liver'], maxCookMinutes: 45, difficulty: 'openToHard', preferredProteins: ['chicken'] }),
      row('c', 0, { avoidedIngredients: ['ignored'], maxCookMinutes: 10, difficulty: 'easyOnly' }),
    ])
    expect(merged).toEqual({
      avoidedIngredients: ['liver', 'mushroom', 'onion'],
      maxCookMinutes: 45,
      difficulty: 'openToMedium',
      preferredCategories: [],
      preferredProteins: ['chicken', 'fish'],
      contributors: ['a', 'b'],
    })
  })
})
