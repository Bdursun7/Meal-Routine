import type { BoardStore } from './boardTypes.js'
import { AppError } from './errors.js'
import type { HouseholdStore } from './householdTypes.js'
import { createMemoryBoard } from './memoryBoard.js'
import { createHouseholdMemory } from './memoryHousehold.js'
import { createMemoryPantry } from './memoryPantry.js'
import { createMemoryMemberPreferences, type MemberPreferenceStore } from './memberPreferences.js'
import type { PantryStore } from './pantryTypes.js'

export type ProviderName = 'apple' | 'google' | 'dev'
export type MemberRole = 'owner' | 'member'

export interface AccountRow {
  id: string
  displayName: string
  givenName: string
  familyName: string
  createdAt: Date
  deletedAt?: Date | null
}

export interface IdentityRow {
  id: string
  accountId: string
  provider: ProviderName
  subject: string
  email: string | null
  emailVerified: boolean
  isPrivateRelay: boolean
}

export interface SessionRow {
  id: string
  accountId: string
  familyId: string
  refreshTokenHash: string
  expiresAt: Date
  revokedAt: Date | null
  replacedBy: string | null
}

export type RotateResult =
  | { status: 'ok'; accountId: string }
  | { status: 'missing' | 'revoked' | 'expired' }

export interface SessionDraft {
  accountId: string
  familyId: string
}

export interface AuthRepository {
  countAccounts(): Promise<number>
  findIdentity(provider: string, subject: string): Promise<IdentityRow | null>
  findVerifiedEmailMatches(email: string): Promise<IdentityRow[]>
  listIdentities(accountId: string): Promise<IdentityRow[]>
  getAccount(id: string): Promise<AccountRow | null>
  insertAccountAndIdentity(account: AccountRow, identity: IdentityRow): Promise<void>
  updateNamesIfEmpty(
    accountId: string,
    names: { givenName: string; familyName: string; displayName: string },
  ): Promise<AccountRow>
  updateNames(
    accountId: string,
    names: { givenName: string; familyName: string; displayName: string },
  ): Promise<AccountRow>
  insertIdentity(identity: IdentityRow): Promise<void>
  deleteIdentity(accountId: string, provider: string): Promise<boolean>
  insertSession(session: SessionRow): Promise<void>
  rotateSession(oldHash: string, now: Date, build: (current: SessionDraft) => SessionRow): Promise<RotateResult>
  revokeFamilyByHash(hash: string, now: Date): Promise<void>
  membership(householdId: string, accountId: string): Promise<MemberRole | null>
  /** Revokes every session, drops identities, and anonymizes the account row. */
  closeAccount(accountId: string, householdOutcome: 'none' | 'left' | 'deleted', now: Date): Promise<void>
}

export interface MemoryRepository extends AuthRepository, HouseholdStore, BoardStore, PantryStore, MemberPreferenceStore {
  seedMember(householdId: string, accountId: string, role: MemberRole): void
  deletionAudits(): { accountId: string; householdOutcome: 'none' | 'left' | 'deleted' }[]
}

function sameEmail(left: string | null, right: string): boolean {
  return (left ?? '').trim().toLowerCase() === right.trim().toLowerCase()
}

export function createMemoryRepository(): MemoryRepository {
  const accounts = new Map<string, AccountRow>()
  const identities: IdentityRow[] = []
  const sessions = new Map<string, SessionRow>()
  const members = new Map<string, Map<string, MemberRole>>()
  const deletions: { accountId: string; householdOutcome: 'none' | 'left' | 'deleted' }[] = []
  const household = createHouseholdMemory(accounts, (householdId, accountId, role) => {
    const rows = members.get(householdId) ?? new Map<string, MemberRole>()
    if (role) rows.set(accountId, role)
    else rows.delete(accountId)
    members.set(householdId, rows)
  })
  const board = createMemoryBoard()
  const memberPreferences = createMemoryMemberPreferences()
  const pantry = createMemoryPantry(members, (accountId) => [...members.entries()].filter(([, rows]) => rows.has(accountId)).map(([id]) => id))

  function requireAccount(id: string): AccountRow {
    const account = accounts.get(id)
    if (!account) throw new AppError('not_found', 404)
    return account
  }

  return {
    async countAccounts() {
      return accounts.size
    },
    async findIdentity(provider, subject) {
      return identities.find((row) => row.provider === provider && row.subject === subject) ?? null
    },
    async findVerifiedEmailMatches(email) {
      return identities.filter(
        (row) => row.emailVerified && !row.isPrivateRelay && sameEmail(row.email, email),
      )
    },
    async listIdentities(accountId) {
      return identities.filter((row) => row.accountId === accountId)
    },
    async getAccount(id) {
      const account = accounts.get(id)
      if (!account || account.deletedAt) return null
      return account
    },
    async insertAccountAndIdentity(account, identity) {
      if (identities.some((row) => row.provider === identity.provider && row.subject === identity.subject)) {
        throw new AppError('identity_in_use', 409)
      }
      accounts.set(account.id, { ...account })
      identities.push({ ...identity })
    },
    async updateNamesIfEmpty(accountId, names) {
      const account = requireAccount(accountId)
      if (!account.givenName && !account.familyName && (names.givenName || names.familyName)) {
        account.givenName = names.givenName
        account.familyName = names.familyName
        account.displayName = names.displayName
      }
      return { ...account }
    },
    async updateNames(accountId, names) {
      const account = requireAccount(accountId)
      account.givenName = names.givenName
      account.familyName = names.familyName
      account.displayName = names.displayName
      return { ...account }
    },
    async insertIdentity(identity) {
      if (identities.some((row) => row.provider === identity.provider && row.subject === identity.subject)) {
        throw new AppError('identity_in_use', 409)
      }
      identities.push({ ...identity })
    },
    async deleteIdentity(accountId, provider) {
      const index = identities.findIndex((row) => row.accountId === accountId && row.provider === provider)
      if (index < 0) return false
      identities.splice(index, 1)
      return true
    },
    async insertSession(session) {
      sessions.set(session.id, { ...session })
    },
    async rotateSession(oldHash, now, build) {
      const current = [...sessions.values()].find((row) => row.refreshTokenHash === oldHash)
      if (!current) return { status: 'missing' }
      if (current.revokedAt) {
        for (const row of sessions.values()) {
          if (row.familyId === current.familyId && !row.revokedAt) row.revokedAt = now
        }
        return { status: 'revoked' }
      }
      if (current.expiresAt.getTime() <= now.getTime()) {
        current.revokedAt = now
        return { status: 'expired' }
      }
      const next = build({ accountId: current.accountId, familyId: current.familyId })
      sessions.set(next.id, { ...next })
      current.revokedAt = now
      current.replacedBy = next.id
      return { status: 'ok', accountId: current.accountId }
    },
    async revokeFamilyByHash(hash, now) {
      const current = [...sessions.values()].find((row) => row.refreshTokenHash === hash)
      if (!current) return
      for (const row of sessions.values()) {
        if (row.familyId === current.familyId && !row.revokedAt) row.revokedAt = now
      }
    },
    async membership(householdId, accountId) {
      return members.get(householdId)?.get(accountId) ?? null
    },
    async closeAccount(accountId, householdOutcome, now) {
      for (const row of sessions.values()) {
        if (row.accountId === accountId && !row.revokedAt) row.revokedAt = now
      }
      for (let index = identities.length - 1; index >= 0; index -= 1) {
        if (identities[index]?.accountId === accountId) identities.splice(index, 1)
      }
      const account = accounts.get(accountId)
      if (account) {
        account.displayName = ''
        account.givenName = ''
        account.familyName = ''
        account.deletedAt = now
      }
      await household.deleteAvatar(accountId)
      deletions.push({ accountId, householdOutcome })
    },
    deletionAudits() {
      return deletions.map((row) => ({ ...row }))
    },
    seedMember(householdId, accountId, role) {
      const rows = members.get(householdId) ?? new Map<string, MemberRole>()
      rows.set(accountId, role)
      members.set(householdId, rows)
    },
    transaction: household.transaction,
    preferenceRetained: household.preferenceRetained,
    setMemberDisplayName: household.setMemberDisplayName,
    getAvatar: household.getAvatar,
    saveAvatar: household.saveAvatar,
    deleteAvatar: household.deleteAvatar,
    boardTransaction: board.boardTransaction,
    ...pantry,
    ...memberPreferences,
  }
}
