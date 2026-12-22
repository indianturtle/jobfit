CREATE TABLE IF NOT EXISTS status_events (
    id              uuid        PRIMARY KEY,
    application_id  uuid        NOT NULL REFERENCES applications (id),
    from_status     text,
    to_status       text        NOT NULL,
    changed_at      timestamptz NOT NULL DEFAULT now()
);