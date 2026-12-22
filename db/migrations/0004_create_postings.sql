CREATE TABLE IF NOT EXISTS postings (
    id              uuid        PRIMARY KEY,
    application_id  uuid        NOT NULL REFERENCES applications (id),
    raw_text        text        NOT NULL,
    created_at      timestamptz NOT NULL DEFAULT now()
);