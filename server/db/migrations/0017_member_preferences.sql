-- Per-member household preferences (F2). Each member writes only their own
-- row; every active member can read all rows. The shared-week planner merges
-- them: avoided ingredients are a union, time and difficulty take the most
-- restrictive saved value. household_preferences keeps cooking days (owner
-- only) and its legacy columns for older clients.

CREATE TABLE IF NOT EXISTS household_member_preferences (
  household_id UUID NOT NULL REFERENCES households (id) ON DELETE CASCADE,
  account_id UUID NOT NULL REFERENCES accounts (id) ON DELETE CASCADE,
  avoided_ingredients TEXT[] NOT NULL DEFAULT '{}',
  max_cook_minutes INT NOT NULL DEFAULT 60 CHECK (max_cook_minutes BETWEEN 10 AND 240),
  difficulty TEXT NOT NULL DEFAULT 'mostlyEasy'
    CHECK (difficulty IN ('easyOnly', 'mostlyEasy', 'openToMedium', 'openToHard')),
  preferred_categories TEXT[] NOT NULL DEFAULT '{}',
  preferred_proteins TEXT[] NOT NULL DEFAULT '{}',
  revision INT NOT NULL DEFAULT 1 CHECK (revision >= 1),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  PRIMARY KEY (household_id, account_id)
);

CREATE INDEX IF NOT EXISTS household_member_preferences_account_idx
  ON household_member_preferences (account_id);

-- Existing homes keep today's behaviour: every active member starts from the
-- shared row, so the merged result equals the old household preference.
INSERT INTO household_member_preferences (
  household_id, account_id, avoided_ingredients, max_cook_minutes,
  preferred_categories, preferred_proteins
)
SELECT m.household_id, m.account_id, p.avoided_ingredients,
       LEAST(GREATEST(p.max_weekday_minutes, 10), 240),
       p.preferred_categories, p.preferred_proteins
FROM household_members m
JOIN households h ON h.id = m.household_id AND h.deleted_at IS NULL
JOIN household_preferences p ON p.household_id = m.household_id
WHERE m.left_at IS NULL
ON CONFLICT (household_id, account_id) DO NOTHING;
