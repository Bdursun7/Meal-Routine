import type { Pool } from 'pg'
import type { Difficulty, MemberPreferenceRow, MemberPreferenceStore } from './memberPreferences.js'

type MemberPreferenceDbRow = {
  household_id: string
  account_id: string
  avoided_ingredients: string[]
  max_cook_minutes: number
  difficulty: Difficulty
  preferred_categories: string[]
  preferred_proteins: string[]
  revision: number
  updated_at: Date | string
}

const COLUMNS = `household_id, account_id, avoided_ingredients, max_cook_minutes, difficulty,
  preferred_categories, preferred_proteins, revision, updated_at`

function mapRow(row: MemberPreferenceDbRow): MemberPreferenceRow {
  return {
    householdId: row.household_id,
    accountId: row.account_id,
    avoidedIngredients: row.avoided_ingredients ?? [],
    maxCookMinutes: row.max_cook_minutes,
    difficulty: row.difficulty,
    preferredCategories: row.preferred_categories ?? [],
    preferredProteins: row.preferred_proteins ?? [],
    revision: row.revision,
    updatedAt: row.updated_at instanceof Date ? row.updated_at : new Date(row.updated_at),
  }
}

export function createPgMemberPreferences(pool: Pool): MemberPreferenceStore {
  return {
    async listMemberPreferences(householdId) {
      const result = await pool.query<MemberPreferenceDbRow>(
        `SELECT ${COLUMNS} FROM household_member_preferences WHERE household_id = $1`,
        [householdId],
      )
      return result.rows.map(mapRow)
    },
    async saveMemberPreference(householdId, accountId, fields, expectedRevision, now) {
      const values = [
        householdId,
        accountId,
        fields.avoidedIngredients,
        fields.maxCookMinutes,
        fields.difficulty,
        fields.preferredCategories,
        fields.preferredProteins,
        now,
      ]
      const result = expectedRevision === 0
        ? await pool.query<MemberPreferenceDbRow>(
          `INSERT INTO household_member_preferences (
             household_id, account_id, avoided_ingredients, max_cook_minutes, difficulty,
             preferred_categories, preferred_proteins, revision, updated_at
           ) VALUES ($1, $2, $3, $4, $5, $6, $7, 1, $8)
           ON CONFLICT (household_id, account_id) DO NOTHING
           RETURNING ${COLUMNS}`,
          values,
        )
        : await pool.query<MemberPreferenceDbRow>(
          `UPDATE household_member_preferences
              SET avoided_ingredients = $3, max_cook_minutes = $4, difficulty = $5,
                  preferred_categories = $6, preferred_proteins = $7,
                  revision = revision + 1, updated_at = $8
            WHERE household_id = $1 AND account_id = $2 AND revision = $9
            RETURNING ${COLUMNS}`,
          [...values, expectedRevision],
        )
      const row = result.rows[0]
      return row ? mapRow(row) : null
    },
    async deleteMemberPreferences(accountId, householdId) {
      if (householdId === undefined) {
        await pool.query('DELETE FROM household_member_preferences WHERE account_id = $1', [accountId])
        return
      }
      await pool.query(
        'DELETE FROM household_member_preferences WHERE account_id = $1 AND household_id = $2',
        [accountId, householdId],
      )
    },
  }
}
