-- Profile photos (F5). Bytes live in Postgres so a Mac-hosted server needs no
-- object store. The client resizes to a square JPEG of at most about 1 MB.
-- avatar_version increments on each replace so phones can cache by version.
-- Account close deletes the row explicitly; accounts are soft-deleted, so the
-- ON DELETE CASCADE is only a backstop if the account row itself is removed.

CREATE TABLE IF NOT EXISTS user_avatars (
  account_id UUID PRIMARY KEY REFERENCES accounts (id) ON DELETE CASCADE,
  bytes BYTEA NOT NULL,
  content_type TEXT NOT NULL CHECK (content_type IN ('image/jpeg', 'image/png')),
  avatar_version INT NOT NULL DEFAULT 1 CHECK (avatar_version >= 1),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  CHECK (octet_length(bytes) BETWEEN 32 AND 1048576)
);
