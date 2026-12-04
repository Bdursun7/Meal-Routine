import { randomBytes } from 'node:crypto'
import { afterAll, beforeAll, describe, expect, it } from 'vitest'
import { Pool } from 'pg'
import type { FastifyInstance } from 'fastify'
import { buildApp } from '../src/app.js'
import { migrate } from '../src/migrate.js'
import { createPgRepository } from '../src/pgRepository.js'
import { identityToken, testConfig, testVerifier } from './helpers.js'

const databaseUrl = process.env.DATABASE_URL

describe.skipIf(!databaseUrl)('postgres integration', () => {
  const schema = `mr_it_${randomBytes(4).toString('hex')}`
  let admin: Pool
  let pool: Pool

  beforeAll(async () => {
    admin = new Pool({ connectionString: databaseUrl })
    await admin.query(`CREATE SCHEMA ${schema}`)
    pool = new Pool({
      connectionString: databaseUrl,
      options: `-c search_path=${schema}`,
    })
    await migrate(pool)
  })

  afterAll(async () => {
    await pool?.end()
    if (admin) {
      await admin.query(`DROP SCHEMA IF EXISTS ${schema} CASCADE`)
      await admin.end()
    }
  })

  it('signs in, refuses a duplicate Google account, and hides another household', async () => {
    const repo = createPgRepository(pool)
    const app = buildApp({ repo, config: testConfig(), verifier: testVerifier() })
    const apple = await app.inject({
      method: 'POST',
      url: '/v1/auth/apple',
      payload: {
        identityToken: identityToken({
          subject: 'pg-apple',
          email: 'pg@example.com',
          emailVerified: true,
          givenName: 'Ada',
        }),
        givenName: 'Ada',
      },
    })
    expect(apple.statusCode).toBe(200)
    const google = await app.inject({
      method: 'POST',
      url: '/v1/auth/google',
      payload: {
        identityToken: identityToken({
          subject: 'pg-google',
          email: 'pg@example.com',
          emailVerified: true,
        }),
      },
    })
    expect(google.statusCode).toBe(409)
    expect(google.json().error).toBe('link_required')

    const ownerId = apple.json().account.id as string
    const householdId = '22222222-2222-4222-8222-222222222222'
    await pool.query(
      `INSERT INTO households (id, name, owner_account_id) VALUES ($1, 'Ev', $2)`,
      [householdId, ownerId],
    )
    await pool.query(
      `INSERT INTO household_members (id, household_id, account_id, role, display_name)
       VALUES ($1, $2, $3, 'owner', 'Ada')`,
      ['33333333-3333-4333-8333-333333333333', householdId, ownerId],
    )
    const stranger = await app.inject({
      method: 'POST',
      url: '/v1/auth/apple',
      payload: {
        identityToken: identityToken({ subject: 'pg-stranger', givenName: 'Bea' }),
        givenName: 'Bea',
      },
    })
    const denied = await app.inject({
      method: 'GET',
      url: `/v1/households/${householdId}`,
      headers: { authorization: `Bearer ${stranger.json().accessToken}` },
    })
    expect([403, 404]).toContain(denied.statusCode)
    const allowed = await app.inject({
      method: 'GET',
      url: `/v1/households/${householdId}`,
      headers: { authorization: `Bearer ${apple.json().accessToken}` },
    })
    expect(allowed.statusCode).toBe(200)

    await pool.query(
      `INSERT INTO household_members (id, household_id, account_id, role, display_name)
       VALUES ($1, $2, $3, 'member', 'Bea')`,
      ['44444444-4444-4444-8444-444444444444', householdId, stranger.json().account.id],
    )
    const third = await app.inject({
      method: 'POST',
      url: '/v1/auth/apple',
      payload: {
        identityToken: identityToken({ subject: 'pg-third', givenName: 'Cem' }),
        givenName: 'Cem',
      },
    })
    await expect(
      pool.query(
        `INSERT INTO household_members (id, household_id, account_id, role, display_name)
         VALUES ($1, $2, $3, 'member', 'Cem')`,
        ['55555555-5555-4555-8555-555555555555', householdId, third.json().account.id],
      ),
    ).rejects.toMatchObject({ code: '23514' })
    await app.close()
  })

  it('runs dev signup through household plan, veto, grocery, changes, and account delete', async () => {
    const app = buildApp({
      repo: createPgRepository(pool),
      config: testConfig(),
      verifier: testVerifier(),
      readiness: async () => {
        await pool.query('SELECT 1')
        return true
      },
    })
    const ready = await app.inject({ method: 'GET', url: '/ready' })
    expect(ready.statusCode).toBe(200)

    const ada = await devSignIn(app, 'qa-ada', 'Ada')
    const bea = await devSignIn(app, 'qa-bea', 'Bea')
    const created = await app.inject({
      method: 'POST',
      url: '/v1/households',
      headers: ada.auth,
      payload: { name: 'Ev' },
    })
    expect(created.statusCode).toBe(200)
    const householdId = created.json().household.id as string

    const invited = await app.inject({
      method: 'POST',
      url: `/v1/households/${householdId}/invites`,
      headers: ada.auth,
    })
    expect(invited.statusCode).toBe(200)
    const code = invited.json().household.invites[0].code as string
    const joined = await app.inject({
      method: 'POST',
      url: `/v1/invites/${code}/accept`,
      headers: bea.auth,
    })
    expect(joined.statusCode).toBe(200)
    expect(joined.json().household.role).toBe('member')

    const planId = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa'
    const mealId = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb'
    const groceryId = 'cccccccc-cccc-4ccc-8ccc-cccccccccccc'
    const plan = await mutate(app, householdId, ada.auth, 'qa-plan-0001', {
      entityType: 'plan',
      entityId: planId,
      operationType: 'upsert',
      baseRevision: 0,
      payload: {
        weekStart: '2030-06-02',
        status: 'draft',
        isFinalized: false,
        meals: [{ id: mealId, dayOffset: 0, recipeSlug: 'corba', title: 'Çorba' }],
      },
    })
    expect(plan.statusCode).toBe(200)

    const veto = await mutate(app, householdId, bea.auth, 'qa-veto-0001', {
      entityType: 'reaction',
      entityId: mealId,
      operationType: 'set',
      baseRevision: 0,
      payload: { reaction: 'veto', mealRevision: 1 },
    })
    expect(veto.statusCode).toBe(200)
    expect(veto.json().entity.status).toBe('vetoed')

    const added = await mutate(app, householdId, ada.auth, 'qa-grocery-add', {
      entityType: 'grocery',
      entityId: groceryId,
      operationType: 'add',
      baseRevision: 0,
      payload: { itemKey: 'sut|l', quantity: 2 },
    })
    expect(added.statusCode).toBe(200)
    expect(added.json().revision).toBe(1)

    const checked = await mutate(app, householdId, bea.auth, 'qa-grocery-chk', {
      entityType: 'grocery',
      entityId: groceryId,
      operationType: 'check',
      baseRevision: 1,
      payload: { isChecked: true },
    })
    expect(checked.statusCode).toBe(200)
    expect(checked.json().entity.isChecked).toBe(true)

    const delta = await app.inject({
      method: 'GET',
      url: `/v1/households/${householdId}/changes?cursor=0`,
      headers: ada.auth,
    })
    expect(delta.statusCode).toBe(200)
    const types = delta.json().changes.map((change: { entityType: string }) => change.entityType)
    expect(types).toEqual(expect.arrayContaining(['plan', 'meal', 'grocery']))

    const removed = await app.inject({ method: 'DELETE', url: '/v1/account', headers: ada.auth })
    expect(removed.statusCode).toBe(200)
    expect(removed.json()).toEqual({ deleted: true, household: 'left' })

    const board = await app.inject({
      method: 'GET',
      url: `/v1/households/${householdId}/board`,
      headers: bea.auth,
    })
    expect(board.statusCode).toBe(200)
    expect(board.json().grocery).toEqual([
      expect.objectContaining({ itemKey: 'sut|l', isChecked: true }),
    ])

    const refresh = await app.inject({
      method: 'POST',
      url: '/v1/auth/refresh',
      payload: { refreshToken: ada.refresh },
    })
    expect(refresh.statusCode).toBe(401)
    const exported = await app.inject({
      method: 'GET',
      url: '/v1/account/export',
      headers: ada.auth,
    })
    expect(exported.statusCode).toBe(401)

    const last = await app.inject({ method: 'DELETE', url: '/v1/account', headers: bea.auth })
    expect(last.statusCode).toBe(200)
    expect(last.json()).toEqual({ deleted: true, household: 'deleted' })
    const stored = await pool.query<{ deleted_at: Date | null }>(
      'SELECT deleted_at FROM households WHERE id = $1',
      [householdId],
    )
    expect(stored.rows[0]?.deleted_at).toBeTruthy()
    await app.close()
  })

  it('keeps one plan per week and stores member preferences with a revision check', async () => {
    const app = buildApp({ repo: createPgRepository(pool), config: testConfig(), verifier: testVerifier() })
    const ada = await devSignIn(app, 'f2-pg-ada', 'Ada')
    const bea = await devSignIn(app, 'f2-pg-bea', 'Bea')
    const created = await app.inject({ method: 'POST', url: '/v1/households', headers: ada.auth, payload: { name: 'Ev' } })
    const householdId = created.json().household.id as string
    const invited = await app.inject({ method: 'POST', url: `/v1/households/${householdId}/invites`, headers: ada.auth })
    const code = invited.json().household.invites[0].code as string
    expect((await app.inject({ method: 'POST', url: `/v1/invites/${code}/accept`, headers: bea.auth })).statusCode).toBe(200)

    const plan = (entityId: string, key: string, auth: { authorization: string }, extra: Record<string, unknown> = {}) => mutate(app, householdId, auth, key, {
      entityType: 'plan',
      entityId,
      operationType: 'upsert',
      baseRevision: 0,
      payload: {
        weekStart: '2030-06-09',
        status: 'draft',
        isFinalized: false,
        meals: [{ id: entityId.replace('aaaaaaaa', 'bbbbbbbb'), dayOffset: 0, recipeSlug: 'corba', title: 'Çorba' }],
        ...extra,
      },
    })
    expect((await plan('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaf01', 'f2-pg-member', bea.auth)).statusCode).toBe(403)
    expect((await plan('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaf01', 'f2-pg-owner', ada.auth)).statusCode).toBe(200)
    const second = await plan('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaf02', 'f2-pg-second', ada.auth)
    expect(second.statusCode).toBe(409)
    expect(second.json()).toMatchObject({ reason: 'plan_exists', entityId: 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaf01' })
    const replaced = await plan('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaf02', 'f2-pg-replace', ada.auth, { replace: true, expectedRevision: 1 })
    expect(replaced.statusCode).toBe(200)
    expect(replaced.json().entityId).toBe('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaf01')

    const put = (auth: { authorization: string }, accountId: string, baseRevision: number, avoided: string[]) => app.inject({
      method: 'PUT',
      url: `/v1/households/${householdId}/member-preferences/${accountId}`,
      headers: auth,
      payload: { baseRevision, avoidedIngredients: avoided, maxCookMinutes: 40, difficulty: 'easyOnly' },
    })
    expect((await put(bea.auth, bea.accountId, 0, ['liver'])).json().revision).toBe(1)
    expect((await put(bea.auth, bea.accountId, 0, ['liver'])).statusCode).toBe(409)
    expect((await put(bea.auth, bea.accountId, 1, ['liver', 'okra'])).json().revision).toBe(2)
    expect((await put(ada.auth, bea.accountId, 2, [])).statusCode).toBe(403)
    const read = await app.inject({ method: 'GET', url: `/v1/households/${householdId}/member-preferences`, headers: ada.auth })
    expect(read.json().merged).toMatchObject({ avoidedIngredients: ['liver', 'okra'], maxCookMinutes: 40, difficulty: 'easyOnly' })

    expect((await app.inject({ method: 'DELETE', url: '/v1/account', headers: bea.auth })).statusCode).toBe(200)
    const left = await pool.query('SELECT 1 FROM household_member_preferences WHERE account_id = $1', [bea.accountId])
    expect(left.rowCount).toBe(0)
    await app.close()
  })

  it('follows the household member_limit in the trigger and keeps avatars to co-members', async () => {
    const app = buildApp({ repo: createPgRepository(pool), config: testConfig(), verifier: testVerifier() })
    const ada = await devSignIn(app, 'f5-ada', 'Ada')
    const bea = await devSignIn(app, 'f5-bea', 'Bea')
    const cem = await devSignIn(app, 'f5-cem', 'Cem')
    const stranger = await devSignIn(app, 'f5-stranger', 'Deniz')
    const created = await app.inject({
      method: 'POST',
      url: '/v1/households',
      headers: ada.auth,
      payload: { name: 'Ev' },
    })
    expect(created.json().household.memberLimit).toBe(2)
    const householdId = created.json().household.id as string
    const invited = await app.inject({ method: 'POST', url: `/v1/households/${householdId}/invites`, headers: ada.auth })
    const code = invited.json().household.invites[0].code as string
    expect((await app.inject({ method: 'POST', url: `/v1/invites/${code}/accept`, headers: bea.auth })).statusCode).toBe(200)

    const memberRaises = await app.inject({
      method: 'PATCH',
      url: `/v1/households/${householdId}/member-limit`,
      headers: bea.auth,
      payload: { memberLimit: 3 },
    })
    expect(memberRaises.statusCode).toBe(403)
    expect(memberRaises.json().error).toBe('owner_only')

    const raised = await app.inject({
      method: 'PATCH',
      url: `/v1/households/${householdId}/member-limit`,
      headers: ada.auth,
      payload: { memberLimit: 3 },
    })
    expect(raised.statusCode).toBe(200)
    const again = await app.inject({ method: 'POST', url: `/v1/households/${householdId}/invites`, headers: ada.auth })
    const second = again.json().household.invites[0].code as string
    expect((await app.inject({ method: 'POST', url: `/v1/invites/${second}/accept`, headers: cem.auth })).statusCode).toBe(200)

    const tooLow = await app.inject({
      method: 'PATCH',
      url: `/v1/households/${householdId}/member-limit`,
      headers: ada.auth,
      payload: { memberLimit: 2 },
    })
    expect(tooLow.statusCode).toBe(409)
    expect(tooLow.json().error).toBe('limit_too_low')

    await expect(
      pool.query(
        `INSERT INTO household_members (id, household_id, account_id, role, display_name)
         VALUES ($1, $2, $3, 'member', 'Deniz')`,
        ['66666666-6666-4666-8666-666666666666', householdId, stranger.accountId],
      ),
    ).rejects.toMatchObject({ code: '23514' })

    const jpeg = Buffer.alloc(48, 0x11)
    jpeg[0] = 0xff
    jpeg[1] = 0xd8
    jpeg[2] = 0xff
    const uploaded = await app.inject({
      method: 'PUT',
      url: '/v1/me/avatar',
      headers: { ...ada.auth, 'content-type': 'image/jpeg' },
      payload: jpeg,
    })
    expect(uploaded.json().avatarVersion).toBe(1)
    const seen = await app.inject({
      method: 'GET',
      url: `/v1/accounts/${ada.accountId}/avatar`,
      headers: bea.auth,
    })
    expect(seen.statusCode).toBe(200)
    expect(seen.rawPayload.equals(jpeg)).toBe(true)
    const hidden = await app.inject({
      method: 'GET',
      url: `/v1/accounts/${ada.accountId}/avatar`,
      headers: stranger.auth,
    })
    expect(hidden.statusCode).toBe(404)
    const stored = await pool.query<{ avatar_version: number }>('SELECT avatar_version FROM user_avatars WHERE account_id = $1', [ada.accountId])
    expect(stored.rows[0]?.avatar_version).toBe(1)
    await app.close()
  })
})

async function devSignIn(app: FastifyInstance, subject: string, displayName: string) {
  const response = await app.inject({
    method: 'POST',
    url: '/v1/auth/dev',
    payload: { subject, displayName },
  })
  expect(response.statusCode).toBe(200)
  const body = response.json()
  return {
    accountId: body.account.id as string,
    refresh: body.refreshToken as string,
    auth: { authorization: `Bearer ${body.accessToken}` },
  }
}

function mutate(
  app: FastifyInstance,
  householdId: string,
  auth: { authorization: string },
  key: string,
  payload: {
    entityType: string
    entityId: string
    operationType: string
    baseRevision: number
    payload: Record<string, unknown>
  },
) {
  return app.inject({
    method: 'POST',
    url: `/v1/households/${householdId}/mutations`,
    headers: { ...auth, 'idempotency-key': key },
    payload,
  })
}
