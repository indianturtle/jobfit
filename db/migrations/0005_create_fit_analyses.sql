CREATE TABLE IF NOT EXISTS fit_analyses (
    id                 uuid        PRIMARY KEY,
    posting_id         uuid        NOT NULL REFERENCES postings (id),
    resume_version_id  uuid        NOT NULL REFERENCES resume_versions (id),
    verdict            text        NOT NULL,
    result             jsonb       NOT NULL,
    model_id           text        NOT NULL,
    prompt_version     text        NOT NULL,
    input_hash         text        NOT NULL,
    input_tokens       integer     NOT NULL,
    output_tokens      integer     NOT NULL,
    created_at         timestamptz NOT NULL DEFAULT now()
);