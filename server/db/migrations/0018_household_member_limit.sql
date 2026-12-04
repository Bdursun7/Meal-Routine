-- Per-household member cap (F5). The default stays 2 so existing homes do not
-- grow until the owner raises it. The ceiling is 8. The trigger reads the
-- column, so a raw insert cannot pass the cap the owner set.

ALTER TABLE households
  ADD COLUMN IF NOT EXISTS member_limit INT NOT NULL DEFAULT 2
  CHECK (member_limit BETWEEN 2 AND 8);

CREATE OR REPLACE FUNCTION enforce_household_member_limit()
RETURNS trigger
LANGUAGE plpgsql
AS $$
DECLARE
  active_count integer;
  member_cap integer;
BEGIN
  IF NEW.left_at IS NOT NULL THEN
    RETURN NEW;
  END IF;
  SELECT member_limit INTO member_cap
    FROM households
   WHERE id = NEW.household_id;
  IF member_cap IS NULL THEN
    member_cap := 2;
  END IF;
  SELECT COUNT(*) INTO active_count
    FROM household_members
   WHERE household_id = NEW.household_id
     AND left_at IS NULL
     AND id <> NEW.id;
  IF active_count >= member_cap THEN
    RAISE EXCEPTION 'household member limit reached'
      USING ERRCODE = '23514';
  END IF;
  RETURN NEW;
END;
$$;
