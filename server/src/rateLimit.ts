export interface RateLimiter {
  allow(key: string, now?: number): boolean
  /** Milliseconds until `key` may call again. Zero when it may call now. */
  retryAfterMs?(key: string, now?: number): number
}

export function createRateLimiter(options: { windowMs: number; max: number }): RateLimiter {
  const hits = new Map<string, number[]>()
  return {
    allow(key, now = Date.now()) {
      const start = now - options.windowMs
      const recent = (hits.get(key) ?? []).filter((time) => time > start)
      if (recent.length >= options.max) {
        hits.set(key, recent)
        return false
      }
      recent.push(now)
      hits.set(key, recent)
      return true
    },
    retryAfterMs(key, now = Date.now()) {
      const start = now - options.windowMs
      const recent = (hits.get(key) ?? []).filter((time) => time > start)
      if (recent.length < options.max) return 0
      const oldest = recent[recent.length - options.max] ?? now
      return Math.max(0, oldest + options.windowMs - now)
    },
  }
}

/** `Retry-After` in whole seconds, at least one. A limiter that cannot tell asks for a minute. */
export function retryAfterSeconds(limiter: RateLimiter, key: string, now = Date.now()): number {
  const wait = limiter.retryAfterMs ? limiter.retryAfterMs(key, now) : 60_000
  return Math.max(1, Math.ceil(wait / 1000))
}
