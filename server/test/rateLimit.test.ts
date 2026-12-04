import type { FastifyInstance } from 'fastify'
import { describe, expect, it } from 'vitest'
import { buildApp } from '../src/app.js'
import { loadConfig, parseTrustProxy } from '../src/config.js'
import { createRateLimiter, retryAfterSeconds } from '../src/rateLimit.js'
import { identityToken, memoryRepo, testConfig, testVerifier } from './helpers.js'

const homeWifi = { 'x-forwarded-for': '198.51.100.7' }

async function signIn(app: FastifyInstance, subject: string): Promise<Record<string, string>> {
  const response = await app.inject({
    method: 'POST',
    url: '/v1/auth/apple',
    headers: homeWifi,
    payload: { identityToken: identityToken({ subject, givenName: 'Ada' }), givenName: 'Ada' },
  })
  expect(response.statusCode).toBe(200)
  return { ...homeWifi, authorization: `Bearer ${response.json().accessToken}` }
}

function refresh(app: FastifyInstance, headers: Record<string, string> = {}, remoteAddress?: string) {
  return app.inject({
    method: 'POST',
    url: '/v1/auth/refresh',
    headers,
    payload: { refreshToken: 'mr1.not-a-real-token-but-long-enough' },
    ...(remoteAddress ? { remoteAddress } : {}),
  })
}

describe('rate limit', () => {
  it('stops auth calls after the configured maximum', async () => {
    const limiter = createRateLimiter({ windowMs: 60_000, max: 2 })
    const app = buildApp({
      repo: memoryRepo(),
      config: testConfig({ rateLimitMax: 2 }),
      verifier: testVerifier(),
      rateLimiter: limiter,
    })
    const first = await refresh(app)
    const second = await refresh(app)
    const third = await refresh(app)
    expect(first.statusCode).not.toBe(429)
    expect(second.statusCode).not.toBe(429)
    expect(third.statusCode).toBe(429)
    expect(third.json()).toEqual({ error: 'rate_limited' })
    const health = await app.inject({ method: 'GET', url: '/health' })
    expect(health.statusCode).toBe(200)
    await app.close()
  })

  it('keys signed-in writes by account, so two phones on one network do not share a bucket', async () => {
    const app = buildApp({ repo: memoryRepo(), config: testConfig({ rateLimitAccountMax: 2 }), verifier: testVerifier() })
    const berkay = await signIn(app, 'rate-berkay')
    const berra = await signIn(app, 'rate-berra')
    const created = await app.inject({ method: 'POST', url: '/v1/households', headers: berkay, payload: { name: 'Ev' } })
    expect(created.statusCode).toBe(200)
    const householdId = created.json().household.id as string
    const rename = () => app.inject({ method: 'PATCH', url: `/v1/households/${householdId}`, headers: berkay, payload: { name: 'Yuva' } })
    expect((await rename()).statusCode).toBe(200)
    const limited = await rename()
    expect(limited.statusCode).toBe(429)
    expect(limited.json()).toEqual({ error: 'rate_limited' })
    const retryAfter = Number(limited.headers['retry-after'])
    expect(retryAfter).toBeGreaterThanOrEqual(1)
    expect(retryAfter).toBeLessThanOrEqual(60)

    const other = await app.inject({ method: 'POST', url: '/v1/households', headers: berra, payload: { name: 'Berra evi' } })
    expect(other.statusCode).toBe(200)
    const sameAccountOtherScope = await app.inject({ method: 'PUT', url: '/v1/notifications/preferences', headers: berkay, payload: {} })
    expect(sameAccountOtherScope.statusCode).not.toBe(429)
    await app.close()
  })

  it('does not spend an account bucket on requests without a session', async () => {
    const app = buildApp({ repo: memoryRepo(), config: testConfig({ rateLimitAccountMax: 1 }), verifier: testVerifier() })
    for (let index = 0; index < 3; index += 1) {
      const anonymous = await app.inject({ method: 'POST', url: '/v1/households', headers: homeWifi, payload: { name: 'Ev' } })
      expect(anonymous.statusCode).toBe(401)
    }
    const auth = await signIn(app, 'rate-fresh')
    const created = await app.inject({ method: 'POST', url: '/v1/households', headers: auth, payload: { name: 'Ev' } })
    expect(created.statusCode).toBe(200)
    await app.close()
  })

  it('reads the client address that cloudflared forwards from loopback', async () => {
    const app = buildApp({ repo: memoryRepo(), config: testConfig({ rateLimitMax: 1 }), verifier: testVerifier() })
    expect((await refresh(app, { 'x-forwarded-for': '198.51.100.1' })).statusCode).not.toBe(429)
    expect((await refresh(app, { 'x-forwarded-for': '198.51.100.2' })).statusCode).not.toBe(429)
    const again = await refresh(app, { 'x-forwarded-for': '198.51.100.1' })
    expect(again.statusCode).toBe(429)
    expect(again.headers['retry-after']).toBeDefined()
    await app.close()
  })

  it('ignores X-Forwarded-For from a peer that is not a trusted proxy', async () => {
    const app = buildApp({ repo: memoryRepo(), config: testConfig({ rateLimitMax: 1 }), verifier: testVerifier() })
    expect((await refresh(app, { 'x-forwarded-for': '198.51.100.1' }, '203.0.113.9')).statusCode).not.toBe(429)
    expect((await refresh(app, { 'x-forwarded-for': '198.51.100.2' }, '203.0.113.9')).statusCode).toBe(429)
    await app.close()
  })

  it('trusts nobody when TRUST_PROXY is false', async () => {
    const app = buildApp({ repo: memoryRepo(), config: testConfig({ rateLimitMax: 1, trustProxy: false }), verifier: testVerifier() })
    expect((await refresh(app, { 'x-forwarded-for': '198.51.100.1' })).statusCode).not.toBe(429)
    expect((await refresh(app, { 'x-forwarded-for': '198.51.100.2' })).statusCode).toBe(429)
    await app.close()
  })

  it('reports how long until the oldest hit leaves the window', () => {
    const limiter = createRateLimiter({ windowMs: 60_000, max: 2 })
    expect(limiter.allow('k', 1_000)).toBe(true)
    expect(limiter.allow('k', 21_000)).toBe(true)
    expect(limiter.allow('k', 30_000)).toBe(false)
    expect(limiter.retryAfterMs?.('k', 30_000)).toBe(31_000)
    expect(retryAfterSeconds(limiter, 'k', 30_000)).toBe(31)
    expect(limiter.retryAfterMs?.('k', 61_001)).toBe(0)
    expect(retryAfterSeconds({ allow: () => false }, 'k')).toBe(60)
  })

  it('loads proxy trust and the account limit from the environment', () => {
    expect(loadConfig({}).trustProxy).toBe('loopback')
    expect(loadConfig({}).rateLimitAccountMax).toBe(120)
    expect(loadConfig({ RATE_LIMIT_ACCOUNT_MAX: '200' }).rateLimitAccountMax).toBe(200)
    expect(parseTrustProxy('false')).toBe(false)
    expect(parseTrustProxy(' 10.0.0.0/8, 127.0.0.1 ')).toBe('10.0.0.0/8, 127.0.0.1')
    expect(parseTrustProxy('true')).toBe(true)
    expect(() => parseTrustProxy('2')).toThrow(/hop count/)
  })
})
