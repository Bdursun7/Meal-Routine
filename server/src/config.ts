import { parseSentryDsn } from './observability.js'

export interface AppConfig {
  nodeEnv: string
  databaseUrl: string
  jwtSecret: string
  googleClientId: string
  appleBundleId: string
  accessTtlSeconds: number
  refreshTtlSeconds: number
  port: number
  /** Unauthenticated auth calls per client IP in one window. Also the cap for account-sensitive auth writes. */
  rateLimitMax: number
  /** Signed-in writes per account and scope in one window. Two phones on one Wi-Fi do not share it. */
  rateLimitAccountMax: number
  rateLimitWindowMs: number
  /**
   * Proxies whose X-Forwarded-For is believed, as Fastify `trustProxy`. Defaults to loopback, where
   * cloudflared connects from. `false` trusts nobody. Never `true` on a host that is reachable directly.
   */
  trustProxy: boolean | string
  apiVersion: string
  /** Exact browser origin allowed to call the API. Empty disables CORS. */
  corsOrigin: string
  /** Empty disables the Sentry hook. */
  sentryDsn: string
  /** Bearer token that allows /metrics from a non-localhost address. Empty keeps /metrics on localhost. */
  metricsToken: string
}

function numberOr(raw: string | undefined, fallback: number): number {
  if (raw === undefined || raw.trim() === '') return fallback
  const value = Number(raw)
  return Number.isFinite(value) ? value : fallback
}

export const defaultTrustProxy = 'loopback'

/** A hop count is refused: Fastify 5 treats it as trust-nobody because the peer cannot be checked. */
export function parseTrustProxy(raw: string | undefined): boolean | string {
  const value = raw?.trim() ?? ''
  if (value === '') return defaultTrustProxy
  const lower = value.toLowerCase()
  if (lower === 'false' || lower === 'off' || lower === 'none') return false
  if (lower === 'true') return true
  if (/^\d+$/.test(value)) {
    throw new Error('TRUST_PROXY must be an IP, a CIDR list, loopback, true or false. A hop count is not supported.')
  }
  return value
}

export function loadConfig(env: NodeJS.ProcessEnv = process.env): AppConfig {
  return {
    nodeEnv: env.NODE_ENV?.trim() || 'development',
    databaseUrl: env.DATABASE_URL?.trim() ?? '',
    jwtSecret: env.JWT_SECRET?.trim() ?? '',
    googleClientId: env.GOOGLE_CLIENT_ID_IOS?.trim() ?? '',
    appleBundleId: env.APPLE_BUNDLE_ID?.trim() || 'com.mealroutine.app',
    accessTtlSeconds: numberOr(env.ACCESS_TTL_SECONDS, 900),
    refreshTtlSeconds: numberOr(env.REFRESH_TTL_SECONDS, 60 * 60 * 24 * 30),
    port: numberOr(env.PORT, 8080),
    rateLimitMax: numberOr(env.RATE_LIMIT_AUTH_MAX, 30),
    rateLimitAccountMax: numberOr(env.RATE_LIMIT_ACCOUNT_MAX, 120),
    rateLimitWindowMs: numberOr(env.RATE_LIMIT_WINDOW_MS, 60_000),
    trustProxy: parseTrustProxy(env.TRUST_PROXY),
    apiVersion: 'v1',
    corsOrigin: env.CORS_ORIGIN?.trim() ?? '',
    sentryDsn: env.SENTRY_DSN?.trim() ?? '',
    metricsToken: env.METRICS_TOKEN?.trim() ?? '',
  }
}

export function assertRuntimeConfig(config: AppConfig): void {
  if (!config.databaseUrl) {
    throw new Error('DATABASE_URL is required. See server/db/README.md.')
  }
  if (config.jwtSecret.length < 32) {
    throw new Error('JWT_SECRET must be at least 32 characters.')
  }
  if (config.corsOrigin === '*') {
    throw new Error('CORS_ORIGIN must be an exact origin. A wildcard is not allowed.')
  }
  if (config.sentryDsn && !parseSentryDsn(config.sentryDsn)) {
    throw new Error('SENTRY_DSN must be a valid DSN. Leave it empty to disable error reporting.')
  }
  if (config.nodeEnv === 'production' && (!config.appleBundleId || config.appleBundleId === 'com.mealroutine.app')) {
    throw new Error('APPLE_BUNDLE_ID must be the shipping bundle id when NODE_ENV=production.')
  }
}
