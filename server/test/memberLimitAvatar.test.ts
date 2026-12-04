import { describe, expect, it } from 'vitest'
import type { FastifyInstance } from 'fastify'
import { buildApp } from '../src/app.js'
import { createRateLimiter } from '../src/rateLimit.js'
import { identityToken, memoryRepo, testConfig, testVerifier } from './helpers.js'

function jpegBytes(size = 64): Buffer {
  const bytes = Buffer.alloc(size, 0x11)
  bytes[0] = 0xff
  bytes[1] = 0xd8
  bytes[2] = 0xff
  return bytes
}

function pngBytes(): Buffer {
  const bytes = Buffer.alloc(40, 0x22)
  bytes[0] = 0x89
  bytes[1] = 0x50
  bytes[2] = 0x4e
  bytes[3] = 0x47
  return bytes
}

function session(rateLimitAccountMax = 1000) {
  const repo = memoryRepo()
  const app = buildApp({
    repo,
    config: testConfig({ rateLimitAccountMax }),
    verifier: testVerifier(),
  })
  return { repo, app }
}

async function signIn(app: FastifyInstance, subject: string, givenName: string) {
  const response = await app.inject({
    method: 'POST',
    url: '/v1/auth/apple',
    payload: {
      identityToken: identityToken({ subject, givenName, familyName: '' }),
      givenName,
    },
  })
  expect(response.statusCode).toBe(200)
  const body = response.json()
  return {
    accountId: body.account.id as string,
    auth: { authorization: `Bearer ${body.accessToken}` },
  }
}

async function createHousehold(app: FastifyInstance, auth: { authorization: string }) {
  const response = await app.inject({
    method: 'POST',
    url: '/v1/households',
    headers: auth,
    payload: { name: 'Ev' },
  })
  expect(response.statusCode).toBe(200)
  return response.json().household as {
    id: string
    memberLimit: number
    members: { accountId: string; avatarVersion: number }[]
  }
}

async function inviteAndJoin(
  app: FastifyInstance,
  owner: { authorization: string },
  householdId: string,
  guest: { authorization: string },
) {
  const invited = await app.inject({
    method: 'POST',
    url: `/v1/households/${householdId}/invites`,
    headers: owner,
  })
  expect(invited.statusCode).toBe(200)
  const code = invited.json().household.invites[0].code as string
  const joined = await app.inject({
    method: 'POST',
    url: `/v1/invites/${code}/accept`,
    headers: guest,
  })
  expect(joined.statusCode).toBe(200)
  return joined.json().household as { members: { accountId: string; avatarVersion: number }[]; memberLimit: number }
}

describe('household member limit', () => {
  it('starts at 2, lets only the owner raise it, and blocks invites past the cap', async () => {
    const { app } = session()
    const ada = await signIn(app, 'limit-ada', 'Ada')
    const bea = await signIn(app, 'limit-bea', 'Bea')
    const cem = await signIn(app, 'limit-cem', 'Cem')
    const deniz = await signIn(app, 'limit-deniz', 'Deniz')
    const household = await createHousehold(app, ada.auth)
    expect(household.memberLimit).toBe(2)
    expect(household.members[0]?.avatarVersion).toBe(0)

    const joined = await inviteAndJoin(app, ada.auth, household.id, bea.auth)
    expect(joined.members).toHaveLength(2)

    const full = await app.inject({
      method: 'POST',
      url: `/v1/households/${household.id}/invites`,
      headers: ada.auth,
    })
    expect(full.statusCode).toBe(409)
    expect(full.json().error).toBe('household_full')

    const memberRaises = await app.inject({
      method: 'PATCH',
      url: `/v1/households/${household.id}/member-limit`,
      headers: bea.auth,
      payload: { memberLimit: 4 },
    })
    expect(memberRaises.statusCode).toBe(403)
    expect(memberRaises.json().error).toBe('owner_only')

    const tooSmall = await app.inject({
      method: 'PATCH',
      url: `/v1/households/${household.id}/member-limit`,
      headers: ada.auth,
      payload: { memberLimit: 1 },
    })
    expect(tooSmall.statusCode).toBe(400)
    expect(tooSmall.json().error).toBe('invalid_request')

    const belowCount = await app.inject({
      method: 'PATCH',
      url: `/v1/households/${household.id}/member-limit`,
      headers: ada.auth,
      payload: { memberLimit: 1 },
    })
    expect(belowCount.statusCode).toBe(400)

    const raised = await app.inject({
      method: 'PATCH',
      url: `/v1/households/${household.id}/member-limit`,
      headers: ada.auth,
      payload: { memberLimit: 3 },
    })
    expect(raised.statusCode).toBe(200)
    expect(raised.json().household.memberLimit).toBe(3)

    const third = await inviteAndJoin(app, ada.auth, household.id, cem.auth)
    expect(third.members).toHaveLength(3)
    expect(third.memberLimit).toBe(3)

    const stillFull = await app.inject({
      method: 'POST',
      url: `/v1/households/${household.id}/invites`,
      headers: ada.auth,
    })
    expect(stillFull.statusCode).toBe(409)
    expect(stillFull.json().error).toBe('household_full')

    const tooLow = await app.inject({
      method: 'PATCH',
      url: `/v1/households/${household.id}/member-limit`,
      headers: ada.auth,
      payload: { memberLimit: 2 },
    })
    expect(tooLow.statusCode).toBe(409)
    expect(tooLow.json().error).toBe('limit_too_low')

    const current = await app.inject({ method: 'GET', url: '/v1/households/current', headers: deniz.auth })
    expect(current.statusCode).toBe(404)
    await app.close()
  })
})

describe('profile avatars', () => {
  it('lets a co-member download a photo and hides it from a stranger', async () => {
    const { app, repo } = session()
    const ada = await signIn(app, 'photo-ada', 'Ada')
    const bea = await signIn(app, 'photo-bea', 'Bea')
    const cem = await signIn(app, 'photo-cem', 'Cem')
    const household = await createHousehold(app, ada.auth)
    await inviteAndJoin(app, ada.auth, household.id, bea.auth)

    const strangerBefore = await app.inject({
      method: 'GET',
      url: `/v1/accounts/${ada.accountId}/avatar`,
      headers: cem.auth,
    })
    expect(strangerBefore.statusCode).toBe(404)

    const jpeg = jpegBytes()
    const uploaded = await app.inject({
      method: 'PUT',
      url: '/v1/me/avatar',
      headers: { ...ada.auth, 'content-type': 'image/jpeg' },
      payload: jpeg,
    })
    expect(uploaded.statusCode).toBe(200)
    expect(uploaded.json().avatarVersion).toBe(1)

    const replaced = await app.inject({
      method: 'PUT',
      url: '/v1/me/avatar',
      headers: { ...ada.auth, 'content-type': 'image/png' },
      payload: pngBytes(),
    })
    expect(replaced.statusCode).toBe(200)
    expect(replaced.json().avatarVersion).toBe(2)

    const bad = await app.inject({
      method: 'PUT',
      url: '/v1/me/avatar',
      headers: { ...ada.auth, 'content-type': 'image/jpeg' },
      payload: pngBytes(),
    })
    expect(bad.statusCode).toBe(400)
    expect(bad.json().error).toBe('invalid_request')

    const heic = await app.inject({
      method: 'PUT',
      url: '/v1/me/avatar',
      headers: { ...ada.auth, 'content-type': 'image/heic' },
      payload: jpeg,
    })
    expect(heic.statusCode).toBe(400)

    const self = await app.inject({
      method: 'GET',
      url: `/v1/accounts/${ada.accountId}/avatar`,
      headers: ada.auth,
    })
    expect(self.statusCode).toBe(200)
    expect(self.headers['content-type']).toContain('image/png')
    expect(self.headers['x-avatar-version']).toBe('2')
    expect(self.rawPayload.equals(pngBytes())).toBe(true)

    const partner = await app.inject({
      method: 'GET',
      url: `/v1/accounts/${ada.accountId}/avatar`,
      headers: bea.auth,
    })
    expect(partner.statusCode).toBe(200)
    expect(partner.rawPayload.equals(pngBytes())).toBe(true)

    const stranger = await app.inject({
      method: 'GET',
      url: `/v1/accounts/${ada.accountId}/avatar`,
      headers: cem.auth,
    })
    expect(stranger.statusCode).toBe(404)

    const home = await app.inject({ method: 'GET', url: '/v1/households/current', headers: bea.auth })
    const adaMember = home.json().household.members.find((member: { accountId: string }) => member.accountId === ada.accountId)
    expect(adaMember.avatarVersion).toBe(2)
    const beaMember = home.json().household.members.find((member: { accountId: string }) => member.accountId === bea.accountId)
    expect(beaMember.avatarVersion).toBe(0)

    const exported = await app.inject({ method: 'GET', url: '/v1/account/export', headers: ada.auth })
    expect(exported.json().avatar).toMatchObject({
      contentType: 'image/png',
      avatarVersion: 2,
      byteLength: pngBytes().length,
    })
    expect(exported.json().avatar.bytesBase64).toBe(pngBytes().toString('base64'))

    const removed = await app.inject({ method: 'DELETE', url: '/v1/me/avatar', headers: ada.auth })
    expect(removed.json()).toEqual({ avatarVersion: 0 })
    const afterDelete = await app.inject({
      method: 'GET',
      url: `/v1/accounts/${ada.accountId}/avatar`,
      headers: bea.auth,
    })
    expect(afterDelete.statusCode).toBe(404)

    const again = await app.inject({
      method: 'PUT',
      url: '/v1/me/avatar',
      headers: { ...ada.auth, 'content-type': 'image/jpeg' },
      payload: jpeg,
    })
    expect(again.json().avatarVersion).toBe(1)
    await app.inject({ method: 'DELETE', url: '/v1/account', headers: ada.auth })
    expect(await repo.getAvatar(ada.accountId)).toBeNull()
    await app.close()
  })

  it('rate-limits avatar uploads per account', async () => {
    const repo = memoryRepo()
    const app = buildApp({
      repo,
      config: testConfig(),
      verifier: testVerifier(),
      accountRateLimiter: createRateLimiter({ windowMs: 60_000, max: 1 }),
    })
    const ada = await signIn(app, 'photo-limit', 'Ada')
    const first = await app.inject({
      method: 'PUT',
      url: '/v1/me/avatar',
      headers: { ...ada.auth, 'content-type': 'image/jpeg' },
      payload: jpegBytes(),
    })
    expect(first.statusCode).toBe(200)
    const second = await app.inject({
      method: 'PUT',
      url: '/v1/me/avatar',
      headers: { ...ada.auth, 'content-type': 'image/jpeg' },
      payload: jpegBytes(),
    })
    expect(second.statusCode).toBe(429)
    expect(second.json().error).toBe('rate_limited')
    await app.close()
  })
})
