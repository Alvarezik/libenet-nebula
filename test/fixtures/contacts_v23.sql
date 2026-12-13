-- Historical v23 contacts schema, before account-scoped primary key.
CREATE TABLE contacts (
  id           INTEGER PRIMARY KEY,
  account_id   INTEGER NOT NULL REFERENCES profile(id) ON DELETE CASCADE,
  first_name   TEXT    NOT NULL,
  last_name    TEXT,
  phone        INTEGER NOT NULL,
  photo_id     INTEGER,
  base_url     TEXT,
  base_raw_url TEXT,
  update_time  INTEGER NOT NULL DEFAULT 0,
  options      TEXT,
  account_status INTEGER NOT NULL DEFAULT 0
);
CREATE INDEX idx_contacts_account ON contacts(account_id);
