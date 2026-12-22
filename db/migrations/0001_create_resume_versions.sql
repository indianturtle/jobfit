CREATE TABLE IF NOT EXISTS resume_versions (
    id          uuid        PRIMARY KEY,
    label       text        NOT NULL,
    content     text        NOT NULL,
    created_at  timestamptz NOT NULL DEFAULT now()
);