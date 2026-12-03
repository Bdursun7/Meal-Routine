-- Shared meals can be skipped by either household member. cooked_at and
-- replaced_at already exist (0004); this adds the matching skip clock and
-- lets status record it. Existing rows stay proposed/cooked/replaced.

ALTER TABLE shared_meals ADD COLUMN IF NOT EXISTS skipped_at TIMESTAMPTZ;

ALTER TABLE shared_meals DROP CONSTRAINT IF EXISTS shared_meals_status_check;

ALTER TABLE shared_meals ADD CONSTRAINT shared_meals_status_check
  CHECK (status IN ('proposed', 'accepted', 'vetoed', 'replaced', 'cooked', 'skipped'));
